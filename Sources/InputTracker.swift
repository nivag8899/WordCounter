import Foundation
import AppKit
import Carbon
import ApplicationServices

private struct AXBaseline {
    let element: AXUIElement
    let charCount: Int
    let cursorLocation: Int
}

@MainActor
final class InputTracker {
    private let statsStore: StatsStore
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var permissionTimer: Timer?

    private var currentEnglishWordLength: Int = 0
    private var pinyinBuffer: String = ""
    private var baseline: AXBaseline?
    private var lastPasteTime: Date = .distantPast
    private var lastFrontmostBundleID: String?

    private var pendingCommitWorkItem: DispatchWorkItem?
    private var idleSettleWorkItem: DispatchWorkItem?

    private static let knownIMESubstrings: [String] = [
        "SCIM", "TCIM", "Pinyin", "Shuangpin", "Wubi", "Zhuyin",
        "Cangjie", "Squirrel", "Rime", "Sogou", "Baidu", "QQInput",
        "WeType", "Kotoeri", "JapaneseIM", "KoreanIM"
    ]

    init(statsStore: StatsStore) {
        self.statsStore = statsStore
    }

    func start() {
        refreshPermissionAndTap()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshPermissionAndTap()
            }
        }
    }

    func stop() {
        permissionTimer?.invalidate()
        permissionTimer = nil
        pendingCommitWorkItem?.cancel()
        idleSettleWorkItem?.cancel()
        teardownEventTap()
    }

    func requestAccessibilityPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func refreshPermissionAndTap() {
        let trusted = AXIsProcessTrusted()
        if statsStore.hasAccessibilityPermission != trusted {
            statsStore.hasAccessibilityPermission = trusted
        }

        if trusted {
            if eventTap == nil {
                setupEventTap()
            }
        } else {
            if eventTap != nil {
                teardownEventTap()
            }
        }
    }

    private func setupEventTap() {
        let mask: CGEventMask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.leftMouseDown.rawValue)
        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { proxy, type, event, refcon -> Unmanaged<CGEvent>? in
                guard let refcon else {
                    return Unmanaged.passUnretained(event)
                }

                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    let tracker = Unmanaged<InputTracker>.fromOpaque(refcon).takeUnretainedValue()
                    Task { @MainActor in
                        tracker.reenableTap()
                    }
                    return Unmanaged.passUnretained(event)
                }

                if type == .leftMouseDown {
                    let tracker = Unmanaged<InputTracker>.fromOpaque(refcon).takeUnretainedValue()
                    Task { @MainActor in
                        tracker.handleLeftMouseDown()
                    }
                    return Unmanaged.passUnretained(event)
                }

                if type == .keyDown {
                    let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
                    let flags = event.flags
                    let isAutoRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
                    let unicode = InputTracker.extractUnicodeString(from: event)
                    let tracker = Unmanaged<InputTracker>.fromOpaque(refcon).takeUnretainedValue()

                    Task { @MainActor in
                        tracker.handleKeyDown(
                            keyCode: keyCode,
                            flags: flags,
                            isAutoRepeat: isAutoRepeat,
                            unicodeString: unicode
                        )
                    }
                }

                return Unmanaged.passUnretained(event)
            },
            userInfo: userInfo
        ) else {
            return
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        self.eventTap = tap
        self.runLoopSource = source
    }

    private func teardownEventTap() {
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            runLoopSource = nil
        }
        if let tap = eventTap {
            CFMachPortInvalidate(tap)
            eventTap = nil
        }
    }

    private func reenableTap() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: true)
        }
    }

    nonisolated private static func extractUnicodeString(from event: CGEvent) -> String {
        var length: Int = 0
        event.keyboardGetUnicodeString(maxStringLength: 0, actualStringLength: &length, unicodeString: nil)
        guard length > 0 else { return "" }
        var chars = [UniChar](repeating: 0, count: length)
        event.keyboardGetUnicodeString(maxStringLength: length, actualStringLength: &length, unicodeString: &chars)
        return String(utf16CodeUnits: chars, count: length)
    }

    private func isIMEActive() -> Bool {
        guard let sourceRef = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else {
            return false
        }

        if let rawType = TISGetInputSourceProperty(sourceRef, kTISPropertyInputSourceType) {
            let sourceType = Unmanaged<AnyObject>.fromOpaque(rawType).takeUnretainedValue() as? String ?? ""
            let inputModeType = kTISTypeKeyboardInputMode as String
            if sourceType == inputModeType {
                return true
            }
        }

        if let rawID = TISGetInputSourceProperty(sourceRef, kTISPropertyInputSourceID) {
            let sourceID = Unmanaged<AnyObject>.fromOpaque(rawID).takeUnretainedValue() as? String ?? ""
            for marker in Self.knownIMESubstrings {
                if sourceID.localizedCaseInsensitiveContains(marker) {
                    return true
                }
            }
        }

        return false
    }

    private func currentFrontmostApp() -> (bundleID: String, name: String)? {
        guard let app = NSWorkspace.shared.frontmostApplication else {
            return nil
        }
        let bundleID = app.bundleIdentifier ?? ""
        let name = app.localizedName ?? bundleID
        if bundleID.isEmpty && name.isEmpty {
            return nil
        }
        return (bundleID: bundleID.isEmpty ? name : bundleID, name: name.isEmpty ? bundleID : name)
    }

    private func handleLeftMouseDown() {
        guard !statsStore.isPaused else { return }
        let appInfo = currentFrontmostApp()
        if !pinyinBuffer.isEmpty {
            scheduleCommitEvaluation(commitKeyWasReturn: false, trailingPunctuation: nil, appInfo: appInfo)
        } else {
            currentEnglishWordLength = 0
            baseline = nil
        }
    }

    private func handleKeyDown(
        keyCode: UInt16,
        flags: CGEventFlags,
        isAutoRepeat: Bool,
        unicodeString: String
    ) {
        guard !statsStore.isPaused else { return }
        guard !isAutoRepeat else { return }

        let appInfo = currentFrontmostApp()
        if let appKey = appInfo?.bundleID, appKey != lastFrontmostBundleID {
            lastFrontmostBundleID = appKey
            currentEnglishWordLength = 0
            baseline = nil
        }

        let hasCommand = flags.contains(.maskCommand)
        let hasControl = flags.contains(.maskControl)

        // Cmd+V paste: record timestamp, clear buffers, do not count pasted content.
        if hasCommand && keyCode == 9 {
            lastPasteTime = Date()
            pendingCommitWorkItem?.cancel()
            idleSettleWorkItem?.cancel()
            pinyinBuffer.removeAll()
            currentEnglishWordLength = 0
            baseline = nil
            return
        }

        // Ignore Command/Control shortcuts.
        if hasCommand || hasControl {
            currentEnglishWordLength = 0
            baseline = nil
            return
        }

        // Always record keystroke (non-modifier shortcuts already filtered above).
        statsStore.record(
            keystrokes: 1,
            appBundleID: appInfo?.bundleID,
            appName: appInfo?.name
        )

        if isIMEActive() {
            handleIMEKey(keyCode: keyCode, flags: flags, unicodeString: unicodeString, appInfo: appInfo)
        } else {
            handleDirectKey(keyCode: keyCode, unicodeString: unicodeString, appInfo: appInfo)
        }
    }

    // MARK: - Direct Keyboard Layout Mode

    private func handleDirectKey(
        keyCode: UInt16,
        unicodeString: String,
        appInfo: (bundleID: String, name: String)?
    ) {
        // Clear IME state when typing directly.
        if !pinyinBuffer.isEmpty {
            pinyinBuffer.removeAll()
        }
        baseline = nil

        // Backspace (keyCode 51)
        if keyCode == 51 {
            if currentEnglishWordLength > 0 {
                currentEnglishWordLength -= 1
            }
            return
        }

        // Escape / Arrows / Function navigation keys end current English word.
        if Self.isNavigationOrEscapeKey(keyCode) {
            currentEnglishWordLength = 0
            return
        }

        // Return / Tab / Space
        if keyCode == 36 || keyCode == 76 || keyCode == 48 || keyCode == 49 {
            currentEnglishWordLength = 0
            return
        }

        guard !unicodeString.isEmpty else { return }

        var cjkCount = 0
        var englishWordsCount = 0
        var englishCharsCount = 0
        var otherCount = 0

        for scalar in unicodeString.unicodeScalars {
            if TextDeltaAnalyzer.isCJKCharacter(scalar) {
                currentEnglishWordLength = 0
                cjkCount += 1
            } else if TextDeltaAnalyzer.isASCIIAlphanumeric(scalar) {
                if currentEnglishWordLength == 0 {
                    englishWordsCount += 1
                }
                currentEnglishWordLength += 1
                englishCharsCount += 1
            } else if CharacterSet.whitespacesAndNewlines.contains(scalar) || CharacterSet.controlCharacters.contains(scalar) {
                currentEnglishWordLength = 0
            } else {
                currentEnglishWordLength = 0
                otherCount += 1
            }
        }

        if cjkCount > 0 || englishWordsCount > 0 || englishCharsCount > 0 || otherCount > 0 {
            statsStore.record(
                cjkChars: cjkCount,
                englishWords: englishWordsCount,
                englishChars: englishCharsCount,
                otherChars: otherCount,
                appBundleID: appInfo?.bundleID,
                appName: appInfo?.name
            )
        }
    }

    // MARK: - IME Active Mode (Hybrid AX + Pinyin Fallback)

    private func handleIMEKey(
        keyCode: UInt16,
        flags: CGEventFlags,
        unicodeString: String,
        appInfo: (bundleID: String, name: String)?
    ) {
        let lowerChars = unicodeString.lowercased()
        let hasOption = flags.contains(.maskAlternate)

        // Check if this is an ASCII letter a-z (with no Option modifier)
        if !hasOption, lowerChars.count == 1, let ch = lowerChars.first, ch >= "a" && ch <= "z" {
            if pinyinBuffer.isEmpty && baseline == nil {
                baseline = captureCurrentAXBaseline()
            }
            pinyinBuffer.append(ch)
            scheduleIdleSettle()
            return
        }

        // Backspace in IME
        if keyCode == 51 {
            if !pinyinBuffer.isEmpty {
                pinyinBuffer.removeLast()
                if pinyinBuffer.isEmpty {
                    baseline = nil
                }
            }
            scheduleIdleSettle()
            return
        }

        // Escape clears preedit
        if keyCode == 53 {
            pinyinBuffer.removeAll()
            baseline = nil
            pendingCommitWorkItem?.cancel()
            return
        }

        // Arrow / Home / End navigation keys
        if Self.isNavigationOrEscapeKey(keyCode) {
            if !pinyinBuffer.isEmpty {
                scheduleCommitEvaluation(commitKeyWasReturn: false, trailingPunctuation: nil, appInfo: appInfo)
            } else {
                baseline = nil
            }
            return
        }

        let isReturn = (keyCode == 36 || keyCode == 76)
        let isSpace = (keyCode == 49)
        let isDigitCandidate = !pinyinBuffer.isEmpty && unicodeString.count == 1 && (unicodeString >= "1" && unicodeString <= "9")

        if isReturn || isSpace || isDigitCandidate {
            if !pinyinBuffer.isEmpty {
                scheduleCommitEvaluation(commitKeyWasReturn: isReturn, trailingPunctuation: nil, appInfo: appInfo)
            } else if isSpace || isReturn {
                currentEnglishWordLength = 0
                baseline = captureCurrentAXBaseline()
            }
            return
        }

        // Punctuation or direct character typed while IME is active (e.g. "，" or "。" or "1")
        if !unicodeString.isEmpty {
            let isPunctuation = unicodeString.unicodeScalars.contains { scalar in
                !CharacterSet.whitespacesAndNewlines.contains(scalar) && !CharacterSet.controlCharacters.contains(scalar)
            }

            if !pinyinBuffer.isEmpty {
                let fallbackOther = isPunctuation ? 1 : 0
                scheduleCommitEvaluation(
                    commitKeyWasReturn: false,
                    trailingPunctuation: fallbackOther > 0 ? unicodeString : nil,
                    appInfo: appInfo
                )
            } else if isPunctuation {
                // Direct punctuation or CJK symbol without preedit buffer: check AX after 120ms, fallback to counting unicodeString directly.
                if baseline == nil {
                    baseline = captureCurrentAXBaseline()
                }
                scheduleDirectIMECommitCheck(unicodeString: unicodeString, appInfo: appInfo)
            }
        }
    }

    private func scheduleIdleSettle() {
        idleSettleWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                if self.pinyinBuffer.isEmpty {
                    self.baseline = self.captureCurrentAXBaseline()
                }
            }
        }
        idleSettleWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
    }

    private func scheduleCommitEvaluation(
        commitKeyWasReturn: Bool,
        trailingPunctuation: String?,
        appInfo: (bundleID: String, name: String)?
    ) {
        pendingCommitWorkItem?.cancel()
        let snapshotPinyin = pinyinBuffer
        let snapshotBaseline = baseline

        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                self?.evaluateCommittedIME(
                    snapshotPinyin: snapshotPinyin,
                    snapshotBaseline: snapshotBaseline,
                    commitKeyWasReturn: commitKeyWasReturn,
                    trailingPunctuation: trailingPunctuation,
                    appInfo: appInfo
                )
            }
        }
        pendingCommitWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
    }

    private func scheduleDirectIMECommitCheck(
        unicodeString: String,
        appInfo: (bundleID: String, name: String)?
    ) {
        let snapshotBaseline = baseline
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                if Date().timeIntervalSince(self.lastPasteTime) <= 0.6 {
                    self.baseline = nil
                    return
                }
                if let deltaText = self.readCommittedDeltaText(from: snapshotBaseline), !deltaText.isEmpty {
                    let contribution = TextDeltaAnalyzer.analyzeCommittedDelta(
                        deltaText,
                        imeActive: true,
                        commitKeyWasReturn: true
                    )
                    if contribution.cjkChars + contribution.englishWords + contribution.englishChars + contribution.otherChars > 0 {
                        self.statsStore.record(
                            cjkChars: contribution.cjkChars,
                            englishWords: contribution.englishWords,
                            englishChars: contribution.englishChars,
                            otherChars: contribution.otherChars,
                            appBundleID: appInfo?.bundleID,
                            appName: appInfo?.name
                        )
                        self.baseline = self.captureCurrentAXBaseline()
                        return
                    }
                }
                // Fallback: count the typed scalar directly
                let contribution = TextDeltaAnalyzer.analyzeCommittedDelta(
                    unicodeString,
                    imeActive: false,
                    commitKeyWasReturn: true
                )
                self.statsStore.record(
                    cjkChars: contribution.cjkChars,
                    englishWords: contribution.englishWords,
                    englishChars: contribution.englishChars,
                    otherChars: contribution.otherChars,
                    appBundleID: appInfo?.bundleID,
                    appName: appInfo?.name
                )
                self.baseline = self.captureCurrentAXBaseline()
            }
        }
    }

    private func evaluateCommittedIME(
        snapshotPinyin: String,
        snapshotBaseline: AXBaseline?,
        commitKeyWasReturn: Bool,
        trailingPunctuation: String?,
        appInfo: (bundleID: String, name: String)?
    ) {
        if Date().timeIntervalSince(lastPasteTime) <= 0.6 {
            pinyinBuffer.removeAll()
            baseline = nil
            return
        }

        if let deltaText = readCommittedDeltaText(from: snapshotBaseline), !deltaText.isEmpty {
            let contribution = TextDeltaAnalyzer.analyzeCommittedDelta(
                deltaText,
                imeActive: true,
                commitKeyWasReturn: commitKeyWasReturn
            )

            let totalCounted = contribution.cjkChars + contribution.englishWords + contribution.englishChars + contribution.otherChars
            if totalCounted > 0 || !contribution.remainingPreedit.isEmpty {
                if totalCounted > 0 {
                    statsStore.record(
                        cjkChars: contribution.cjkChars,
                        englishWords: contribution.englishWords,
                        englishChars: contribution.englishChars,
                        otherChars: contribution.otherChars,
                        appBundleID: appInfo?.bundleID,
                        appName: appInfo?.name
                    )
                }

                pinyinBuffer = contribution.remainingPreedit
                if let currentAX = captureCurrentAXBaseline() {
                    if contribution.remainingPreedit.isEmpty {
                        baseline = currentAX
                    } else if let prev = snapshotBaseline {
                        baseline = AXBaseline(
                            element: prev.element,
                            charCount: prev.charCount + contribution.consumedPrefixLength,
                            cursorLocation: prev.cursorLocation + contribution.consumedPrefixLength
                        )
                    }
                } else {
                    baseline = nil
                }
                return
            }
        }

        // Fallback when AX is unavailable or did not report delta (e.g. Terminal / Electron)
        if !snapshotPinyin.isEmpty {
            if commitKeyWasReturn {
                // Pressing Return with pinyin letters in macOS IME commits literal English letters.
                statsStore.record(
                    englishWords: 1,
                    englishChars: snapshotPinyin.count,
                    appBundleID: appInfo?.bundleID,
                    appName: appInfo?.name
                )
            } else {
                let estimated = PinyinEstimator.estimateHanziCount(snapshotPinyin, mode: statsStore.pinyinMode)
                if estimated > 0 {
                    statsStore.record(
                        cjkChars: estimated,
                        appBundleID: appInfo?.bundleID,
                        appName: appInfo?.name
                    )
                }
            }
        }

        if let trailingPunctuation, !trailingPunctuation.isEmpty {
            let extra = TextDeltaAnalyzer.analyzeCommittedDelta(trailingPunctuation, imeActive: false, commitKeyWasReturn: true)
            if extra.cjkChars + extra.englishWords + extra.englishChars + extra.otherChars > 0 {
                statsStore.record(
                    cjkChars: extra.cjkChars,
                    englishWords: extra.englishWords,
                    englishChars: extra.englishChars,
                    otherChars: extra.otherChars,
                    appBundleID: appInfo?.bundleID,
                    appName: appInfo?.name
                )
            }
        }

        pinyinBuffer.removeAll()
        baseline = captureCurrentAXBaseline()
    }

    // MARK: - Accessibility Helpers

    private func captureCurrentAXBaseline() -> AXBaseline? {
        guard AXIsProcessTrusted() else { return nil }
        let systemWide = AXUIElementCreateSystemWide()
        var focusedRef: CFTypeRef?
        let focusErr = AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focusedRef)
        guard focusErr == .success, let focusedRef else { return nil }
        let element = focusedRef as! AXUIElement

        // Never read password / secure fields.
        if let role = copyStringAttribute(element, attribute: kAXRoleAttribute as CFString), role == "AXSecureTextField" {
            return nil
        }

        guard let (charCount, cursorLocation) = readElementLengthAndCursor(element) else {
            return nil
        }

        return AXBaseline(element: element, charCount: charCount, cursorLocation: cursorLocation)
    }

    private func readCommittedDeltaText(from base: AXBaseline?) -> String? {
        guard let base else { return nil }
        if let role = copyStringAttribute(base.element, attribute: kAXRoleAttribute as CFString), role == "AXSecureTextField" {
            return nil
        }

        guard let (newLen, newCursor) = readElementLengthAndCursor(base.element) else {
            return nil
        }

        let lenDiff = newLen - base.charCount
        let cursorDiff = newCursor - base.cursorLocation
        let delta = min(lenDiff, cursorDiff)
        guard delta >= 1, delta <= 40, newCursor >= delta else {
            return nil
        }

        let start = newCursor - delta
        var cfRange = CFRange(location: start, length: delta)
        if let axRange = AXValueCreate(.cfRange, &cfRange) {
            var strRef: CFTypeRef?
            let err = AXUIElementCopyParameterizedAttributeValue(
                base.element,
                kAXStringForRangeParameterizedAttribute as CFString,
                axRange,
                &strRef
            )
            if err == .success, let text = strRef as? String {
                return text
            }
        }

        // Fallback via kAXValueAttribute only for reasonably sized text fields
        if newLen <= 10_000, let fullText = copyStringAttribute(base.element, attribute: kAXValueAttribute as CFString) {
            let utf16 = fullText.utf16
            guard start >= 0, start + delta <= utf16.count else { return nil }
            let startIdx = utf16.index(utf16.startIndex, offsetBy: start)
            let endIdx = utf16.index(startIdx, offsetBy: delta)
            return String(utf16[startIdx..<endIdx])
        }

        return nil
    }

    private func readElementLengthAndCursor(_ element: AXUIElement) -> (Int, Int)? {
        var charCount: Int?
        var numRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXNumberOfCharactersAttribute as CFString, &numRef) == .success,
           let num = numRef as? NSNumber {
            charCount = num.intValue
        } else if let valueStr = copyStringAttribute(element, attribute: kAXValueAttribute as CFString) {
            if valueStr.utf16.count <= 10_000 {
                charCount = valueStr.utf16.count
            }
        }

        guard let totalChars = charCount else { return nil }

        var rangeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeRef) == .success,
              let rangeRef else {
            return nil
        }
        let axValue = rangeRef as! AXValue
        var cfRange = CFRange()
        guard AXValueGetValue(axValue, .cfRange, &cfRange), cfRange.location >= 0 else {
            return nil
        }

        return (totalChars, cfRange.location)
    }

    private func copyStringAttribute(_ element: AXUIElement, attribute: CFString) -> String? {
        var ref: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(element, attribute, &ref)
        guard err == .success else { return nil }
        return ref as? String
    }

    private static func isNavigationOrEscapeKey(_ keyCode: UInt16) -> Bool {
        switch keyCode {
        case 53,            // Escape
             115, 119,      // Home, End
             116, 121,      // PageUp, PageDown
             123, 124, 125, 126: // Left, Right, Down, Up
            return true
        default:
            return false
        }
    }
}
