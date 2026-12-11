import Foundation

extension Scheduler {
    public static let dailyNewIELTSLimit = 8

    public static func mixedPracticeQueue(personal: [Vocabulary], ielts: [Vocabulary], extra: Bool = false,
                                          at now: Date = Date(), avoiding previous: [String] = [],
                                          newIELTSLimit: Int = dailyNewIELTSLimit) -> [Vocabulary] {
        var generator = SystemRandomNumberGenerator()
        return mixedPracticeQueue(personal: personal, ielts: ielts, extra: extra, at: now,
                                  avoiding: previous, newIELTSLimit: newIELTSLimit, using: &generator)
    }

    public static func mixedPracticeQueue<R: RandomNumberGenerator>(personal: [Vocabulary], ielts: [Vocabulary],
                                                                    extra: Bool = false, at now: Date = Date(),
                                                                    avoiding previous: [String] = [],
                                                                    newIELTSLimit: Int = dailyNewIELTSLimit,
                                                                    using generator: inout R) -> [Vocabulary] {
        guard !ielts.isEmpty else {
            return extra ? extraPracticeQueue(personal, at: now, avoiding: previous, using: &generator)
                         : practiceQueue(personal, at: now, avoiding: previous, using: &generator)
        }
        let limit = extra ? extraPracticeLimit : 20
        // A term found in both sources keeps its paper context and personal review history.
        var seen = Set<String>()
        func unique(_ card: Vocabulary) -> Bool {
            // Catalog headwords are lowercase ASCII; only reader selections need PDF layout repair.
            let key = card.text.utf8.allSatisfy { (97...122).contains($0) } ? card.text : TextTools.key(card.text)
            return !key.isEmpty && seen.insert(key).inserted
        }
        let paperPool = personal.filter(unique)
        let examPool = ielts.filter(unique)
        let examSlots = min(examPool.count, max(limit * 2 / 5, limit - paperPool.count))
        let paperSlots = min(paperPool.count, limit - examSlots)
        func pick(_ pool: [Vocabulary], _ count: Int) -> [Vocabulary] {
            extraPracticeQueue(pool, at: now, limit: count, avoiding: previous, using: &generator)
        }

        let paperCards: [Vocabulary]
        let examCards: [Vocabulary]
        if extra {
            paperCards = pick(paperPool, paperSlots)
            examCards = pick(examPool, examSlots)
        } else {
            let duePaper = pick(paperPool.filter { $0.due <= now }, paperSlots)
            paperCards = duePaper + pick(paperPool.filter { $0.due > now }, paperSlots - duePaper.count)

            let dueExam = pick(examPool.filter { $0.due <= now }, examSlots)
            let remaining = examSlots - dueExam.count
            let unseen = pick(examPool.filter { $0.due == .distantFuture }, remaining)
            let introductions = unseen.prefix(max(0, newIELTSLimit))
            let early = pick(examPool.filter { $0.due > now && $0.due != .distantFuture },
                             remaining - introductions.count)
            // Even a learner with only a few paper words gets a full round. If the new-word
            // allowance is spent, the store treats any extra unseen cards as optional practice.
            let additional = unseen.dropFirst(introductions.count).prefix(remaining - introductions.count - early.count)
            examCards = dueExam + introductions + early + additional
        }

        // Mix the sources in short blocks so even a partly completed round includes both.
        // Shuffle the positions, retaining the due-first order *within* each source.
        var papers = paperCards[...]
        var exams = examCards[...]
        var group: [Vocabulary] = []
        while !papers.isEmpty || !exams.isEmpty {
            var positions = Array(repeating: false, count: min(3, papers.count))
            positions += Array(repeating: true, count: min(2, exams.count))
            positions.shuffle(using: &generator)
            for isExam in positions {
                group.append(isExam ? exams.removeFirst() : papers.removeFirst())
            }
        }
        if !paperCards.isEmpty, !examCards.isEmpty, group.map(\.id) == previous {
            let examIDs = Set(examCards.map(\.id))
            let examFirst = examIDs.contains(group[0].id)
            if let change = group.firstIndex(where: { examIDs.contains($0.id) != examFirst }) {
                group.swapAt(change - 1, change)
            }
        }
        return group
    }
}
