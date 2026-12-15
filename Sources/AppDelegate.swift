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
        statsStore.$todayStats
            .combineLatest(
                statsStore.$countMode,
                statsStore.$statusBarStyle,
                statsStore.$hasAccessibilityPermission
            )
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _, _, _, _ in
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

    // MARK: - Status Bar Appearance

    private func updateStatusItemAppearance() {
        guard let button = statusItem.button else { return }

        if !statsStore.hasAccessibilityPermission {
            button.image = Self.makeSymbolImage("exclamationmark.triangle")
            button.imagePosition = .imageLeading
            button.title = " 未授权"
            return
        }

        let formatted = Self.formatStatusCount(statsStore.todayPrimaryCount)

        switch statsStore.statusBarStyle {
        case .frogAndCount:
            button.image = MenuBarFrogIcon.makeTemplateImage()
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

        let shareItem = NSMenuItem(title: "复制今日奶蛙战报", action: #selector(menuShareCard), keyEquivalent: "")
        shareItem.target = self
        menu.addItem(shareItem)

        let exportItem = NSMenuItem(title: "导出历史数据 (CSV)...", action: #selector(menuExportCSV), keyEquivalent: "")
        exportItem.target = self
        menu.addItem(exportItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "退出", action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuShareCard() {
        _ = ShareCardRenderer.copyToClipboard(store: statsStore)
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
