import Foundation

struct ClipboardItem: Codable, Equatable {
    let id: UUID
    let text: String
    let date: Date
    let sourceBundleID: String?
}

func clipHistoryURL() -> URL {
    let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
    return base.appendingPathComponent("Clip", isDirectory: true).appendingPathComponent("history.json")
}

/// Newest-first filter by case-insensitive substring; empty query returns all items in order.
func matchingItems(_ items: [ClipboardItem], query: String) -> [ClipboardItem] {
    let needle = query.lowercased()
    guard !needle.isEmpty else { return items }
    return items.filter { $0.text.lowercased().contains(needle) }
}

struct StoreFile: Codable {
    var items: [ClipboardItem]
}

final class ClipStore {
    static let maxItems = 200
    static let maxTextLength = 2000

    private(set) var items: [ClipboardItem] = []
    private let fileURL: URL

    init(directory: URL? = nil) {
        if let directory = directory {
            fileURL = directory.appendingPathComponent("history.json")
        } else {
            fileURL = clipHistoryURL()
        }
        items = Self.load(from: fileURL)
    }

    @discardableResult
    func insert(text: String, sourceBundleID: String?) -> ClipboardItem? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        var stored = text
        if stored.count > Self.maxTextLength {
            stored = String(stored.prefix(Self.maxTextLength))
        }
        items.removeAll { $0.text == stored }
        let item = ClipboardItem(id: UUID(), text: stored, date: Date(), sourceBundleID: sourceBundleID)
        items.insert(item, at: 0)
        if items.count > Self.maxItems {
            items.removeLast(items.count - Self.maxItems)
        }
        return item
    }

    func remove(_ item: ClipboardItem) {
        items.removeAll { $0.id == item.id }
    }

    func clearAll() {
        items.removeAll()
    }

    static func load(from url: URL) -> [ClipboardItem] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let wrapped = try? decoder.decode(StoreFile.self, from: data) {
            return wrapped.items
        }
        if let plain = try? decoder.decode([ClipboardItem].self, from: data) {
            return plain
        }
        let stamp = Int(Date().timeIntervalSince1970)
        let corrupt = url.deletingPathExtension().appendingPathExtension("corrupt-\(stamp).json")
        try? FileManager.default.moveItem(at: url, to: corrupt)
        return []
    }

    func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = .prettyPrinted
        guard let data = try? encoder.encode(StoreFile(items: items)) else { return }
        let directory = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let temp = directory.appendingPathComponent("history.json.tmp")
        guard (try? data.write(to: temp)) != nil else { return }
        if FileManager.default.fileExists(atPath: fileURL.path) {
            _ = try? FileManager.default.replaceItem(at: fileURL, withItemAt: temp, backupItemName: nil, options: [], resultingItemURL: nil)
        } else {
            try? FileManager.default.moveItem(at: temp, to: fileURL)
        }
    }
}

enum RelativeTime {
    static func string(for date: Date, now: Date = Date()) -> String {
        let seconds = max(0, now.timeIntervalSince(date))
        switch seconds {
        case ..<60: return "now"
        case ..<3600: return "\(Int(seconds / 60))m"
        case ..<86_400: return "\(Int(seconds / 3600))h"
        case ..<(7 * 86_400): return "\(Int(seconds / 86_400))d"
        default:
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(identifier: "UTC")
            formatter.dateFormat = "yyyy-MM-dd"
            return formatter.string(from: date)
        }
    }
}
