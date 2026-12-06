import Foundation
import SwiftData
import Testing
@testable import LooseEnds

/// "Now" reaches Claude in the app's own order (#1046, Epic #1042 S3): the transcript carries `now.order`,
/// the ids of `ViewRules.now(...).all`, beside the unchanged groups.
@Suite("Now's own order in the transcript") struct NowTranscriptOrderTests {
    static let calendar = NowOrderTests.calendar
    static let morning = NowOrderTests.morning

    /// SplitMix64: a fixed seed gives the same cases on every run and every machine.
    struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    // MARK: AC-1

    @Test("order is Now's mixed order across the groups, without the Knäuel; the groups stay (AC-1)")
    @MainActor func orderFollowsTheMix() throws {
        let store = try TestStore()
        let dayOnly = NowOrderTests.todayOnly("Steuerbescheid")
        let anchor = NowOrderTests.anchor("Zahnarzt", 14)
        let lined = NowRuleTests.task("Wäsche", rank: 0)
        lined.nowSlot = 0
        let knaeuel = NowRuleTests.task("Keller")
        knaeuel.knaeuelAt = Self.morning
        let all = [dayOnly, anchor, lined, knaeuel]
        try NowOrderTests.insert(all, in: store)

        let transcript = TranscriptCodec.transcript(of: all, now: Self.morning, calendar: Self.calendar)

        #expect(transcript.now.order == [lined.id, anchor.id, dayOnly.id])
        #expect(transcript.now.knaeuel == knaeuel.id)
        #expect(transcript.now.today == [dayOnly.id, anchor.id])
        #expect(transcript.now.lined == [lined.id])
        #expect(transcript.nowCount == 4)
    }

    @Test("order travels through JSON as the key now.order (AC-1)")
    @MainActor func orderIsEncoded() throws {
        let store = try TestStore()
        let anchor = NowOrderTests.anchor("Zahnarzt", 14)
        let lined = NowRuleTests.task("Wäsche", rank: 0)
        lined.nowSlot = 0
        try NowOrderTests.insert([anchor, lined], in: store)
        let transcript = TranscriptCodec.transcript(of: [anchor, lined], now: Self.morning, calendar: Self.calendar)

        let json = try TranscriptCodecTests.json(transcript)
        let now = try #require(json["now"] as? [String: Any])

        #expect(now["order"] as? [String] == [lined.id.uuidString, anchor.id.uuidString])
        #expect(try TranscriptCodec.decode(Transcript.self, from: TranscriptCodec.encode(transcript)) == transcript)
    }

    // MARK: AC-5 (property, fixed seed)

    @Test("For any task set, now.order equals ViewRules.now(...).all and covers every group id once (AC-5)")
    @MainActor func orderEqualsTheRuleForAnySet() throws {
        var random = Seeded(state: 1046)
        for round in 0..<200 {
            let store = try TestStore()
            let tasks = (0..<Int.random(in: 0...12, using: &random)).map { index in
                Self.randomTask("T\(round)-\(index)", using: &random)
            }
            if !tasks.isEmpty, Bool.random(using: &random) {
                tasks.randomElement(using: &random)?.knaeuelAt = Self.morning
            }
            try NowOrderTests.insert(tasks, in: store)

            let rows = ViewRules.now(in: tasks, now: Self.morning, calendar: Self.calendar)
            let transcript = TranscriptCodec.transcript(of: tasks, now: Self.morning, calendar: Self.calendar)
            let order = try #require(transcript.now.order, "round \(round)")
            let groups = transcript.now.today + transcript.now.lined + transcript.now.waiting

            #expect(order == rows.all.map(\.id), "round \(round)")
            #expect(Set(order) == Set(groups) && order.count == groups.count, "round \(round)")
            #expect(transcript.now.knaeuel.map { !order.contains($0) } ?? true, "round \(round)")
        }
    }

    /// Any kind "Now" knows (anchor, today without time, lined, left over) or leaves out, with or without a slot.
    static func randomTask(_ text: String, using random: inout Seeded) -> TaskItem {
        let task: TaskItem
        switch Int.random(in: 0...4, using: &random) {
        case 0: task = NowOrderTests.anchor(text, Int.random(in: 9...22, using: &random), Int.random(in: 0...59, using: &random))
        case 1: task = NowOrderTests.todayOnly(text)
        case 2: task = NowRuleTests.task(text, rank: Int.random(in: 0...20, using: &random))
        case 3: task = NowRuleTests.task(text, due: Self.calendar.date(byAdding: .day, value: -Int.random(in: 1...9, using: &random), to: Self.morning))
        default: task = NowRuleTests.task(text)
        }
        if Bool.random(using: &random) { task.nowSlot = Double(Int.random(in: 0...(24 * 60 - 1), using: &random)) }
        return task
    }
}
