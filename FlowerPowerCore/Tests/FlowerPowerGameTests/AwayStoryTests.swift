//
//  AwayStoryTests.swift
//  FlowerPowerGameTests
//
//  The time away, in sentences.
//

import Foundation
import Testing
@testable import FlowerPowerCore
@testable import FlowerPowerGame

@Suite("The time away, told")
struct AwayStoryTests {

    @Test("A quiet absence has nothing to tell")
    func quiet() {
        var report = CatchUpReport()
        report.daysSimulated = 3
        #expect(AwayStory.sentences(for: report).isEmpty)
        #expect(AwayStory.paragraph(for: report) == "")
    }

    @Test("More of them, or fewer, is always said when anything was born or died")
    func theCount() {
        var report = CatchUpReport()
        report.emerged = [.worker: 120, .drone: 10]
        report.died = [.oldAge: 80]
        #expect(AwayStory.sentences(for: report) == ["There are 3,000 more of them than when you left."])
        report.died = [.oldAge: 200]
        #expect(AwayStory.sentences(for: report) == ["There are 4,200 fewer of them than when you left."])
        // One bee of the engine's is sixty, so there is no "one fewer".
        report.died = [.oldAge: 131]
        #expect(AwayStory.sentences(for: report) == ["There are 60 fewer of them than when you left."])
        report.died = [.oldAge: 130]
        #expect(AwayStory.sentences(for: report) == ["There are as many of them as when you left."])
    }

    @Test("The queen comes first, and how it ended for her")
    func theQueen() {
        var report = CatchUpReport()
        report.queenLost = true
        #expect(AwayStory.sentences(for: report).first == "They lost their queen.")
        report.queenMated = true
        #expect(AwayStory.sentences(for: report).first == "They lost their queen, raised another, and she is mated.")

        var other = CatchUpReport()
        other.superseded = true
        other.swarmed = true
        #expect(AwayStory.sentences(for: other) == [
            "They replaced their queen with a daughter of hers.",
            "A swarm left with the old queen.",
        ])
    }

    @Test("Raids say how many and what they cost")
    func raids() {
        var report = CatchUpReport()
        report.attacks = [.skunk, .hornet, .skunk]
        report.storesRaided = 41.6
        #expect(AwayStory.sentences(for: report) == ["They were raided 3 times, and lost 1.7 kg of stores."])
        report.attacks = [.skunk]
        report.storesRaided = 0
        #expect(AwayStory.sentences(for: report) == ["They were raided once, and lost nothing by it."])
    }

    @Test("An ending is the whole of the story")
    func anEnding() {
        var report = CatchUpReport()
        report.collapsed = true
        report.starved = true
        report.swarmed = true
        report.attacks = [.skunk]
        #expect(AwayStory.sentences(for: report) == ["The colony starved, and did not come through."])
        report.starved = false
        #expect(AwayStory.sentences(for: report) == ["The colony did not come through it."])
    }

    @Test("Never more than four sentences")
    func atMostFour() {
        var report = CatchUpReport()
        report.queenLost = true
        report.layingWorkers = true
        report.swarmed = true
        report.emerged = [.worker: 5]
        report.starved = true
        report.attacks = [.skunk]
        report.groundedDays = 9
        report.milestones = [.firstFlower]
        #expect(AwayStory.sentences(for: report).count == 4)
    }

    @Test("How long it was is said in both clocks")
    func elapsed() {
        var report = CatchUpReport()
        #expect(AwayStory.elapsed(for: report, realSecondsPerDay: 7200) == "A few hours passed in the hive")
        report.daysSimulated = 1
        #expect(AwayStory.elapsed(for: report, realSecondsPerDay: 7200) == "A day passed in the hive")
        report.daysSimulated = 12
        #expect(AwayStory.elapsed(for: report, realSecondsPerDay: 7200) == "12 days passed in the hive, a day of yours")
        report.daysSimulated = 365
        #expect(AwayStory.elapsed(for: report, realSecondsPerDay: 7200) == "365 days passed in the hive, 4 weeks of yours")
    }
}

@Suite("Two clocks, and what a unit is")
struct TwoClocksTests {

    @Test("The hive's day and year are said in the player's time")
    func rates() {
        let rate = TwoClocks.rates(realSecondsPerTick: SimClock.defaultRealSecondsPerTick)
        #expect(rate.day == "2 hours")
        #expect(rate.year == "4 weeks")
        let text = TwoClocks.explanation(hive: .summer, outside: .winter, realSecondsPerTick: 300)
        #expect(text.contains("2 hours of yours"))
        #expect(!text.contains("agree"))
        #expect(TwoClocks.explanation(hive: .winter, outside: .winter, realSecondsPerTick: 300)
            .hasPrefix("They happen to agree today"))
        #expect(TwoClocks.headline(hive: .summer, outside: .winter) == "Summer in the hive, winter where you are")
    }

    @Test("A unit is never said: it is forty grams, and the scale is explained in words")
    func aUnit() {
        #expect(ColonyScale.gramsPerUnit == 40)
        #expect(25.0.asWeight == "1 kg")
        #expect(ColonyScale.explanation.contains("one bee for every sixty"))
        #expect(!ColonyScale.explanation.contains("unit"))
    }

    @Test("A load has a word, and the word follows the colour")
    func loadWords() {
        #expect(DashboardSummary.loadWord(dominantLevel: 0.001) == "a trace")
        #expect(DashboardSummary.loadWord(dominantLevel: 0.02) == "a light load")
        #expect(DashboardSummary.loadWord(dominantLevel: 0.3) == "a heavy load")
        #expect(DashboardSummary.loadWord(dominantLevel: 0.6) == "overrun")
    }

    @Test("Every alert leads somewhere")
    func remedies() {
        #expect(DashboardSummary.remedy(for: .winterStoresLow).page == .lookFor)
        #expect(DashboardSummary.remedy(for: .queenless).page == .queen)
        #expect(DashboardSummary.remedy(for: .disease).page == .health)
        #expect(DashboardSummary.remedy(for: .tooCold).page == .nest)
        #expect(!DashboardSummary.remedy(for: .underAttack).label.isEmpty)
    }
}
