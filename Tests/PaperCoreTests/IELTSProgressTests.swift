import CSQLite
import Foundation
import PaperCore

final class IELTSProgressTests {
    func testPersistenceAndMigration() throws {
        let (old, folder) = try PaperCoreTests().database()
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("test.sqlite")
        var raw: OpaquePointer?
        XCTAssertEqual(sqlite3_open(url.path, &raw), SQLITE_OK)
        defer { sqlite3_close(raw) }
        XCTAssertEqual(sqlite3_exec(raw, "DROP TABLE ielts_progress; PRAGMA user_version=6", nil, nil, nil), SQLITE_OK)
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        try old.record(text: "abstract", translation: "摘要", context: "Read the abstract.", paper: nil, page: 0, now: now)
        let original = try old.vocabulary()
        let db = try Database(url: url)
        guard let backup = db.migrationBackupURL else { fail("Missing schema 6 backup"); return }
        XCTAssertTrue(FileManager.default.fileExists(atPath: backup.path))
        XCTAssertTrue(try db.ieltsProgress().isEmpty)
        let item = IELTSWord(word: "abstract", translation: "抽象的", usage: "abstract ideas", example: "This is an abstract idea.")
        try db.reviewIELTS(item, grade: .again, listening: true, extra: true, now: now)
        XCTAssertTrue(try db.ieltsProgress().isEmpty)
        var statement: OpaquePointer?
        XCTAssertEqual(sqlite3_prepare_v2(raw, "SELECT next_due IS NULL, mode FROM reviews WHERE word_id='ielts:abstract'", -1, &statement, nil), SQLITE_OK)
        defer { sqlite3_finalize(statement) }
        XCTAssertEqual(sqlite3_step(statement), SQLITE_ROW)
        XCTAssertEqual(sqlite3_column_int(statement, 0), 1)
        XCTAssertEqual(String(cString: sqlite3_column_text(statement, 1)), "extra_listening")
        XCTAssertEqual(sqlite3_step(statement), SQLITE_DONE)

        try db.reviewIELTS(item, grade: .again, listening: false, extra: false, now: now)
        let learned = try db.ieltsProgress()
        XCTAssertEqual(learned[item.id]?.lapses, 1)
        XCTAssertEqual(learned[item.id]?.introduced, now)
        XCTAssertEqual(learned[item.id]?.due, now.addingTimeInterval(600))
        try db.reviewIELTS(item, grade: .easy, listening: false, extra: true, now: now)
        XCTAssertEqual(try db.ieltsProgress(), learned)

        let reopened = try Database(url: url)
        XCTAssertTrue(reopened.migrationBackupURL == nil)
        XCTAssertEqual(try reopened.ieltsProgress(), learned)
        let later = now.addingTimeInterval(601)
        try reopened.reviewIELTS(item, grade: .good, listening: true, extra: false, now: later)
        let progress = try db.ieltsProgress()[item.id]
        XCTAssertEqual(progress?.introduced, now)
        XCTAssertEqual(progress?.lastReviewed, later)
        XCTAssertEqual(progress?.stage, 1)
        XCTAssertEqual(progress?.lapses, 1)
        XCTAssertEqual(item.card(progress: progress).due, later.addingTimeInterval(86400))
        XCTAssertEqual(try db.vocabulary(), original)
        XCTAssertEqual(try db.reviewsToday(now: later), 4)
        XCTAssertEqual(sqlite3_exec(raw, """
            CREATE TRIGGER simulate_log_failure BEFORE INSERT ON reviews
            BEGIN SELECT RAISE(ABORT, 'test failure'); END
            """, nil, nil, nil), SQLITE_OK)
        do {
            try db.reviewIELTS(item, grade: .easy, listening: true, extra: false, now: later)
            fail("An IELTS review advanced without its history event")
        } catch { }
        XCTAssertEqual(try db.ieltsProgress()[item.id], progress)
    }

    func testCatalogRejectsMalformedOrDuplicateWords() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("words.json")
        let row = ["word": "Title", "translation": "标题", "usage": "the title of a book", "example": "The book has a short title."]
        try JSONSerialization.data(withJSONObject: [row]).write(to: url)
        let words = try IELTSWord.load(from: url, expectedCount: 1)
        XCTAssertEqual(words.first?.id, "ielts:title")
        XCTAssertEqual(words.first?.card().due, .distantFuture)
        XCTAssertEqual(words.first?.card().context, row["example"])
        XCTAssertTrue((try? IELTSWord.load(from: url)) == nil)
        var duplicate = row
        duplicate["word"] = "title"
        try JSONSerialization.data(withJSONObject: [row, duplicate]).write(to: url)
        XCTAssertTrue((try? IELTSWord.load(from: url, expectedCount: 2)) == nil)
        var missingUsage = row
        missingUsage["usage"] = " "
        try JSONSerialization.data(withJSONObject: [missingUsage]).write(to: url)
        XCTAssertTrue((try? IELTSWord.load(from: url, expectedCount: 1)) == nil)
    }
}
