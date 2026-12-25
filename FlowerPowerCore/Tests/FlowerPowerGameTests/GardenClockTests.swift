//
//  GardenClockTests.swift
//  FlowerPowerGameTests
//
//  How long a photograph has, in the player's days and not the hive's.
//

import Foundation
import Testing
@testable import FlowerPowerCore
@testable import FlowerPowerGame

@Suite("The garden's clock")
struct GardenClockTests {

    private let epoch = Date(timeIntervalSince1970: 1_700_000_000)
    private let hour: TimeInterval = 3600
    private let day: TimeInterval = 86_400

    private func patch(
        _ name: String = "Bramble", id: UInt64 = 1, vigour: Double = 1,
        bestUntil: Date? = nil, goneBy: Date? = nil, lifeLeft: Double? = nil
    ) -> PatchSummary {
        PatchSummary(
            id: EntityID(rawValue: id), photoLocalIdentifier: "p\(id)", speciesName: name,
            isIdentified: true, rarity: .common, distanceMetres: 200,
            isInBloom: vigour > 0, isWithinRange: true, remainingFraction: 1,
            foragersWorkingIt: 0, discoveredAt: epoch, vigour: vigour,
            origin: .photographed, sharedBy: nil, taxon: nil, nectarIsOutOfReach: false,
            bestUntil: bestUntil, goneBy: goneBy, lifeLeft: lifeLeft
        )
    }

    private func colony() -> Simulation {
        var simulation = Simulation.newGame(
            at: HiveLocation(type: .livingTreeCavity), startingAt: epoch, seed: 42
        )
        simulation.registerPhotograph(
            photoLocalIdentifier: "photo", species: FlowerCatalogue.whiteClover,
            confidence: 0.9, takenAt: epoch
        )
        return simulation
    }

    // MARK: - The dates a snapshot carries

    @Test("A new photograph is at its best for five of the player's days, and gone in fifteen")
    func aNewPhotographsDates() throws {
        let simulation = colony()
        let patch = try #require(simulation.snapshot().patches.first { $0.origin == .photographed })
        let now = simulation.clock.date(atTick: simulation.clock.tick)

        // Sixty hive days at two hours each, give or take the day it was
        // taken on. Spring and summer, so no short winter days in it.
        let best = try #require(patch.bestUntil).timeIntervalSince(now)
        let gone = try #require(patch.goneBy).timeIntervalSince(now)
        #expect(abs(best - 5 * day) < 5 * hour, "\(best / day) days")
        #expect(gone > best)
        #expect(patch.lifeLeft == 1)
        #expect(GardenClock.phase(of: patch) == .atItsBest(until: try #require(patch.bestUntil)))
        #expect(GardenClock.petals(for: patch) == GardenClock.petalCount)
    }

    @Test("The dates are when the engine does it")
    func theDatesAreTheEngines() throws {
        var simulation = colony()
        let first = try #require(simulation.snapshot().patches.first { $0.origin == .photographed })
        let bestUntil = try #require(first.bestUntil)
        let goneBy = try #require(first.goneBy)

        // Walk to each date and look: full strength the tick before, less
        // the tick it arrives; something left the tick before, nothing after.
        func photograph() throws -> PatchSummary {
            try #require(simulation.snapshot().patches.first { $0.id == first.id })
        }
        _ = simulation.advance(to: bestUntil.addingTimeInterval(-1))
        #expect(try photograph().vigour == 1)
        #expect(try photograph().bestUntil == bestUntil, "the date does not move as it nears")
        _ = simulation.advance(to: bestUntil.addingTimeInterval(1))
        #expect(try photograph().vigour < 1)
        #expect(try photograph().bestUntil == nil)
        #expect(try photograph().goneBy == goneBy)

        _ = simulation.advance(to: goneBy.addingTimeInterval(-1))
        #expect(try photograph().vigour > 0)
        _ = simulation.advance(to: goneBy.addingTimeInterval(1))
        #expect(try photograph().hasFaded)
        #expect(try photograph().goneBy == nil)
        #expect(GardenClock.phase(of: try photograph()) == .goneOver)
        #expect(GardenClock.petals(for: try photograph()) == 0)
    }

    @Test("A summary written before there were dates still reads")
    func olderSummariesDecode() throws {
        let data = try JSONEncoder().encode(patch(bestUntil: epoch, goneBy: epoch, lifeLeft: 0.5))
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        for key in ["bestUntil", "goneBy", "lifeLeft"] { object.removeValue(forKey: key) }
        let older = try JSONDecoder().decode(
            PatchSummary.self, from: JSONSerialization.data(withJSONObject: object)
        )
        #expect(older.bestUntil == nil && older.goneBy == nil && older.lifeLeft == nil)
        #expect(GardenClock.phase(of: older) == .lasting)
    }

    // MARK: - Petals

    @Test("Petals fall one at a time and the last hangs on")
    func petals() {
        #expect(GardenClock.petals(for: patch(lifeLeft: 1)) == 5)
        #expect(GardenClock.petals(for: patch(lifeLeft: 0.81)) == 5)
        #expect(GardenClock.petals(for: patch(lifeLeft: 0.8)) == 4)
        #expect(GardenClock.petals(for: patch(lifeLeft: 0.41)) == 3)
        #expect(GardenClock.petals(for: patch(vigour: 0.02, lifeLeft: 0.01)) == 1)
        #expect(GardenClock.petals(for: patch(vigour: 0, lifeLeft: 0)) == 0)
        // One that never fades keeps them all.
        #expect(GardenClock.petals(for: patch()) == 5)
    }

    // MARK: - Words

    @Test("A stretch of time is said the way a person would")
    func spans() {
        #expect(GardenClock.span(20 * 60) == "less than an hour")
        #expect(GardenClock.span(hour) == "an hour")
        #expect(GardenClock.span(6 * hour) == "6 hours")
        #expect(GardenClock.span(26 * hour) == "a day")
        #expect(GardenClock.span(5 * day) == "5 days")
        #expect(GardenClock.span(10 * day) == "10 days")
        #expect(GardenClock.span(15 * day) == "a fortnight")
        #expect(GardenClock.span(21 * day) == "3 weeks")
    }

    @Test("The rule is said in the player's days")
    func theRule() {
        let rule = GardenClock.rule(config: .standard, realSecondsPerTick: SimClock.defaultRealSecondsPerTick)
        #expect(rule == "A photograph is at its best for about 5 days of yours, then fades over the next 10 days.")
        #expect(!rule.contains("month"))
    }

    @Test("Each photograph has a line")
    func lines() {
        let now = epoch
        #expect(GardenClock.line(for: patch(bestUntil: now + 3 * day, goneBy: now + 13 * day, lifeLeft: 0.9), now: now)
                == "At its best for 3 days more")
        #expect(GardenClock.line(for: patch(vigour: 0.5, goneBy: now + 5 * hour, lifeLeft: 0.3), now: now)
                == "Fading. Gone in 5 hours")
        #expect(GardenClock.line(for: patch(vigour: 0, lifeLeft: 0), now: now) == "Gone over")
        #expect(GardenClock.badge(for: patch(bestUntil: now + 3 * day, lifeLeft: 0.9), now: now) == "3 d")
        #expect(GardenClock.badge(for: patch(vigour: 0.5, goneBy: now + 5 * hour, lifeLeft: 0.3), now: now) == "5 h")
    }

    // MARK: - The garden as a whole

    @Test("The garden says what comes next")
    func theGardenInASentence() {
        let now = epoch
        let garden = [
            patch("Bramble", id: 1, bestUntil: now + 4 * day, goneBy: now + 14 * day, lifeLeft: 0.9),
            patch("Ivy", id: 2, vigour: 0.4, goneBy: now + 2 * day, lifeLeft: 0.2),
            patch("Heather", id: 3, vigour: 0, lifeLeft: 0),
        ]
        let summary = GardenClock.summary(of: garden)
        #expect(summary.atTheirBest == 1 && summary.fading == 1 && summary.goneOver == 1)
        #expect(summary.next == .goes(name: "Ivy", on: now + 2 * day))
        #expect(GardenClock.sentence(for: summary, now: now)
                == "1 at its best, 1 fading, 1 gone over. Ivy is gone in 2 days.")
    }

    @Test("A garden with nothing left says so, and an empty one says that")
    func spentAndEmpty() {
        let spent = GardenClock.summary(of: [
            patch(id: 1, vigour: 0, lifeLeft: 0), patch(id: 2, vigour: 0, lifeLeft: 0),
        ])
        #expect(spent.isSpent)
        #expect(GardenClock.sentence(for: spent, now: epoch)
                == "All 2 of your flowers have gone over. The bees are living on what grows wild.")
        let empty = GardenClock.summary(of: [])
        #expect(empty.isEmpty && !empty.isSpent)
        #expect(GardenClock.sentence(for: empty, now: epoch) == "Nothing photographed yet.")
    }
}
