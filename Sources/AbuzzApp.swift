import Combine
import SwiftUI

@main
struct AbuzzApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    var body: some Scene { Settings { EmptyView() } }
}

/// Uses NSStatusItem rather than MenuBarExtra because MenuBarExtra can't act on a plain click.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private lazy var model = AbuzzModel()
    private let popover = NSPopover()
    private var statusItem: NSStatusItem!
    private var subscription: AnyCancellable?
    private var panelClosedAt = Date.distantPast

    func applicationWillFinishLaunching(_ notification: Notification) {
        guard CommandLine.arguments.contains("--diagnose") else { return }
        let speakers = SystemSpeakers()
        for speaker in speakers.connected() {
            print("\(speaker.id == speakers.currentID ? "*" : " ") \(speaker.name) | \(speaker.uid) | \(Int(speaker.sampleRate)) Hz | \(speaker.channels) channels")
        }
        exit(0)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.autosaveName = "Abuzz"
        let button = statusItem.button!
        button.target = self
        button.action = #selector(clicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])

        let host = NSHostingController(rootView: PanelView(model: model))
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host
        popover.behavior = .transient
        popover.delegate = self

        updateIcon()
        // objectWillChange fires before the change, so read the new state a moment later.
        subscription = model.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] in self?.updateIcon() }

        if !UserDefaults.standard.bool(forKey: "hasLaunched") {
            UserDefaults.standard.set(true, forKey: "hasLaunched")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.showPanel() }
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard model.isPlaying else { return .terminateNow }
        model.prepareToQuit()
        // Leave time for the fade, so quitting doesn't click.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { sender.reply(toApplicationShouldTerminate: true) }
        return .terminateLater
    }

    /// Opening the app again from Finder or Spotlight shows the panel.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showPanel()
        return false
    }

    func popoverDidClose(_ notification: Notification) { panelClosedAt = .now }

    private func updateIcon() {
        statusItem.button?.image = SpeakerIcon.menuBar(!model.isOn ? .off : model.isPlaying ? .playing : .waiting)
        statusItem.button?.toolTip = "Abuzz: \(!model.isOn ? "off" : model.isPlaying ? "on" : "on, waiting for your speakers")"
    }

    @objc private func clicked() {
        // Pressing the icon already closed an open panel; don't also act on the release.
        guard panelClosedAt.timeIntervalSinceNow < -0.3 else { return }
        let event = NSApp.currentEvent
        let wantsPanel = event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true
        if popover.isShown {
            popover.close()
        } else if wantsPanel || model.chosen.isEmpty {
            showPanel() // with no speakers chosen, a click asks for them
        } else {
            model.toggle()
        }
    }

    private func showPanel() {
        guard !popover.isShown, let button = statusItem.button else { return }
        model.refresh()
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }
}
