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

    // END MEASURED
}
