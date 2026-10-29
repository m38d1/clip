import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var engine: PasteEngine?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let store = ClipStore()
        let engine = PasteEngine(store: store)
        self.engine = engine
        engine.start()

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "Clip")
            button.image?.isTemplate = true
            button.target = self
            button.action = #selector(togglePopover(_:))
        }
        statusItem = item

        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.contentSize = NSSize(width: 360, height: 480)
        self.popover = popover

        engine.onDismiss = { [weak self] in self?.popover?.performClose(nil) }

        NotificationCenter.default.addObserver(
            forName: NSPopover.didCloseNotification, object: popover, queue: .main
        ) { _ in
            NSApp.setActivationPolicy(.accessory)
        }

        let view = ClipView(engine: engine, onDismiss: { [weak self] in self?.popover?.performClose(nil) })
        popover.contentViewController = NSHostingController(rootView: view)

        if CommandLine.arguments.contains("--show-panel") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                self?.showPopover()
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        engine?.flush()
    }

    @objc private func togglePopover(_ sender: Any?) {
        if popover?.isShown == true {
            popover?.performClose(sender)
        } else {
            showPopover()
        }
    }

    private func showPopover() {
        guard let popover = popover, let button = statusItem?.button, !popover.isShown else { return }
        engine?.captureFocus()
        NotificationCenter.default.post(name: .clipPopoverWillShow, object: nil)
        // Accessory windows can never become key, so keystrokes would go to the
        // previously focused app. Become a regular app while the panel is open.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKeyAndOrderFront(nil)
    }

    private func hidePopover() {
        popover?.performClose(nil)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
