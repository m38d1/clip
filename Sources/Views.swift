import AppKit
import SwiftUI

extension Notification.Name {
    static let clipPopoverWillShow = Notification.Name("clipPopoverWillShow")
}

struct ClipView: View {
    @StateObject private var model: ClipViewModel
    @FocusState private var searchFocused: Bool

    init(engine: PasteEngine, onDismiss: (() -> Void)? = nil) {
        _model = StateObject(wrappedValue: ClipViewModel(engine: engine, onDismiss: onDismiss))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .font(.system(size: 12))
                TextField("Search clipboard…", text: $model.query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .focused($searchFocused)
                    .onSubmit { model.pasteSelected() }
                Text("\(model.filtered.count)")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .fixedSize()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            Divider().opacity(0.35)
            list
            Divider().opacity(0.35)
            HStack {
                Button("Clear History") { model.clearHistory() }
                    .buttonStyle(.plain)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("↑↓ select · ⏎ paste · ⌘⌫ delete")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .frame(width: 360, height: 480)
        .background(Rectangle().fill(.thinMaterial))
        .onAppear {
            searchFocused = true
            model.refreshOnShow()
            model.startKeyHandling()
        }
        .onDisappear { model.stopKeyHandling() }
    }

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(Array(model.filtered.enumerated()), id: \.element.id) { index, item in
                        ClipRow(item: item, index: index, selected: index == model.selectedIndex)
                            .id(index)
                            .onTapGesture { model.paste(item) }
                    }
                    if model.filtered.isEmpty {
                        Text("No items")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 40)
                    }
                }
                .padding(.vertical, 6)
            }
            .onChange(of: model.selectedIndex) { new in
                withAnimation(.easeOut(duration: 0.1)) { proxy.scrollTo(new, anchor: .center) }
            }
        }
    }
}

private struct ClipRow: View {
    let item: ClipboardItem
    let index: Int
    let selected: Bool

    var body: some View {
        HStack(spacing: 8) {
            Text("\(index + 1)")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 22, alignment: .trailing)
            Text(preview)
                .font(.system(size: 12))
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 0)
            Text(RelativeTime.string(for: item.date))
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 6).fill(selected ? Color.accentColor.opacity(0.22) : .clear))
        .contentShape(Rectangle())
    }

    private var preview: String {
        item.text.replacingOccurrences(of: "\n", with: "⏎")
    }
}

final class ClipViewModel: ObservableObject {
    @Published var query = "" { didSet { selectedIndex = 0; reload() } }
    @Published private(set) var filtered: [ClipboardItem] = []
    @Published var selectedIndex = 0

    private let engine: PasteEngine
    private var keyMonitor: Any?
    private var showObserver: Any?
    var onDismissRequest: (() -> Void)?

    init(engine: PasteEngine, onDismiss: (() -> Void)?) {
        self.engine = engine
        self.onDismissRequest = onDismiss
        reload()
        showObserver = NotificationCenter.default.addObserver(
            forName: .clipPopoverWillShow, object: nil, queue: .main
        ) { [weak self] _ in
            self?.refreshOnShow()
        }
    }

    deinit {
        if let showObserver = showObserver { NotificationCenter.default.removeObserver(showObserver) }
    }

    /// Called each time the popover is shown: NSPopover reuses its content view,
    /// so SwiftUI's onAppear does not fire again.
    func refreshOnShow() {
        query = ""
        selectedIndex = 0
        reload()
    }

    func reload() {
        filtered = matchingItems(engine.storeItems, query: query)
        if selectedIndex >= filtered.count { selectedIndex = max(0, filtered.count - 1) }
    }

    func startKeyHandling() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self else { return event }
            switch event.keyCode {
            case 126: self.moveSelection(-1); return nil
            case 125: self.moveSelection(1); return nil
            case 53: self.onDismissRequest?(); return nil
            case 51 where event.modifierFlags.contains(.command): self.deleteSelected(); return nil
            default: return event
            }
        }
    }

    func stopKeyHandling() {
        if let keyMonitor = keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }

    func moveSelection(_ delta: Int) {
        guard !filtered.isEmpty else { return }
        selectedIndex = min(max(selectedIndex + delta, 0), filtered.count - 1)
    }

    func pasteSelected() {
        guard filtered.indices.contains(selectedIndex) else { return }
        paste(filtered[selectedIndex])
    }

    func paste(_ item: ClipboardItem) {
        engine.selectForPaste(item)
        reload()
    }

    func deleteSelected() {
        guard filtered.indices.contains(selectedIndex) else { return }
        engine.deleteItem(filtered[selectedIndex])
        reload()
    }

    func clearHistory() {
        engine.clearAll()
        reload()
    }
}
