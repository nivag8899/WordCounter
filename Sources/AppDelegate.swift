import AppKit
import SwiftUI
import Combine
import UniformTypeIdentifiers

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var statsStore: StatsStore!
    private var inputTracker: InputTracker!
    private var cancellables = Set<AnyCancellable>()
    private var globalClickMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statsStore = StatsStore()
        inputTracker = InputTracker(statsStore: statsStore)

        setupStatusItem()
        setupPopover()
        bindStoreUpdates()
        registerLifecycleObservers()

        inputTracker.start()
        updateStatusItemAppearance()
    }

    func applicationWillTerminate(_ notification: Notification) {
        statsStore?.saveNow()
        inputTracker?.stop()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else { return }

        button.font = NSFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)
        button.imagePosition = .imageLeading
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.action = #selector(handleStatusBarClick(_:))
        button.target = self
    }

    private func setupPopover() {
        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true

        let rootView = PopoverView(
            store: statsStore,
            onRequestAccessibility: { [weak self] in
                self?.inputTracker.requestAccessibilityPermission()
            },
            onShareCard: { [weak self] in
                guard let self else { return false }
                return ShareCardRenderer.copyToClipboard(store: self.statsStore)
            },
            onExportCSV: { [weak self] in
                self?.exportCSVWithSavePanel()
            },
            onQuit: {
                NSApplication.shared.terminate(nil)
            }
        )
        let hostingController = NSHostingController(rootView: rootView)
        hostingController.sizingOptions = [.preferredContentSize]
        popover.contentViewController = hostingController
    }

    private func bindStoreUpdates() {
        let primaryChanges = statsStore.$todayStats
            .combineLatest(
                statsStore.$countMode,
                statsStore.$isPaused,
                statsStore.$hasAccessibilityPermission
            )
            .map { _ in () }

        let appearanceChanges = statsStore.$dailyGoal
            .combineLatest(statsStore.$statusBarStyle, statsStore.$accentTheme)
            .map { _ in () }

        primaryChanges
            .merge(with: appearanceChanges)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in
                self?.updateStatusItemAppearance()
            }
            .store(in: &cancellables)
    }

    private func registerLifecycleObservers() {
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.statsStore.saveNow()
            }
        }

        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.statsStore.saveNow()
            }
        }
    }

    // MARK: - Status Bar Rendering (Live Ring + Classic + Minimal)

    private func updateStatusItemAppearance() {
        guard let button = statusItem.button else { return }

        if !statsStore.hasAccessibilityPermission {
            button.image = Self.makeSymbolImage("exclamationmark.triangle")
            button.imagePosition = .imageLeading
            button.title = " 未授权"
            return
        }

        let formatted = Self.formatStatusCount(statsStore.todayPrimaryCount)

        if statsStore.isPaused {
            button.image = Self.makeSymbolImage("pause.circle")
            button.imagePosition = .imageLeading
            button.title = " \(formatted)"
            return
        }

        switch statsStore.statusBarStyle {
        case .ringAndCount:
            button.image = Self.makeRingImage(progress: statsStore.dailyGoalProgress)
            button.imagePosition = .imageLeading
            button.title = " \(formatted) \(statsStore.countMode.unitLabel)"
        case .iconAndCount:
            button.image = Self.makeSymbolImage("character.cursor.ibeam")
            button.imagePosition = .imageLeading
            button.title = " \(formatted) \(statsStore.countMode.unitLabel)"
        case .minimal:
            button.image = nil
            button.imagePosition = .noImage
            button.title = "\(formatted) \(statsStore.countMode.unitLabel)"
        }
    }

    private static func makeSymbolImage(_ symbolName: String) -> NSImage? {
        guard let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "字数统计") else {
            return nil
        }
        let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
        let configured = image.withSymbolConfiguration(config) ?? image
        configured.isTemplate = true
        return configured
    }

    /// Draws a crisp 15x15pt template circular progress ring for the macOS menu bar.
    private static func makeRingImage(progress: Double) -> NSImage {
        let size = NSSize(width: 15, height: 15)
        let clamped = max(0.0, min(1.0, progress))
        let image = NSImage(size: size, flipped: false) { rect in
            let center = NSPoint(x: rect.midX, y: rect.midY)
            let radius: CGFloat = 5.4

            // Subtle background track
            let trackPath = NSBezierPath()
            trackPath.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
            trackPath.lineWidth = 1.8
            NSColor.black.withAlphaComponent(0.28).setStroke()
            trackPath.stroke()

            // Foreground progress arc sweeping clockwise from 12 o'clock (90 deg in non-flipped coords)
            if clamped > 0.005 {
                let startAngle: CGFloat = 90
                let endAngle: CGFloat = 90 - CGFloat(clamped) * 360
                let arcPath = NSBezierPath()
                arcPath.appendArc(
                    withCenter: center,
                    radius: radius,
                    startAngle: startAngle,
                    endAngle: endAngle,
                    clockwise: true
                )
                arcPath.lineWidth = 2.0
                arcPath.lineCapStyle = .round
                NSColor.black.setStroke()
                arcPath.stroke()
            }

            // Crisp center dot once daily goal is achieved
            if progress >= 1.0 {
                let dotRect = NSRect(x: center.x - 1.8, y: center.y - 1.8, width: 3.6, height: 3.6)
                let dotPath = NSBezierPath(ovalIn: dotRect)
                NSColor.black.setFill()
                dotPath.fill()
            }

            return true
        }
        image.isTemplate = true
        return image
    }

    // MARK: - Interactions

    @objc private func handleStatusBarClick(_ sender: Any?) {
        guard let event = NSApp.currentEvent else {
            togglePopover()
            return
        }
        if event.type == .rightMouseUp {
            showContextMenu()
        } else {
            togglePopover()
        }
    }

    private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            closePopover()
        } else {
            statsStore.ensureTodayKeyIsCurrent()
            inputTracker.refreshPermissionAndTap()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            startGlobalClickMonitor()
        }
    }

    private func showContextMenu() {
        closePopover()
        let menu = NSMenu()

        let shareItem = NSMenuItem(title: "复制今日战报卡片", action: #selector(menuShareCard), keyEquivalent: "")
        shareItem.target = self
        menu.addItem(shareItem)

        let pauseTitle = statsStore.isPaused ? "恢复统计" : "暂停统计"
        let pauseItem = NSMenuItem(title: pauseTitle, action: #selector(menuTogglePause), keyEquivalent: "")
        pauseItem.target = self
        menu.addItem(pauseItem)

        menu.addItem(NSMenuItem.separator())

        let exportItem = NSMenuItem(title: "导出历史数据 (CSV)...", action: #selector(menuExportCSV), keyEquivalent: "")
        exportItem.target = self
        menu.addItem(exportItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "退出字数统计", action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuShareCard() {
        _ = ShareCardRenderer.copyToClipboard(store: statsStore)
    }

    @objc private func menuTogglePause() {
        statsStore.isPaused.toggle()
    }

    @objc private func menuExportCSV() {
        exportCSVWithSavePanel()
    }

    @objc private func menuQuit() {
        NSApplication.shared.terminate(nil)
    }

    private func exportCSVWithSavePanel() {
        closePopover()
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSSavePanel()
        panel.title = "导出字数统计记录"
        panel.nameFieldStringValue = "WordCounter-\(statsStore.currentDateKey).csv"
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.canCreateDirectories = true

        if panel.runModal() == .OK, let url = panel.url {
            let csv = "\u{FEFF}" + statsStore.exportCSV()
            try? csv.data(using: .utf8)?.write(to: url, options: .atomic)
        }
    }

    private func closePopover() {
        popover.performClose(nil)
        stopGlobalClickMonitor()
    }

    private func startGlobalClickMonitor() {
        stopGlobalClickMonitor()
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                if self?.popover.isShown == true {
                    self?.closePopover()
                }
            }
        }
    }

    private func stopGlobalClickMonitor() {
        if let monitor = globalClickMonitor {
            NSEvent.removeMonitor(monitor)
            globalClickMonitor = nil
        }
    }

    private static func formatStatusCount(_ count: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: count)) ?? "\(count)"
    }
}
