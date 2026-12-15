import AppKit
import SwiftUI
import Combine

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
        updateStatusItemTitle()
    }

    func applicationWillTerminate(_ notification: Notification) {
        statsStore?.saveNow()
        inputTracker?.stop()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else { return }

        if let image = NSImage(systemSymbolName: "character.cursor.ibeam", accessibilityDescription: "字数统计") {
            let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
            let configured = image.withSymbolConfiguration(config) ?? image
            configured.isTemplate = true
            button.image = configured
            button.imagePosition = .imageLeading
        }

        button.font = NSFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)
        button.action = #selector(togglePopover(_:))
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
                statsStore.$isPaused,
                statsStore.$hasAccessibilityPermission
            )
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _, _, _, _ in
                self?.updateStatusItemTitle()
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

    private func updateStatusItemTitle() {
        guard let button = statusItem.button else { return }
        if !statsStore.hasAccessibilityPermission {
            button.title = " 未授权"
            return
        }

        let formatted = Self.formatStatusCount(statsStore.todayPrimaryCount)
        if statsStore.isPaused {
            button.title = " 暂停 · \(formatted)"
        } else {
            button.title = " \(formatted) \(statsStore.countMode.unitLabel)"
        }
    }

    @objc private func togglePopover(_ sender: Any?) {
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
