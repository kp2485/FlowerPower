//
//  WildColonyFates.swift
//  FlowerPowerCore
//
//  What a season does to a colony nobody is watching, as measured.
//
//  Every number in this file was counted, not chosen. `beesim --fates` founds
//  colonies in the real engine on each of the seven kinds of ground, with the
//  wild forage that ground has and no photographs at all, runs them hour by
//  hour for three years, and at the turn of every season writes down what each
//  one was — thriving, quiet or gone, by `WildColonyState.init(_:)` — and what
//  it had been a season before. The table below is those counts as
//  proportions. `beesim --fates-check` then runs this table against the
//  engine and prints the two survival curves side by side; `docs/WORLD.md`
//  section 11 has the comparison as it stood when the table was taken.
//
//  So the coarse model is not a second opinion about how colonies live. It is
//  the fine one with the hours taken out.
//
//  **What it cannot know.** The colonies it was counted from had no garden,
//  and a colony the player leaves behind has the player's flowers at its door
//  until they fade. It does a little better than this says for a season or
//  two. That is left as it is: the flowers do fade, and nobody is
//  photographing more for a nest they have left.
//

/// The measured odds of a wild colony's season.
public enum WildColonyFates {

    /// The cavity every row of the table was measured in.
    public static let referenceSite: HiveLocationType = .livingTreeCavity

    /// How many seasons a colony is in its first year on the map for.
    public static let firstYearSeasons = 4

    /// What a season does to a colony in this state, on this ground, in this
    /// kind of nest.
    ///
    /// - Parameter established: whether the colony has been on the map a year.
    ///   The first year and the years after are counted apart, because they
    ///   are different lives: a colony's first winter is the one it is most
    ///   likely to see the far side of, with a young queen and few mites, and
    ///   one table for both got the first year wrong by twenty points in
    ///   `beesim --fates-check`.
    public static func odds(
        from state: WildColonyState,
        through season: Season,
        on biome: Biome,
        in site: HiveLocationType,
        established: Bool
    ) -> WildColonyOdds {
        guard state.isAlive else { return WildColonyOdds(thriving: 0, quiet: 0) }

        let row = table(for: biome, established: established)
        let seasonIndex = Season.allCases.firstIndex(of: season) ?? 0
        // Four numbers a season: thriving→thriving, thriving→quiet,
        // quiet→thriving, quiet→quiet.
        let base = seasonIndex * 4 + (state == .thriving ? 0 : 2)
        guard row.count >= base + 2 else { return WildColonyOdds(thriving: 0, quiet: 1) }

        return WildColonyOdds(thriving: row[base], quiet: row[base + 1])
            .adjusted(byHazard: hazard(in: site))
    }

    /// The chance that a colony in this state at the start of a season throws
    /// a swarm before the end of it.
    ///
    /// Counted beside the fates, from the same colonies: the share of those
    /// that began a season thriving, or quiet, in which the engine's own
    /// swarm left at least once. It is not adjusted for the nest. A colony in
    /// a poor cavity is lost sooner, which the fates already say; nothing
    /// measured says it swarms less while it lasts.
    public static func swarmChance(
        from state: WildColonyState,
        through season: Season,
        on biome: Biome,
        established: Bool
    ) -> Double {
        // A season with no days measured to swarm on has no chance either,
        // whatever two colonies in two thousand once did in it.
        guard state.isAlive, swarmWindow(in: season) != nil else { return 0 }
        let row = swarmTable(for: biome, established: established)
        let seasonIndex = Season.allCases.firstIndex(of: season) ?? 0
        let index = seasonIndex * 2 + (state == .thriving ? 0 : 1)
        guard row.indices.contains(index) else { return 0 }
        return min(1, max(0, row[index]))
    }

    /// How long the bee at one place in a swarm has been an adult, when the
    /// swarm is made rather than counted out of a colony.
    ///
    /// The engine's own swarms are its oldest bees, and how long they have
    /// left decides whether a swarm lives: brood takes three weeks, and the
    /// bees who settle have to last until it emerges. A swarm made of bees
    /// all a month old — which is what a swarm somebody sent used to be —
    /// dies in the gap, every one of them of old age in the same week. So
    /// the days they have left are the measured ones, spread the way they
    /// were counted, and each bee is made a summer bee of the age that
    /// leaves her that many.
    ///
    /// - Parameters:
    ///   - index: which bee, from nought.
    ///   - count: how many there are.
    public static func swarmAge(ofBee index: Int, of count: Int) -> Int {
        let span = WorkerPhysiology.summer.lifespanDays
        let steps = swarmDaysLeft
        guard let least = steps.first, count > 0 else { return span / 2 }

        // Each number is the middle of a twentieth of the swarm, so a bee is
        // placed among them by the middle of her own share of it.
        let place = (Double(min(max(index, 0), count - 1)) + 0.5) / Double(count)
            * Double(steps.count) - 0.5
        let below = min(max(Int(place.rounded(.down)), 0), steps.count - 1)
        let above = min(below + 1, steps.count - 1)
        let share = min(1, max(0, place - Double(below)))
        let left = place <= 0
            ? Double(least)
            : Double(steps[below]) + Double(steps[above] - steps[below]) * share
        // One day at least: a bee with none is not in the swarm. And a
        // summer bee's span at most, which is what she is made as.
        return min(span - 1, max(0, span - Int(left.rounded())))
    }

    // BEGIN MEASURED — written by `beesim --fates`; do not edit by hand.

    /// When the table below was taken, and how.
    public static let measuredOn = "2026-12-24, 400 colonies a ground over 3 years, 300 a site over 2"

    /// Sixteen numbers a biome and an age: for spring, summer, autumn and
    /// winter in turn, the share of thriving colonies that ended the season
    /// thriving and quiet, then the share of quiet ones that did.
    public static func table(for biome: Biome, established: Bool) -> [Double] {
        switch (biome, established) {
        case (.meadow, false):  // 4 of 8 rows too thin, taken from elsewhere in the table
            return [
                0.487, 0.462, 0.968, 0.025,
                0.972, 0.005, 0.161, 0.007,
                0.037, 0.913, 0.000, 0.977,
                0.227, 0.773, 0.000, 0.711
            ]
        case (.meadow, true):  // 2 of 8 rows too thin, taken from elsewhere in the table
            return [
                0.487, 0.462, 0.521, 0.180,
                0.797, 0.132, 0.274, 0.233,
                0.011, 0.949, 0.000, 0.977,
                0.227, 0.773, 0.024, 0.738
            ]
        case (.hedgerow, false):  // 3 of 8 rows too thin, taken from elsewhere in the table
            return [
                0.487, 0.462, 0.818, 0.178,
                0.936, 0.006, 0.254, 0.000,
                0.022, 0.957, 0.000, 0.957,
                0.227, 0.773, 0.000, 0.723
            ]
        case (.hedgerow, true):  // 3 of 8 rows too thin, taken from elsewhere in the table
            return [
                0.487, 0.462, 0.428, 0.158,
                0.811, 0.114, 0.188, 0.229,
                0.052, 0.905, 0.000, 0.957,
                0.227, 0.773, 0.008, 0.685
            ]
        case (.woodland, false):  // 4 of 8 rows too thin, taken from elsewhere in the table
            return [
                0.487, 0.462, 0.938, 0.050,
                0.280, 0.024, 0.161, 0.007,
                0.000, 0.962, 0.000, 0.957,
                0.227, 0.773, 0.000, 0.417
            ]
        case (.woodland, true):  // 7 of 8 rows too thin, taken from elsewhere in the table
            return [
                0.487, 0.462, 0.393, 0.143,
                0.791, 0.136, 0.210, 0.203,
                0.047, 0.923, 0.000, 0.957,
                0.227, 0.773, 0.020, 0.688
            ]
        case (.riverbank, false):  // 3 of 8 rows too thin, taken from elsewhere in the table
            return [
                0.487, 0.462, 0.885, 0.115,
                0.966, 0.003, 0.370, 0.000,
                0.045, 0.928, 0.000, 0.976,
                0.227, 0.773, 0.000, 0.826
            ]
        case (.riverbank, true):  // 2 of 8 rows too thin, taken from elsewhere in the table
            return [
                0.487, 0.462, 0.528, 0.148,
                0.806, 0.148, 0.209, 0.134,
                0.059, 0.931, 0.000, 0.976,
                0.227, 0.773, 0.042, 0.726
            ]
        case (.farmland, false):  // 3 of 8 rows too thin, taken from elsewhere in the table
            return [
                0.487, 0.462, 0.828, 0.163,
                0.931, 0.012, 0.138, 0.015,
                0.047, 0.924, 0.000, 0.957,
                0.227, 0.773, 0.003, 0.662
            ]
        case (.farmland, true):  // 4 of 8 rows too thin, taken from elsewhere in the table
            return [
                0.487, 0.462, 0.442, 0.140,
                0.785, 0.140, 0.210, 0.203,
                0.061, 0.899, 0.000, 0.957,
                0.227, 0.773, 0.000, 0.646
            ]
        case (.village, false):  // 4 of 8 rows too thin, taken from elsewhere in the table
            return [
                0.487, 0.462, 0.930, 0.065,
                0.839, 0.019, 0.161, 0.007,
                0.012, 0.942, 0.000, 0.957,
                0.227, 0.773, 0.000, 0.595
            ]
        case (.village, true):  // 3 of 8 rows too thin, taken from elsewhere in the table
            return [
                0.487, 0.462, 0.451, 0.175,
                0.757, 0.153, 0.302, 0.209,
                0.031, 0.948, 0.000, 0.957,
                0.227, 0.773, 0.000, 0.602
            ]
        case (.heath, false):  // 3 of 8 rows too thin, taken from elsewhere in the table
            return [
                0.487, 0.462, 0.418, 0.553,
                0.934, 0.012, 0.050, 0.005,
                0.060, 0.898, 0.000, 0.957,
                0.227, 0.773, 0.000, 0.803
            ]
        case (.heath, true):  // 4 of 8 rows too thin, taken from elsewhere in the table
            return [
                0.487, 0.462, 0.459, 0.203,
                0.747, 0.145, 0.210, 0.203,
                0.118, 0.838, 0.000, 0.957,
                0.227, 0.773, 0.027, 0.685
            ]
        // Far country is not measured: it borrows the ground most like it.
        default:
            return table(for: biome.fateAnalogue, established: established)
        }
    }

    /// How much harder each kind of nest is to live in than the reference
    /// one: the ratio of the log of the share kept each season.
    public static func hazard(in site: HiveLocationType) -> Double {
        switch site {
        case .livingTreeCavity: return 1.00
        case .fallenTree: return 2.15
        case .underTreeBranch: return 7.89
        case .cliff: return 3.30
        case .cave: return 0.71
        case .insideWalls: return 0.70
        case .humanStructure: return 1.53
        case .termiteMound: return 1.84
        case .animalBurrow: return 1.47
        case .nestbox: return 2.13
        }
    }

    /// Eight chances a biome and an age: for spring, summer, autumn and
    /// winter in turn, the chance that a colony thriving at the start of the
    /// season throws a swarm in it, then that a quiet one does.
    public static func swarmTable(for biome: Biome, established: Bool) -> [Double] {
        switch (biome, established) {
        case (.meadow, false):
            return [0.692, 0.000, 0.450, 0.002, 0.000, 0.000, 0.000, 0.000]
        case (.meadow, true):
            return [0.692, 0.397, 0.812, 0.356, 0.000, 0.000, 0.000, 0.000]
        case (.hedgerow, false):
            return [0.692, 0.000, 0.306, 0.000, 0.000, 0.005, 0.000, 0.000]
        case (.hedgerow, true):
            return [0.692, 0.172, 0.644, 0.104, 0.000, 0.005, 0.000, 0.000]
        case (.woodland, false):
            return [0.692, 0.000, 0.099, 0.002, 0.000, 0.005, 0.000, 0.000]
        case (.woodland, true):
            return [0.692, 0.143, 0.726, 0.184, 0.000, 0.005, 0.000, 0.000]
        case (.riverbank, false):
            return [0.692, 0.000, 0.297, 0.000, 0.003, 0.000, 0.000, 0.000]
        case (.riverbank, true):
            return [0.692, 0.249, 0.769, 0.164, 0.000, 0.000, 0.000, 0.000]
        case (.farmland, false):
            return [0.692, 0.000, 0.287, 0.000, 0.000, 0.005, 0.000, 0.000]
        case (.farmland, true):
            return [0.692, 0.208, 0.769, 0.184, 0.000, 0.005, 0.000, 0.000]
        case (.village, false):
            return [0.692, 0.000, 0.282, 0.002, 0.000, 0.005, 0.000, 0.000]
        case (.village, true):
            return [0.692, 0.244, 0.676, 0.140, 0.000, 0.005, 0.000, 0.000]
        case (.heath, false):
            return [0.692, 0.000, 0.186, 0.000, 0.000, 0.005, 0.000, 0.000]
        case (.heath, true):
            return [0.692, 0.186, 0.639, 0.184, 0.000, 0.005, 0.000, 0.000]
        default:
            return swarmTable(for: biome.fateAnalogue, established: established)
        }
    }

    /// The days of a season wild colonies swarm on, from nought, or nil for
    /// a season they do not swarm in.
    public static func swarmWindow(in season: Season) -> ClosedRange<Int>? {
        switch season {
        case .spring: return 49...84
        case .summer: return 8...37
        case .autumn: return nil
        case .winter: return nil
        }
    }

    /// How many workers leave in a swarm, at the median.
    public static let swarmWorkers = 84

    /// How many days the workers in a swarm have left to live: the bee in
    /// the middle of each twentieth, from those with least to those with most.
    public static let swarmDaysLeft = [1, 2, 3, 5, 6, 8, 9, 11, 12, 14, 15, 17, 18, 20, 21, 23, 24, 26, 28, 31]

    // END MEASURED
}
