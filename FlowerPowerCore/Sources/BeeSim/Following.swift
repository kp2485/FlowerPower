//
//  Following.swift
//  BeeSim
//
//  `beesim --follow`: what following a swarm costs.
//
//  Phase 3 changed what following means. It used to found a colony in a new
//  country on the first day of spring with the garden beside it. Now the
//  swarm settles on the map the colony was already on, on the day it left —
//  high summer, usually — and the garden stays where it was planted. That is
//  a harder start, and how much harder is a number rather than an opinion.
//
//  Every trial runs one colony to its first swarm and then plays the choice
//  out each way from that same moment: staying, following as it used to be,
//  and following to a cavity on the map. Each is run for a year from the
//  decision with the same player behind it, one who goes on photographing.
//

import Foundation
import FlowerPowerCore

enum Following {

    enum Arm: String, CaseIterable {
        /// Stay with the colony that is left and let the swarm go.
        case stay
        /// Before Phase 3: a new country, the first day of spring, the garden
        /// carried along.
        case newCountry = "new country (before)"
        /// The nearest free cavity on the map.
        case nearest = "nearest site"
        /// The roomiest cavity on offer, nearest if several are.
        case roomiest = "roomiest site"
        /// Wherever the swarm's own scouts agreed to go: see `SwarmDebate`.
        /// The colonies counted are the swarms that did agree.
        case scouts = "the scouts' choice"
        /// The nearest, but arriving the next spring instead of today. Not
        /// something the game does: the same move with the calendar taken
        /// out, so the cost of the season can be told from the cost of the
        /// distance.
        case nearestNextSpring = "nearest site, next spring"
        /// Not a swarm at all: the whole colony leaving for the nearest
        /// cavity on day 30, before it would have swarmed. (Day 60 until
        /// 2026-12-25, which a colony founded from ten thousand bees has
        /// usually swarmed by.) What the Move
        /// button does, measured beside the choices it sits next to.
        case moveHouse = "move the whole colony, day 30"
    }

    struct Outcome {
        /// Alive at the first spring after the decision.
        var sawSpring = false
        /// Alive a year after the decision.
        var aliveAfterAYear = false
        var peakPopulation = 0
        var distance = 0.0
    }

    private final class Box: @unchecked Sendable {
        private var storage: [[Arm: Outcome]?]
        private let lock = NSLock()
        init(count: Int) { storage = Array(repeating: nil, count: count) }
        func set(_ value: [Arm: Outcome]?, at index: Int) {
            lock.lock(); storage[index] = value; lock.unlock()
        }
        var values: [[Arm: Outcome]?] {
            lock.lock(); defer { lock.unlock() }
            return storage
        }
    }

    /// Plays a colony for a year from where it stands.
    private static func play(
        _ start: Simulation, tag: String, palette: [FlowerSpecies], restockEvery: Int, at date: Date,
        traceEvery: Int = 0
    ) -> Outcome {
        var simulation = start
        var outcome = Outcome()
        let began = simulation.day
        func trace() {
            let hive = simulation.hive
            let adults: Int = hive.adultCount
            let brood: Int = hive.broodCount
            let honey: String = String(format: "%.1f", hive.resources[.honey])
            let columns: [(String, Int)] = [
                ("  day \(simulation.day)", 11), ("\(simulation.season)", 8),
                ("adults \(adults)", 13), ("brood \(brood)", 11),
                ("comb \(hive.comb.builtCells)", 11), ("honey \(honey)", 13),
                ("flowers \(simulation.patches.count)+\(simulation.wildPatches.count)", 0)
            ]
            var line = ""
            for (text, width) in columns {
                line += width > 0 ? text.padding(toLength: width, withPad: " ", startingAt: 0) : text
            }
            print(line)
        }
        if traceEvery > 0 { print(tag); trace() }
        // The first spring after the decision: the next day the calendar
        // comes round to the start of a year.
        let springDay = (began / Season.daysPerYear + 1) * Season.daysPerYear

        for elapsed in 0..<Season.daysPerYear {
            _ = simulation.stepDay()
            outcome.peakPopulation = max(outcome.peakPopulation, simulation.hive.population)
            if traceEvery > 0, (elapsed + 1) % traceEvery == 0 || simulation.hive.isCollapsed { trace() }
            if simulation.day == springDay { outcome.sawSpring = !simulation.hive.isCollapsed }
            if simulation.hive.isCollapsed { return outcome }

            if restockEvery > 0, elapsed > 0, elapsed % restockEvery == 0 {
                simulation.pruneDepletedPatches()
                for index in 0..<3 {
                    simulation.registerPhotograph(
                        photoLocalIdentifier: "\(tag)-\(elapsed)-\(index)",
                        species: palette[(elapsed + index) % palette.count],
                        confidence: 0.9, takenAt: date
                    )
                }
            }
        }
        outcome.aliveAfterAYear = !simulation.hive.isCollapsed
        if simulation.day < springDay { outcome.sawSpring = false }
        return outcome
    }

    /// One colony to its first swarm, then every arm from there. Nil if it
    /// never swarmed.
    private static func trial(
        _ trial: Int, config: SimulationConfig, palette: [FlowerSpecies],
        patches: Int, restockEvery: Int, start: Date, traceEvery: Int = 0
    ) -> [Arm: Outcome]? {
        let seed = Trials.seed(forTrial: trial)
        var parent = Simulation.newGame(
            at: HiveLocation(type: .livingTreeCavity), startingAt: start, config: config, seed: seed
        )
        for index in 0..<patches {
            parent.registerPhotograph(
                photoLocalIdentifier: "t\(trial)-\(index)", species: palette[index % palette.count],
                confidence: 0.9, takenAt: start
            )
        }
        var day = 0
        var early: Simulation?
        while parent.world.lastSwarm == nil, day < 2 * Season.daysPerYear, !parent.hive.isCollapsed {
            _ = parent.stepDay()
            day += 1
            if day == 30, parent.world.lastSwarm == nil { early = parent }
            if restockEvery > 0, day % restockEvery == 0 {
                parent.pruneDepletedPatches()
                for index in 0..<3 {
                    parent.registerPhotograph(
                        photoLocalIdentifier: "t\(trial)d\(day)-\(index)",
                        species: palette[(day + index) % palette.count],
                        confidence: 0.9, takenAt: start
                    )
                }
            }
        }
        guard parent.world.lastSwarm != nil, !parent.hive.isCollapsed else { return nil }

        var results: [Arm: Outcome] = [:]
        func run(_ arm: Arm, _ simulation: Simulation?, distance: Double = 0) {
            guard let simulation else { return }
            var outcome = play(
                simulation, tag: "t\(trial) \(arm.rawValue)", palette: palette,
                restockEvery: restockEvery, at: start, traceEvery: traceEvery
            )
            outcome.distance = distance
            results[arm] = outcome
        }

        var stayed = parent
        stayed.forgetLastSwarm()
        run(.stay, stayed)

        let followSeed = seed &+ 99
        run(.newCountry, parent.followingSwarm(
            to: HiveLocation(type: .livingTreeCavity), startingAt: start, seed: followSeed
        ))

        let options = parent.siteOptions()
        if let nearest = options.first {
            run(.nearest, parent.followingSwarm(
                toSiteAt: nearest.chunk, startingAt: start, seed: followSeed
            ), distance: nearest.distanceMetres)
            run(.nearestNextSpring, parent.followingSwarm(
                toSiteAt: nearest.chunk, startingAt: start, seed: followSeed, keepingCalendar: false
            ), distance: nearest.distanceMetres)
        }
        // `max` keeps the first of equals, and the list is nearest first.
        if let roomiest = options.max(by: { $0.siteType.maximumCells < $1.siteType.maximumCells }) {
            run(.roomiest, parent.followingSwarm(
                toSiteAt: roomiest.chunk, startingAt: start, seed: followSeed
            ), distance: roomiest.distanceMetres)
        }
        if let chosen = parent.world.lastSwarm?.debate?.chosen,
           let option = options.first(where: { $0.chunk == chosen }) {
            run(.scouts, parent.followingSwarm(
                toSiteAt: option.chunk, startingAt: start, seed: followSeed
            ), distance: option.distanceMetres)
        }
        if var moved = early, let nearest = moved.siteOptions().first,
           moved.abscond(to: nearest.chunk) {
            run(.moveHouse, moved, distance: nearest.distanceMetres)
        }
        return results
    }

    static func report(
        trials: Int, config: SimulationConfig, palette: [FlowerSpecies],
        patches: Int, restockEvery: Int, start: Date, trace: (trial: Int, every: Int)? = nil
    ) {
        // One colony, every choice, written out: the aggregate says how many
        // died and this says of what.
        if let trace {
            _ = trial(
                trace.trial, config: config, palette: palette,
                patches: patches, restockEvery: restockEvery, start: start, traceEvery: trace.every
            )
            return
        }
        let box = Box(count: trials)
        DispatchQueue.concurrentPerform(iterations: trials) { index in
            box.set(trial(
                index, config: config, palette: palette,
                patches: patches, restockEvery: restockEvery, start: start
            ), at: index)
        }
        let swarmed = box.values.compactMap { $0 }

        print("FOLLOWING  \(trials) colonies, \(swarmed.count) of which swarmed; each choice played for a year")
        print("\(patches) flowers to begin with"
              + (restockEvery > 0 ? ", three more every \(restockEvery) days" : ", none added"))
        print(String(repeating: "=", count: 88))
        print("choice".padding(toLength: 30, withPad: " ", startingAt: 0)
              + "colonies".padding(toLength: 10, withPad: " ", startingAt: 0)
              + "saw spring".padding(toLength: 14, withPad: " ", startingAt: 0)
              + "alive in a year".padding(toLength: 18, withPad: " ", startingAt: 0)
              + "median peak".padding(toLength: 14, withPad: " ", startingAt: 0)
              + "mean flight")
        for arm in Arm.allCases {
            let outcomes = swarmed.compactMap { $0[arm] }
            guard !outcomes.isEmpty else { continue }
            let count = Double(outcomes.count)
            let spring = Double(outcomes.filter(\.sawSpring).count) / count
            let year = Double(outcomes.filter(\.aliveAfterAYear).count) / count
            let peaks = outcomes.map(\.peakPopulation).sorted()
            let flight = outcomes.map(\.distance).reduce(0, +) / count
            func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }
            print(arm.rawValue.padding(toLength: 30, withPad: " ", startingAt: 0)
                  + "\(outcomes.count)".padding(toLength: 10, withPad: " ", startingAt: 0)
                  + percent(spring).padding(toLength: 14, withPad: " ", startingAt: 0)
                  + percent(year).padding(toLength: 18, withPad: " ", startingAt: 0)
                  + "\(peaks[peaks.count / 2])".padding(toLength: 14, withPad: " ", startingAt: 0)
                  + (flight > 0 ? "\(Int(flight)) m" : "-"))
        }
    }
}
