//
//  FoundingSwarm.swift
//  FlowerPowerCore
//
//  How big the swarm is that a colony is founded from.
//
//  Swarms are not one size. Fell and others weighed them in central New York
//  in 1977 and found 0.3 to 5.3 kilograms, 1.5 on average: at nearly eight
//  thousand bees to the kilogram (they leave with their crops full) that is
//  some 2,300 to 41,000 bees, and 11,000 to 12,000 in the middle. Winston's
//  unmanaged colonies in Kansas (1980) sent out prime swarms of about 16,000
//  and late afterswarms of about 4,000; those two figures are taken from
//  accounts of the paper and not from the paper. The three sizes offered
//  here are a late afterswarm's, a round ten thousand, and a strong prime
//  swarm's, to the nearest the engine's sixty bees to a bee allows.
//
//  **Where it is compressed.** In nature the small ones are afterswarms and
//  leave with a virgin queen who has still to mate. Every founding swarm here
//  arrives with a laying queen, as the founding colony always has: the size
//  varies and the queen does not. Mating flights are a real risk and a real
//  delay, and they belong to the colony that is left behind, where the game
//  already has them.
//

import Foundation

public enum FoundingSwarm: String, CaseIterable, Codable, Sendable, Identifiable {

    /// About 4,000 bees: the size of a late afterswarm.
    case small
    /// About 10,000 bees: what most swarms are.
    case ordinary
    /// About 16,000 bees: the first swarm out of a strong colony.
    case large

    /// What a new colony is founded from unless the player says otherwise.
    public static let standard: FoundingSwarm = .ordinary

    public var id: String { rawValue }

    /// Workers in the engine's own count, sixty bees to each (`ColonyScale`).
    ///
    /// Three short of the round figure each time, because the queen and the
    /// two drones come too and the Colony screen counts them: 64, 164 and 264
    /// workers are 67, 167 and 267 bees, which it says as 4,000, 10,000 and
    /// 16,000. With 66 workers the chooser said "4,000" and the screen after
    /// it "4,100".
    public var workers: Int {
        switch self {
        case .small: return 64
        case .ordinary: return 164
        case .large: return 264
        }
    }

    /// Every bee that arrives: the workers, the queen and the drones.
    public var bees: Int { workers + 1 + Hive.foundingDroneCount }

    /// The size whose worker count this is, for a save or a setting that
    /// holds only the number.
    public init?(workers: Int) {
        guard let match = Self.allCases.first(where: { $0.workers == workers }) else { return nil }
        self = match
    }

    public var displayName: String {
        switch self {
        case .small: return "A Small Swarm"
        case .ordinary: return "An Ordinary Swarm"
        case .large: return "A Big Swarm"
        }
    }

    /// "10,000 bees", as the Colony screen will count them on the first day.
    public var size: String { bees.scaled("bees") }

    /// What choosing it means, in a sentence or two.
    ///
    /// Nothing here says one is safer, because measured none is: 78%, 77%
    /// and 75% of 400 colonies each alive at two years, left to instinct
    /// (PLAN.md, 2026-12-25).
    public var summary: String {
        switch self {
        case .small:
            return "The size of a late swarm. Less honey in their crops and fewer bees to draw comb, so a slower first summer."
        case .ordinary:
            return "What most swarms are. Enough bees to fill a cavity in a season, and to throw a swarm of their own in the first year."
        case .large:
            return "The first swarm out of a strong colony. It arrives with the most honey, and a small cavity is crowded from the start."
        }
    }
}
