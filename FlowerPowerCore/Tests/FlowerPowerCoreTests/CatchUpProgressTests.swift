//
//  CatchUpProgressTests.swift
//  FlowerPowerCoreTests
//
//  Saying how far a catch-up has got must not change where it gets to.
//

import Foundation
import Testing
@testable import FlowerPowerCore

@Suite("Catching up, narrated")
struct CatchUpProgressTests {

    private let epoch = Date(timeIntervalSince1970: 1_700_000_000)

    /// Collects what it is told. A class behind a lock, since the engine
    /// requires something it could call from anywhere.
    private final class Heard: @unchecked Sendable {
        private let lock = NSLock()
        private var steps: [CatchUpProgress] = []
        func hear(_ step: CatchUpProgress) { lock.lock(); steps.append(step); lock.unlock() }
        var all: [CatchUpProgress] { lock.lock(); defer { lock.unlock() }; return steps }
    }

    private func colony() -> Simulation {
        Simulation.newGame(at: HiveLocation(type: .livingTreeCavity), startingAt: epoch, seed: 42)
    }

    @Test("A narrated catch-up is the same catch-up")
    func narrationChangesNothing() throws {
        let later = epoch.addingTimeInterval(20 * 2 * 3600)
        var quiet = colony()
        var narrated = colony()
        let heard = Heard()

        let plain = quiet.advance(to: later)
        let told = narrated.advance(to: later) { heard.hear($0) }

        #expect(plain == told)
        // The colonies themselves and not their bytes: a save lists the
        // stores in whatever order a dictionary hashed to this run.
        #expect(quiet.clock == narrated.clock)
        #expect(quiet.snapshot() == narrated.snapshot())
        #expect(quiet.world.hive.resources == narrated.world.hive.resources)
        #expect(quiet.world.hive.adultCount == narrated.world.hive.adultCount)
        #expect(!heard.all.isEmpty)
    }

    @Test("It is told once a hive day, in order, and ends at the end")
    func oncePerDayInOrder() throws {
        var simulation = colony()
        let heard = Heard()
        let report = simulation.advance(to: epoch.addingTimeInterval(20 * 2 * 3600)) { heard.hear($0) }

        let steps = heard.all
        #expect(steps.count == report.daysSimulated)
        #expect(steps.map(\.daysDone) == Array(1...steps.count))
        #expect(steps.allSatisfy { $0.daysTotal == report.daysSimulated })
        let last = try #require(steps.last)
        #expect(last.fraction == 1)
        #expect(last.day == simulation.clock.day)
        #expect(last.season == Season(day: simulation.clock.day))
        #expect(last.year == 1)
    }

    @Test("Nothing to catch up on says nothing")
    func nothingPending() {
        var simulation = colony()
        let heard = Heard()
        _ = simulation.advance(to: epoch) { heard.hear($0) }
        #expect(heard.all.isEmpty)
    }
}
