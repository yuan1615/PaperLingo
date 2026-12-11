import CSQLite
import Foundation

public struct IELTSWord: Decodable, Identifiable, Equatable, Sendable {
    public let word: String
    public let translation: String
    public let usage: String
    public let example: String
    public let exampleTranslation: String?

    public var id: String { "ielts:" + word.lowercased() }

    public init(word: String, translation: String, usage: String, example: String, exampleTranslation: String? = nil) {
        self.word = word
        self.translation = translation
        self.usage = usage
        self.example = example
        self.exampleTranslation = exampleTranslation
    }

    public static func load(from url: URL, expectedCount: Int = 2000) throws -> [IELTSWord] {
        let words = try JSONDecoder().decode([IELTSWord].self, from: Data(contentsOf: url))
        guard words.count == expectedCount, Set(words.map(\.id)).count == words.count else {
            throw ResearchError.message("雅思词表的数量有误或包含重复词条。")
        }
        for entry in words {
            let fields = [entry.word, entry.translation, entry.usage, entry.example]
            guard entry.word == entry.word.trimmingCharacters(in: .whitespacesAndNewlines),
                  fields.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
                throw ResearchError.message("雅思词表中有不完整的词条。")
            }
        }
        return words
    }

    public func card(progress: IELTSProgress? = nil, at now: Date = Date()) -> Vocabulary {
        Vocabulary(id: id, text: word, translation: translation,
                   kind: word.contains(where: \.isWhitespace) ? "短语" : "单词",
                   context: example, paperID: "", paperTitle: "雅思词库", page: 0,
                   lookups: 0, lapses: progress?.lapses ?? 0, stage: progress?.stage ?? 0,
                   due: progress?.due ?? .distantFuture, created: progress?.introduced ?? now,
                   lastSeen: progress?.lastReviewed ?? now)
    }
}

public struct IELTSProgress: Codable, Equatable, Sendable {
    public let stage: Int
    public let lapses: Int
    public let due: Date
    public let introduced: Date
    public let lastReviewed: Date
}

extension Database {
    public func ieltsProgress() throws -> [String: IELTSProgress] {
        let records = try rows("SELECT word_id,stage,lapses,due,introduced,last_reviewed FROM ielts_progress") { row in
            (text(row, 0), IELTSProgress(stage: Int(sqlite3_column_int(row, 1)), lapses: Int(sqlite3_column_int(row, 2)),
                                         due: date(row, 3), introduced: date(row, 4), lastReviewed: date(row, 5)))
        }
        return Dictionary(uniqueKeysWithValues: records)
    }

    public func reviewIELTS(_ entry: IELTSWord, grade: Grade, listening: Bool, extra: Bool, now: Date = Date()) throws {
        let mode = listening ? "listening" : "recognition"
        let timestamp = now.timeIntervalSince1970
        if extra {
            // A catalog word may have no scheduled review yet. Preserve its NULL next_due.
            try write("""
                INSERT INTO reviews(word_id,grade,mode,created,next_due)
                VALUES(?, ?, ?, ?, (SELECT due FROM ielts_progress WHERE word_id=?))
                """, [entry.id, grade.rawValue, "extra_" + mode, timestamp, entry.id])
            return
        }
        try exec("BEGIN IMMEDIATE")
        do {
            let stage = try rows("SELECT stage FROM ielts_progress WHERE word_id=?", [entry.id]) {
                Int(sqlite3_column_int($0, 0))
            }.first ?? 0
            let next = Scheduler.next(stage: stage, grade: grade, now: now)
            let due = next.due.timeIntervalSince1970
            try write("""
                INSERT INTO ielts_progress(word_id,stage,lapses,due,introduced,last_reviewed)
                VALUES(?,?,?,?,?,?)
                ON CONFLICT(word_id) DO UPDATE SET stage=excluded.stage, lapses=ielts_progress.lapses+excluded.lapses,
                    due=excluded.due, last_reviewed=excluded.last_reviewed
                """, [entry.id, next.stage, grade == .again ? 1 : 0, due, timestamp, timestamp])
            try write("INSERT INTO reviews(word_id,grade,mode,created,next_due) VALUES(?,?,?,?,?)",
                      [entry.id, grade.rawValue, mode, timestamp, due])
            try exec("COMMIT")
        } catch {
            try? exec("ROLLBACK")
            throw error
        }
    }
}
