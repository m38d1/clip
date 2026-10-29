import Foundation

var failures = 0
var checks = 0

func expectEqual<T: Equatable>(_ actual: T, _ expected: T, _ name: String, file: StaticString = #file, line: UInt = #line) {
    checks += 1
    if actual != expected {
        failures += 1
        print("FAIL \(name): expected \(expected), got \(actual)  (\(file):\(line))")
    }
}

func expectTrue(_ condition: Bool, _ name: String, file: StaticString = #file, line: UInt = #line) {
    checks += 1
    if !condition {
        failures += 1
        print("FAIL \(name)  (\(file):\(line))")
    }
}

func makeItem(_ text: String, secondsAgo: TimeInterval = 0, bundle: String? = "com.test.app") -> ClipboardItem {
    ClipboardItem(id: UUID(), text: text, date: Date(timeIntervalSinceNow: -secondsAgo), sourceBundleID: bundle)
}

// MARK: - Search

let sample = [makeItem("Alpha beta", secondsAgo: 1), makeItem("Gamma"), makeItem("alpha DELTA")]

expectEqual(matchingItems(sample, query: "").count, 3, "empty query returns all")
expectEqual(matchingItems(sample, query: "alpha").count, 2, "case-insensitive substring")
expectEqual(matchingItems(sample, query: "ALPHA").map(\.id), matchingItems(sample, query: "alpha").map(\.id), "query case parity")
expectEqual(matchingItems(sample, query: "delta").first?.id, sample[2].id, "newest match first (input order preserved)")
expectEqual(matchingItems(sample, query: "zzz").count, 0, "no match returns empty")

// MARK: - ClipStore memory

func makeTempDir() -> URL {
    let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        .appendingPathComponent("ClipTest-\(UUID().uuidString)", isDirectory: true)
    try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
}

func withStore(_ body: (ClipStore, URL) -> Void) {
    let dir = makeTempDir()
    defer { try? FileManager.default.removeItem(at: dir) }
    body(ClipStore(directory: dir), dir)
}

withStore { store, _ in
    _ = store.insert(text: "first", sourceBundleID: nil)
    _ = store.insert(text: "second", sourceBundleID: nil)
    expectEqual(store.items.count, 2, "two inserts stored")
    expectEqual(store.items[0].text, "second", "newest first")

    _ = store.insert(text: "first", sourceBundleID: nil)
    expectEqual(store.items.count, 2, "duplicate text does not grow history")
    expectEqual(store.items[0].text, "first", "duplicate moves to top")
    expectTrue(store.items[0].date >= store.items[1].date, "duplicate gets fresh date")

    expectEqual(store.insert(text: "   ", sourceBundleID: nil), nil, "whitespace rejected")
    expectEqual(store.insert(text: "", sourceBundleID: nil), nil, "empty rejected")
    expectEqual(store.items.count, 2, "rejected inserts do not change list")

    let long = String(repeating: "خ", count: 2500)
    let truncated = store.insert(text: long, sourceBundleID: nil)
    expectEqual(truncated?.text.count, ClipStore.maxTextLength, "long text truncated to cap")

    for i in 0..<230 { _ = store.insert(text: "bulk \(i)", sourceBundleID: nil) }
    expectEqual(store.items.count, ClipStore.maxItems, "history capped at 200")
    expectEqual(store.items[0].text, "bulk 229", "cap keeps newest")

    let doomed = store.insert(text: "doomed", sourceBundleID: nil)!
    store.remove(doomed)
    expectTrue(store.items.allSatisfy { $0.id != doomed.id }, "remove deletes by id")
    store.clearAll()
    expectEqual(store.items.count, 0, "clearAll empties")
}

// MARK: - Persistence

withStore { store, dir in
    let item = store.insert(text: "پرسین 📋 with\nnewline", sourceBundleID: "com.example.app")!
    store.save()
    let reloaded = ClipStore(directory: dir)
    expectEqual(reloaded.items.count, 1, "round-trip count")
    expectEqual(reloaded.items[0].id, item.id, "round-trip id survives")
    expectEqual(reloaded.items[0].text, item.text, "round-trip text survives (emoji, newline, Persian)")
    expectEqual(reloaded.items[0].sourceBundleID, "com.example.app", "round-trip bundle id")
    expectTrue(abs(reloaded.items[0].date.timeIntervalSince(item.date)) < 1, "round-trip date")
    expectTrue(!FileManager.default.fileExists(atPath: dir.appendingPathComponent("history.json.tmp").path), "temp file cleaned up")
}

withStore { store, dir in
    _ = store.insert(text: "kept", sourceBundleID: nil)
    store.save()
    try! "not json {{{".write(to: dir.appendingPathComponent("history.json"), atomically: true, encoding: .utf8)
    let recovered = ClipStore(directory: dir)
    expectEqual(recovered.items.count, 0, "corrupt file yields empty history")
    let backups = try! FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.contains("corrupt") }
    expectEqual(backups.count, 1, "corrupt file backed up once")
}

withStore { store, dir in
    for i in 0..<210 { _ = store.insert(text: "item \(i)", sourceBundleID: nil) }
    store.save()
    expectEqual(ClipStore(directory: dir).items.count, ClipStore.maxItems, "reloaded history capped")
}

// MARK: - RelativeTime

let fixedNow = Date(timeIntervalSince1970: 1_793_000_000)
func ago(_ seconds: TimeInterval) -> Date { fixedNow.addingTimeInterval(-seconds) }

expectEqual(RelativeTime.string(for: ago(5), now: fixedNow), "now", "seconds show as now")
expectEqual(RelativeTime.string(for: ago(59), now: fixedNow), "now", "59s still now")
expectEqual(RelativeTime.string(for: ago(60), now: fixedNow), "1m", "one minute")
expectEqual(RelativeTime.string(for: ago(45 * 60), now: fixedNow), "45m", "minutes")
expectEqual(RelativeTime.string(for: ago(2 * 3600 + 10), now: fixedNow), "2h", "hours")
expectEqual(RelativeTime.string(for: ago(23 * 3600), now: fixedNow), "23h", "hours before day")
expectEqual(RelativeTime.string(for: ago(3 * 86_400), now: fixedNow), "3d", "days")
expectEqual(RelativeTime.string(for: ago(6 * 86_400), now: fixedNow), "6d", "six days")
expectEqual(RelativeTime.string(for: ago(7 * 86_400), now: fixedNow), "2026-10-19", "week and older becomes UTC date")

// MARK: - Summary

if failures == 0 {
    print("PASS \(checks) checks")
    exit(0)
} else {
    print("FAILED \(failures) of \(checks) checks")
    exit(1)
}
