//
//  Fates.swift
//  BeeSim
//
//  `beesim --fates` and `beesim --fates-check`.
//
//  The first measures the table `WildColonyFates` holds: what a season does
//  to a colony nobody is tending, by ground and by time of year. It founds
//  colonies in the real engine on each kind of ground, with the wild forage
//  that ground has and no photographs, runs them for three years, and at the
//  turn of each season counts what each one was against what it had been.
//  It prints the counts for a person and the table as Swift for the engine.
//
//  The second is the check on the first. It runs *fresh* colonies — seeds the
//  table never saw — through the engine, runs the table's own chain from the
//  same starting point, and prints the two survival curves side by side. The
//  coarse model is allowed to be coarse. It is not allowed to be about a
//  different game.
//

import Foundation
import FlowerPowerCore

enum Fates {

    /// How many seasons a trial runs. Three years: long enough that most of
    /// the transitions counted are an established colony's and not a
    /// founder's.
    static let seasons = 12

    /// Below this many colonies observed in a state, a ground's own row is
    /// too thin to trust and the row pooled over every ground is used.
    static let thinRow = 40

    /// How far apart a site's hazard is allowed to be from the reference.
    ///
    /// Wide. It is a guard against a logarithm of nearly nothing, not an
    /// opinion: open comb under a branch loses colonies eight times as fast
    /// as a hollow tree does, and the map should say so.
    static let hazardRange = 0.25...10.0

    // MARK: - Running colonies

    /// What one colony was at the start and at the turn of every season.
    ///
    /// The first entry is always `.quiet`: a swarm in a bare cavity, which is
    /// what the game calls it when one settles on the map.
    static func history(
        seed: UInt64,
        site: HiveLocationType,
        biome: Biome?,
        config: SimulationConfig,
        start: Date
    ) -> [WildColonyState] {
        var simulation = Simulation.newGame(
            at: HiveLocation(type: site), startingAt: start, config: config, seed: seed
        )
        if let biome { simulation.setTerrainBiome(biome) }

        var states: [WildColonyState] = [.quiet]
        for _ in 0..<seasons {
            let ending = Season(day: simulation.day)
            var gone = false
            for _ in 0..<Season.daysPerSeason {
                _ = simulation.stepDay()
                if simulation.hive.isCollapsed {
                    gone = true
                    break
                }
            }
            if gone {
                states.append(.gone)
                break
            }
            states.append(WildColonyState(ColonyStatus.evaluate(
                hive: simulation.hive, season: ending, config: config
            )))
            if states.last == .gone { break }
        }
        return states
    }

    /// The same, for many colonies at once. Results are in trial order
    /// whatever order the cores finish in.
    static func histories(
        trials: Int,
        offset: Int,
        site: HiveLocationType,
        biome: Biome?,
        config: SimulationConfig,
        start: Date
    ) -> [[WildColonyState]] {
        let results = Results(count: trials)
        DispatchQueue.concurrentPerform(iterations: trials) { trial in
            let run = history(
                seed: Trials.seed(forTrial: offset + trial),
                site: site, biome: biome, config: config, start: start
            )
            results.set(run, at: trial)
        }
        return results.values
    }

    /// Somewhere for the cores to put what they find.
    private final class Results: @unchecked Sendable {
        private var storage: [[WildColonyState]]
        private let lock = NSLock()

        init(count: Int) { storage = Array(repeating: [], count: count) }

        func set(_ value: [WildColonyState], at index: Int) {
            lock.lock()
            storage[index] = value
            lock.unlock()
        }

        var values: [[WildColonyState]] {
            lock.lock()
            defer { lock.unlock() }
            return storage
        }
    }

    // MARK: - Counting

    /// What became of the colonies that began a season in one state.
    struct Row {
        var thriving = 0
        var quiet = 0
        var gone = 0

        var total: Int { thriving + quiet + gone }

        mutating func count(_ state: WildColonyState) {
            switch state {
            case .thriving: thriving += 1
            case .quiet: quiet += 1
            case .gone: gone += 1
            }
        }

        static func + (lhs: Row, rhs: Row) -> Row {
            Row(thriving: lhs.thriving + rhs.thriving,
                quiet: lhs.quiet + rhs.quiet,
                gone: lhs.gone + rhs.gone)
        }

        var shares: (thriving: Double, quiet: Double) {
            guard total > 0 else { return (0, 1) }
            return (Double(thriving) / Double(total), Double(quiet) / Double(total))
        }
    }

    /// Eight rows a ground: for each season, from thriving and from quiet.
    /// One of these for a colony's first year and one for the years after.
    struct Table {
        var rows = Array(repeating: Row(), count: Season.allCases.count * 2)

        static func index(_ season: Int, from state: WildColonyState) -> Int {
            season * 2 + (state == .thriving ? 0 : 1)
        }

        /// - Parameter established: count the seasons after the first year,
        ///   or only the first year's.
        mutating func count(_ history: [WildColonyState], established: Bool) {
            for step in 1..<history.count {
                let from = history[step - 1]
                guard from.isAlive else { break }
                guard (step - 1 >= WildColonyFates.firstYearSeasons) == established else { continue }
                let season = (step - 1) % Season.allCases.count
                rows[Self.index(season, from: from)].count(history[step])
            }
        }

        static func + (lhs: Table, rhs: Table) -> Table {
            var sum = Table()
            for index in sum.rows.indices { sum.rows[index] = lhs.rows[index] + rhs.rows[index] }
            return sum
        }

        /// The sixteen numbers `WildColonyFates.table(for:established:)`
        /// returns, with any row too thin to trust taken from the first of
        /// `others` that counted enough colonies — every ground together at
        /// the same age, then this ground at the other age, then every ground
        /// at the other age. A row nothing counted enough for comes from
        /// whichever counted most, rather than from nothing: a colony that
        /// is thriving at the start of its first spring on the map is rare,
        /// not impossible, and the engine has to have odds for it.
        func numbers(fallingBackOn others: [Table]) -> (values: [Double], borrowed: Int) {
            var values: [Double] = []
            var borrowed = 0
            for index in rows.indices {
                let candidates = [rows[index]] + others.map { $0.rows[index] }
                // `max` keeps the first of equals, so the order above decides.
                let row = candidates.first { $0.total >= Fates.thinRow }
                    ?? candidates.max { $0.total < $1.total }
                    ?? rows[index]
                if rows[index].total < Fates.thinRow { borrowed += 1 }
                let shares = row.shares
                values.append((shares.thriving * 1000).rounded() / 1000)
                values.append((shares.quiet * 1000).rounded() / 1000)
            }
            return (values, borrowed)
        }
    }

    /// The share of colonies still alive at the end of each year.
    static func survival(_ histories: [[WildColonyState]]) -> [Double] {
        guard !histories.isEmpty else { return [] }
        return stride(from: 4, through: seasons, by: 4).map { season in
            let alive = histories.filter { $0.count > season && $0[season].isAlive }.count
            return Double(alive) / Double(histories.count)
        }
    }

    // MARK: - The chain

    /// Runs the engine's own compiled-in table from a swarm in a bare cavity
    /// and returns the share still alive at the end of each year.
    static func chainSurvival(on biome: Biome, in site: HiveLocationType) -> [Double] {
        var thriving = 0.0
        var quiet = 1.0
        var result: [Double] = []
        for step in 0..<seasons {
            let season = Season.allCases[step % Season.allCases.count]
            let established = step >= WildColonyFates.firstYearSeasons
            let fromThriving = WildColonyFates.odds(
                from: .thriving, through: season, on: biome, in: site, established: established
            )
            let fromQuiet = WildColonyFates.odds(
                from: .quiet, through: season, on: biome, in: site, established: established
            )
            let nextThriving = thriving * fromThriving.thriving + quiet * fromQuiet.thriving
            let nextQuiet = thriving * fromThriving.quiet + quiet * fromQuiet.quiet
            thriving = nextThriving
            quiet = nextQuiet
            if step % 4 == 3 { result.append(thriving + quiet) }
        }
        return result
    }

    // MARK: - Printing

    private static func percent(_ value: Double) -> String {
        let text = String(Int((value * 100).rounded()))
        return String(repeating: " ", count: max(0, 4 - text.count)) + text + "%"
    }

    private static func pad(_ text: String, _ width: Int) -> String {
        text.count >= width ? text : text + String(repeating: " ", count: width - text.count)
    }

    private static func number(_ value: Double) -> String {
        String(format: "%.3f", value)
    }

    // MARK: - Measuring

    static func measure(trials: Int, siteTrials: Int, config: SimulationConfig, start: Date, date: String) {
        let reference = WildColonyFates.referenceSite
        print("FATES  \(trials) colonies a ground x \(seasons / 4) years, wild forage only, in a \(reference.rawValue)")
        print(String(repeating: "=", count: 78))

        var tables: [(biome: Biome, first: Table, later: Table)] = []
        var pooledFirst = Table()
        var pooledLater = Table()
        for biome in Biome.allCases {
            let runs = histories(
                trials: trials, offset: 0, site: reference, biome: biome,
                config: config, start: start
            )
            var first = Table()
            var later = Table()
            for run in runs {
                first.count(run, established: false)
                later.count(run, established: true)
            }
            pooledFirst = pooledFirst + first
            pooledLater = pooledLater + later
            tables.append((biome, first, later))
            print(pad(biome.rawValue, 11)
                  + "alive after 1, 2, 3 years:"
                  + survival(runs).map(percent).joined(separator: " "))
        }

        func line(_ label: String, _ table: Table) {
            for (offset, state) in [WildColonyState.thriving, .quiet].enumerated() {
                var text = pad(offset == 0 ? label : "", 11)
                for season in Season.allCases.indices {
                    let row = table.rows[Table.index(season, from: state)]
                    let shares = row.shares
                    let gone = row.total > 0 ? Double(row.gone) / Double(row.total) : 0
                    let cell = "\(state == .thriving ? "T" : "Q") "
                        + percent(shares.thriving) + percent(shares.quiet) + percent(gone)
                        + " n=\(row.total)"
                    text += pad(cell, 34)
                }
                print(text)
            }
        }
        for (title, pick, pooled) in [
            ("The first year", { (entry: (biome: Biome, first: Table, later: Table)) in entry.first }, pooledFirst),
            ("The years after", { (entry: (biome: Biome, first: Table, later: Table)) in entry.later }, pooledLater)
        ] {
            print("")
            print("\(title): what a season does (share ending thriving / quiet / gone, and how many were counted)")
            print(pad("", 11) + Season.allCases.map { pad("\($0.rawValue)", 34) }.joined())
            for entry in tables { line(entry.biome.rawValue, pick(entry)) }
            line("ALL", pooled)
        }

        // Sites. Each kind of nest on the ground its own seed gives it, so
        // the ratio is the cavity and not one parish.
        //
        // A site's hazard is how much faster colonies are lost in it, season
        // for season, than in the reference cavity: deaths over seasons at
        // risk, which uses every season of every colony rather than only how
        // many were left at the end.
        print("")
        print("Sites  \(siteTrials) colonies each x 2 years, on whatever ground their seed gives")
        var measured: [(site: HiveLocationType, alive: Double, kept: Double)] = []
        for site in HiveLocationType.allCases {
            let runs = histories(
                trials: siteTrials, offset: 0, site: site, biome: nil,
                config: config, start: start
            ).map { Array($0.prefix(9)) }
            var atRisk = 0
            var lost = 0
            for run in runs {
                for step in 1..<run.count {
                    atRisk += 1
                    if !run[step].isAlive { lost += 1 }
                }
            }
            let alive = Double(runs.filter { $0.count == 9 && $0[8].isAlive }.count)
                / Double(max(1, runs.count))
            // Never exactly none and never exactly all, so the logarithm is
            // always a number.
            let rate = (Double(lost) + 0.5) / (Double(atRisk) + 1)
            measured.append((site, alive, 1 - rate))
        }
        let base = measured.first { $0.site == reference }?.kept ?? 0.9
        var hazards: [(site: HiveLocationType, hazard: Double)] = []
        for entry in measured {
            let raw = log(entry.kept) / log(base)
            let hazard = min(max(raw, hazardRange.lowerBound), hazardRange.upperBound)
            hazards.append((entry.site, (hazard * 100).rounded() / 100))
            print(pad(entry.site.rawValue, 18) + "alive after 2 years:" + percent(entry.alive)
                  + "   kept a season:" + percent(entry.kept)
                  + "   hazard " + String(format: "%.2f", hazard)
                  + (raw != hazard ? "  (measured \(String(format: "%.2f", raw)), held in range)" : ""))
        }

        // The table, as the engine wants it.
        print("")
        print("// ---- paste between the MEASURED markers in WildColonyFates.swift ----")
        print("    // BEGIN MEASURED — written by `beesim --fates`; do not edit by hand.")
        print("")
        print("    /// When the table below was taken, and how.")
        print("    public static let measuredOn = \"\(date), \(trials) colonies a ground over \(seasons / 4) years, "
              + "\(siteTrials) a site over 2\"")
        print("")
        print("    /// Sixteen numbers a biome and an age: for spring, summer, autumn and")
        print("    /// winter in turn, the share of thriving colonies that ended the season")
        print("    /// thriving and quiet, then the share of quiet ones that did.")
        print("    public static func table(for biome: Biome, established: Bool) -> [Double] {")
        print("        switch (biome, established) {")
        for entry in tables {
            for (established, table, others) in [
                (false, entry.first, [pooledFirst, entry.later, pooledLater]),
                (true, entry.later, [pooledLater, entry.first, pooledFirst])
            ] {
                let numbers = table.numbers(fallingBackOn: others)
                print("        case (.\(entry.biome.rawValue), \(established)):"
                      + (numbers.borrowed > 0
                         ? "  // \(numbers.borrowed) of 8 rows too thin, taken from elsewhere in the table"
                         : ""))
                print("            return [")
                for season in 0..<4 {
                    let slice = numbers.values[(season * 4)..<(season * 4 + 4)]
                    print("                " + slice.map(number).joined(separator: ", ")
                          + (season < 3 ? "," : ""))
                }
                print("            ]")
            }
        }
        print("        }")
        print("    }")
        print("")
        print("    /// How much harder each kind of nest is to live in than the reference")
        print("    /// one: the ratio of the log of the share kept each season.")
        print("    public static func hazard(in site: HiveLocationType) -> Double {")
        print("        switch site {")
        for entry in hazards {
            print("        case .\(entry.site.rawValue): return \(String(format: "%.2f", entry.hazard))")
        }
        print("        }")
        print("    }")
        print("")
        print("    // END MEASURED")
    }

    // MARK: - Checking

    /// The table against the engine, on colonies the table was not taken
    /// from.
    static func check(trials: Int, config: SimulationConfig, start: Date) {
        let reference = WildColonyFates.referenceSite
        print("FATES CHECK  table: \(WildColonyFates.measuredOn)")
        print("\(trials) fresh colonies a ground, engine against table, share alive after 1, 2, 3 years")
        print(String(repeating: "=", count: 78))
        print(pad("", 11) + pad("engine", 20) + pad("table", 20) + "furthest apart")

        var worst = 0.0
        for biome in Biome.allCases {
            // Seeds past any the table could have been measured on.
            let runs = histories(
                trials: trials, offset: 100_000, site: reference, biome: biome,
                config: config, start: start
            )
            let engine = survival(runs)
            let table = chainSurvival(on: biome, in: reference)
            let gap = zip(engine, table).map { abs($0 - $1) }.max() ?? 0
            worst = max(worst, gap)
            print(pad(biome.rawValue, 11)
                  + pad(engine.map(percent).joined(), 20)
                  + pad(table.map(percent).joined(), 20)
                  + percent(gap))
        }
        print("")
        print("furthest apart anywhere:" + percent(worst))
    }
}
