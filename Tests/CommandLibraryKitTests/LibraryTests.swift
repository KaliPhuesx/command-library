import Testing
import Foundation
@testable import CommandLibraryKit

@Suite struct LibraryTests {
    @Test func testSearchRanksTitleAboveText() {
        let l = Library(items: [
            Item(title: "Other", text: "git push", tool: "git"),
            Item(title: "Push force", text: "x", tool: "git")])
        #expect(l.search("push").first?.title == "Push force")
    }
    @Test func testAllTermsRequired() {
        let l = Library(items: Seed.starter)
        #expect(l.search("docker zzz").count == 0)
        #expect(l.search("git log").count == 1)
    }
    @Test func testTopLimitsToTenAndFavoritesFirst() {
        var l = Library()
        for i in 0..<15 { l.add(Item(title: "c\(i)", text: "t", tool: "git", useCount: i)) }
        l.add(Item(title: "fav", text: "t", tool: "git", isFavorite: true))
        let top = l.top(tool: "git")
        #expect(top.count == 10); #expect(top[0].title == "fav"); #expect(top[1].title == "c14")
    }
    @Test func testMergeLastWriterWinsAndTombstone() {
        let old = Date(timeIntervalSince1970: 100), new = Date(timeIntervalSince1970: 200)
        let a = Item(id: "1", title: "A", text: "t", tool: "git", updatedAt: old)
        var b = a; b.title = "B"; b.updatedAt = new
        #expect(Library(items: [a]).merged(with: Library(items: [b])).items[0].title == "B")
        var dead = a; dead.deleted = true; dead.updatedAt = new
        #expect(Library(items: [a]).merged(with: Library(items: [dead])).live.isEmpty)
    }
    @Test func testStoreRoundTripAndConcurrentMerge() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("cl-\(UUID()).json")
        let s1 = LibraryStore(url: url), s2 = LibraryStore(url: url)
        try s1.mutate { $0.add(Item(title: "one", text: "1", tool: "git")) }
        try s2.mutate { $0.add(Item(title: "two", text: "2", tool: "git")) }  // s2 never loaded s1's write
        try s1.load()
        #expect(s1.library.live.count == 2)
    }
    @Test func testRecordUse() {
        var l = Library(items: [Item(id: "1", title: "a", text: "t", tool: "git")])
        l.recordUse(id: "1"); #expect(l.items[0].useCount == 1); #expect(l.items[0].lastUsedAt != nil)
    }
}

@Suite struct SeedTests {
    @Test func seedsAreIdempotentAndRespectDeletes() {
        var l = Library(items: [Item(title: "Status, short", text: "x", tool: "git")]) // pre-existing, random id
        let first = l.addMissing(Seed.starter); #expect(first)
        #expect(l.items.filter { $0.title == "Status, short" }.count == 1)
        let second = l.addMissing(Seed.starter); #expect(!second)
        l.delete(id: "seed:git:Pretty log")
        l.addMissing(Seed.starter)
        #expect(!l.live.contains { $0.title == "Pretty log" })
    }
    @Test func everyRequestedToolHasStarters() {
        let l = Library(items: Seed.starter)
        for t in ["git","swift","docker","python","c","cpp","csharp","arduino","html","css","javascript","php","sql"] {
            #expect(!l.top(tool: t).isEmpty, "\(t)")
        }
        #expect(l.top(tool: "sql").count <= 10)
    }
}

@Suite struct InteropTests {
    @Test func decodesFileWrittenByVSCodeExtension() throws {
        let json = """
        {"version":1,"items":[{"id":"ABC","title":"t","text":"x","kind":"terminal","tool":"git","notes":"",
        "isFavorite":false,"useCount":0,"updatedAt":"2026-12-11T10:00:00Z","deleted":false}]}
        """
        let lib = try LibraryStore.decoder.decode(Library.self, from: Data(json.utf8))
        #expect(lib.items[0].lastUsedAt == nil)
        #expect(lib.items[0].updatedAt.timeIntervalSince1970 > 0)
    }
}
