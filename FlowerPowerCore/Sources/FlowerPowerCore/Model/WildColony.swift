//
//  WildColony.swift
//  FlowerPowerCore
//
//  A colony the player is not living in.
//
//  Following a swarm used to end the colony that was left: the simulation was
//  replaced and the old nest was never heard of again. But a colony that casts
//  a swarm has not died. It has a queen cell, most of its comb and all of its
//  stores, and in the country it is still there in the oak the next year, or
//  it is not. `docs/WORLD.md` section 8 asks for exactly that: the colony that
//  stayed becomes a colony on the map.
//
//  **It is not simulated.** A colony-year is a tenth of a second on a desktop
//  and the whole engine is built so that one of them catches up over months in
//  the time a screen takes to appear. Half a dozen would not. So a wild colony
//  is a record with three states, and once a season it is given a fate from a
//  table — and the table is not invented: `beesim --fates` runs the real
//  engine, hour by hour, over hundreds of colonies on each kind of ground, and
//  counts how often a thriving colony in a wood in autumn is thriving, quiet
//  or gone by the end of it. The coarse model is the fine one, counted. See
//  `WildColonyFates`.
//

import Foundation

/// How a colony the player is not living in is doing, as far as anybody can
/// tell from outside.
///
/// Three states because that is what can be seen at the entrance of a nest
/// nobody opens: bees pouring in and out, a few bees, none.
public enum WildColonyState: String, Codable, CaseIterable, Sendable {

    /// Flying hard. `ColonyStatus.steady` or better in the engine's terms.
    case thriving
    /// Alive and not doing well: `struggling` or `critical`.
    case quiet
    /// Dead, or absconded. The cavity is empty and may have comb in it.
    case gone

    public var isAlive: Bool { self != .gone }

    public var displayName: String {
        switch self {
        case .thriving: return "Thriving"
        case .quiet: return "Quiet"
        case .gone: return "Gone"
        }
    }

    /// What the engine's own judgement of a simulated colony comes to when
    /// the colony is seen from outside. One mapping, used both when a colony
    /// is handed over to the map and when `beesim` counts the fates — which
    /// is what makes the table a measurement of the same thing.
    public init(_ status: ColonyStatus) {
        switch status {
        case .thriving, .steady: self = .thriving
        case .struggling, .critical: self = .quiet
        case .collapsed: self = .gone
        }
    }
}

/// A colony on the map, or the cavity one left.
public struct WildColony: Codable, Equatable, Sendable, Identifiable {

    /// How it came to be there.
    public enum Origin: String, Codable, Sendable {
        /// The colony the player left when they went with a swarm.
        case stayedBehind
        /// A swarm the player let go, which found a cavity of its own.
        case swarm
        /// The player's colony, which died here.
        case died
        /// A nest the player's colony walked out of.
        case abandoned
    }

    /// Its number among every colony this map has ever recorded. Never
    /// reused, so it can key a fate draw and a row in a list.
    public let id: Int

    /// The parish it is in, measured from the nest — so it changes when the
    /// nest does. The colony itself is at the parish's centre, where every
    /// site is.
    public var chunk: ChunkCoordinate

    /// The kind of nest. Stored rather than regenerated: the first nest a
    /// player ever chose was picked from a list, before there was any ground
    /// to say what was there, and it has to go on being what they chose.
    public var siteType: HiveLocationType

    /// What the cavity is in, when the ground decided it.
    public var feature: SiteFeature?

    public var state: WildColonyState
    public var origin: Origin

    /// Who heads it, as far as the player knows: the name or number of the
    /// last queen they knew there. A colony that stayed behind was left to a
    /// virgin, so this is its history rather than its present.
    public var queenTitle: String?

    /// Which generation of the player's line it belongs to.
    public var generation: Int

    /// Seasons it has lived through on the map, or — once it is gone —
    /// seasons since it went.
    public var seasons: Int

    /// Drawn comb left in the cavity of a colony that is gone. A swarm that
    /// settles there starts with it; wax moth takes half of it a season.
    public var combLeft: Int

    public init(
        id: Int,
        chunk: ChunkCoordinate,
        siteType: HiveLocationType,
        feature: SiteFeature? = nil,
        state: WildColonyState,
        origin: Origin,
        queenTitle: String? = nil,
        generation: Int = 1,
        seasons: Int = 0,
        combLeft: Int = 0
    ) {
        self.id = id
        self.chunk = chunk
        self.siteType = siteType
        self.feature = feature
        self.state = state
        self.origin = origin
        self.queenTitle = queenTitle
        self.generation = generation
        self.seasons = seasons
        self.combLeft = max(0, combLeft)
    }

    public var isAlive: Bool { state.isAlive }

    /// How much of the comb a dead colony left is still worth having after a
    /// season of wax moth and mice.
    public static let combKeptPerSeason = 0.5

    /// How much of a living colony's comb is left when it dies unobserved.
    /// A wild colony's comb is never counted, so this is a share of what the
    /// cavity holds.
    public static let combLeftShare = 0.4
}

// MARK: - Fates

/// The odds of what becomes of a wild colony over one season.
///
/// Two numbers and a remainder: thriving, quiet, and whatever is left is gone.
public struct WildColonyOdds: Equatable, Sendable {

    public let thriving: Double
    public let quiet: Double

    public init(thriving: Double, quiet: Double) {
        self.thriving = min(1, max(0, thriving))
        self.quiet = min(1 - self.thriving, max(0, quiet))
    }

    public var gone: Double { max(0, 1 - thriving - quiet) }

    /// The same odds in a cavity that is harder or easier to live in.
    ///
    /// `hazard` is a ratio of log-survival against the reference site, which
    /// is how `beesim --fates` reports it: two means a colony there is as
    /// likely to last one season as a colony in a hollow tree is to last two.
    /// What is left after dying is shared out as it was before.
    public func adjusted(byHazard hazard: Double) -> WildColonyOdds {
        let survival = 1 - gone
        guard survival > 0, hazard >= 0 else { return self }

        let adjustedSurvival = pow(survival, hazard)
        let scale = adjustedSurvival / survival
        return WildColonyOdds(thriving: thriving * scale, quiet: quiet * scale)
    }

    /// Where a draw in 0..<1 lands.
    public func state(for roll: Double) -> WildColonyState {
        if roll < thriving { return .thriving }
        if roll < thriving + quiet { return .quiet }
        return .gone
    }
}
