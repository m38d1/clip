import AppKit

/// Watches the general pasteboard and pastes history items back into the app
/// that was frontmost when the user opened the popover.
private extension NSRunningApplication {
    @discardableResult func activateApp() -> Bool {
        if #available(macOS 14.0, *) {
            activate()
            return true
        }
        return activate(options: [.activateIgnoringOtherApps])
    }
}

final class PasteEngine {
    private let store: ClipStore
    private var timer: Timer?
    private var lastChangeCount = NSPasteboard.general.changeCount
    private var priorApp: NSRunningApplication?

    var onDismiss: (() -> Void)?

    init(store: ClipStore) {
        self.store = store
    }

    var storeItems: [ClipboardItem] { store.items }

    func start() {
        captureIfNeeded()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.captureIfNeeded()
        }
        RunLoop.main.add(timer!, forMode: .common)
    }

    func currentPasteboardText() -> String? {
        NSPasteboard.general.string(forType: .string)
    }

    /// Call just before showing the popover so we remember where to paste back to.
    func captureFocus() {
        let app = NSWorkspace.shared.frontmostApplication
        if app?.bundleIdentifier != Bundle.main.bundleIdentifier {
            priorApp = app
        }
    }

    func selectForPaste(_ item: ClipboardItem) {
        NSLog("Clip: selectForPaste row=%@", String(item.text.prefix(24)))
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(item.text, forType: .string)
        lastChangeCount = pasteboard.changeCount
        store.insert(text: item.text, sourceBundleID: item.sourceBundleID)
        store.save()
        // Activate the target app before dismissing the popover: a transient
        // popover closing afterwards can steal focus back and swallow the ⌘V.
        guard let target = priorApp, target.isActive || target.activateApp() else {
            closePopover() // text stays on the pasteboard; user pastes manually
            return
        }
        closePopover()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.sendPaste()
        }
    }

    func deleteItem(_ item: ClipboardItem) {
        store.remove(item)
        store.save()
    }

    func clearAll() {
        store.clearAll()
        store.save()
        lastChangeCount = NSPasteboard.general.changeCount
    }

    func flush() {
        store.save()
    }

    private func closePopover() {
        onDismiss?()
    }

    private func sendPaste() {
        NSLog("Clip: sendPaste frontmost=%@", NSWorkspace.shared.frontmostApplication?.localizedName ?? "nil")
        let source = CGEventSource(stateID: .combinedSessionState)
        // kVK_commandV == 9
        guard
            let down = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true),
            let up = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false)
        else { return }
        down.flags = .maskCommand
        up.flags = .maskCommand
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }

    private func captureIfNeeded() {
        let pasteboard = NSPasteboard.general
        guard pasteboard.changeCount != lastChangeCount else { return }
        lastChangeCount = pasteboard.changeCount
        guard let text = pasteboard.string(forType: .string) else { return }
        let bundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        if store.insert(text: text, sourceBundleID: bundleID) != nil {
            store.save()
        }
    }
}
