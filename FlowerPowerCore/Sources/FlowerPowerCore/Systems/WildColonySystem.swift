//
//  WildColonySystem.swift
//  FlowerPowerCore
//
//  What becomes of the colonies the player is not living in.
//
//  Once a season, at the turn of it, every living colony on the map is given a
//  fate for the season just ended: thriving, quiet or gone, at the odds
//  `WildColonyFates` measured for a colony in that state on that ground at
//  that time of year. A colony that goes leaves its cavity, and some comb in
//  it; the comb goes too, half a season at a time.
//
//  **Nothing here touches the colony's random stream.** A fate is drawn from
//  the world's seed, the colony's number and how many seasons the map has
//  seen — the same stateless hash the generator draws a hedge from. That is
//  deliberate and it is the difference between a feature and a re-measurement
//  of the game: a colony whose map has six wild colonies on it lives exactly
//  the life it would have lived with none, tick for tick, so every balance
//  number recorded before this system existed still reproduces. It also means
//  a wild colony's fate does not depend on how often the player opens the app.
//
//  Runs at the day boundary and does nothing at all except on the first day of
//  a season, and nothing then on a map with no colonies on it.
//

import Foundation

public struct WildColonySystem: DailySystem {

    public init() {}

    /// The salt for a fate draw, apart from every salt the generator uses.
    static let fateSalt: UInt64 = 41

    public func updateDaily(_ world: inout World, _ context: inout TickContext) {
        guard world.terrain != nil else { return }

        settleLingeringSwarm(&world, &context)

        guard var terrain = world.terrain else { return }
        let season = context.day / Season.daysPerSeason
        guard let settled = terrain.fatesSettledThrough else {
            // The first time this map is seen: count from now. A save from
            // before colonising has no colonies to have missed anything.
            terrain.fatesSettledThrough = season
            world.terrain = terrain
            return
        }
        guard season > settled else { return }

        // Usually one season. More after a jump in the clock, and each is
        // drawn in turn so a colony cannot skip a winter by not being watched.
        for ended in settled..<season {
            let fates = Self.settle(
                &terrain, through: Season(day: ended * Season.daysPerSeason)
            )
            for fate in fates {
                context.emit(fate)
            }
        }

        terrain.fatesSettledThrough = season
        world.terrain = terrain
    }

    /// A swarm nobody followed does not hang in a tree for ever.
    ///
    /// It stays on offer for `swarmLingerDays` — long enough that a player
    /// who looks in every few days still gets to choose — and then it has
    /// found itself a cavity, and it is a colony on the map instead of a
    /// question on the dashboard.
    private func settleLingeringSwarm(_ world: inout World, _ context: inout TickContext) {
        guard let swarm = world.lastSwarm else { return }
        guard context.day - swarm.day >= context.config.swarmLingerDays else { return }

        if let event = world.settleSwarmInTheWild(
            swarm, ids: &context.ids, config: context.config,
            on: context.day, at: context.clock.date(atTick: context.clock.tick)
        ) {
            context.emit(event)
        }
        world.lastSwarm = nil
    }

    /// Draws one season's fates for every living colony on a map.
    ///
    /// Static and free of the tick so that the two other places a season can
    /// pass — a new colony begun after the old one died, which skips to the
    /// next spring, and a test — draw exactly what the system would have.
    ///
    /// - Returns: what happened that a player would want to be told.
    @discardableResult
    static func settle(_ terrain: inout Terrain, through season: Season) -> [SimEvent] {
        var events: [SimEvent] = []
        let generator = terrain.generator
        let round = terrain.fateSeasons

        for index in terrain.wildColonies.indices {
            var colony = terrain.wildColonies[index]
            defer { terrain.wildColonies[index] = colony }

            guard colony.isAlive else {
                // Wax moth and mice. An empty cavity loses half its comb a
                // season, and a few cells are no comb at all.
                colony.seasons += 1
                let kept = Int(Double(colony.combLeft) * WildColony.combKeptPerSeason)
                colony.combLeft = kept < 20 ? 0 : kept
                continue
            }

            let biome = generator.biome(at: colony.chunk)
            let odds = WildColonyFates.odds(
                from: colony.state, through: season, on: biome, in: colony.siteType,
                established: colony.seasons >= WildColonyFates.firstYearSeasons
            )
            let roll = WorldGenerator.unit(
                seed: terrain.seed, salt: Self.fateSalt, q: colony.id, r: round
            )
            let before = colony.state
            colony.state = odds.state(for: roll)
            colony.seasons += 1

            guard colony.state != before else { continue }
            let place = generator.chunk(at: colony.chunk).name
            switch colony.state {
            case .gone:
                colony.seasons = 0
                colony.combLeft = Int(
                    Double(colony.siteType.maximumCells) * WildColony.combLeftShare
                )
                events.append(.wildColonyLost(place: place, during: season))
            case .thriving:
                events.append(.wildColonyRecovered(place: place))
            case .quiet:
                events.append(.wildColonyFaltered(place: place))
            }
        }

        terrain.fateSeasons += 1
        terrain.pruneGoneColonies()
        return events
    }
}

// MARK: - A swarm nobody followed

extension World {

    /// How far a swarm will fly to a cavity. The edge of the map: a swarm's
    /// scouts range as far as its foragers ever did.
    public static var swarmRange: Double { FlowerPatch.maximumForagingRange }

    /// The salt for where an unfollowed swarm settles.
    static let settlingSalt: UInt64 = 42

    /// Free cavities a swarm from this nest could reach, nearest first.
    ///
    /// - Parameter known: whether to look only at ground the colony has
    ///   discovered, or only at ground it has not. Nil for both.
    func freeCavities(known: Bool?, within rings: Int) -> [Terrain.Cavity] {
        guard let terrain, rings > 0 else { return [] }

        var found: [Terrain.Cavity] = []
        let centre = HexCoordinate(q: 0, r: 0)
        // Ring by ring outward in the fixed clockwise walk, so "nearest
        // first" has one answer on every device.
        for radius in 1...rings {
            for step in centre.ring(radius: radius) {
                let chunk = ChunkCoordinate(q: step.q, r: step.r)
                guard chunk.centre.metresFromOrigin <= Self.swarmRange else { continue }
                if let known, terrain.hasDiscovered(chunk) != known { continue }
                guard let cavity = terrain.cavity(at: chunk), cavity.isFree else { continue }
                found.append(cavity)
            }
        }
        return found
    }

    /// How many rings of parishes fit inside a swarm's range.
    static var swarmRings: Int {
        // Parish centres are seven cells apart.
        let spacing = Double(2 * ChunkCoordinate.radius + 1) * HexCoordinate.cellMetres
        return max(1, Int(swarmRange / spacing))
    }

    /// Gives a swarm nobody followed a cavity of its own, and a place on the
    /// map.
    ///
    /// `WORLD.md` section 7: a swarm the player does not follow settles
    /// somewhere rumoured and the ground is known by that. So ground nobody
    /// has been to is tried first — the nearest few cavities, one of them
    /// chosen by the world's seed — and only if there is none does the swarm
    /// take a cavity on ground already known. A swarm with nowhere to go
    /// within range leaves the map, which is what most swarms do.
    ///
    /// The parish it settles in is discovered, hedges and all, exactly as if
    /// a forager had found it.
    ///
    /// - Returns: the event to tell the player with, or nil if the swarm left
    ///   the map.
    @discardableResult
    mutating func settleSwarmInTheWild(
        _ swarm: DepartedSwarm,
        ids: inout IDGenerator,
        config: SimulationConfig,
        on day: Int,
        at date: Date
    ) -> SimEvent? {
        guard let terrain else { return nil }

        var candidates = Array(freeCavities(known: false, within: Self.swarmRings).prefix(4))
        if candidates.isEmpty {
            candidates = Array(freeCavities(known: true, within: Self.swarmRings).prefix(4))
        }
        guard !candidates.isEmpty else { return nil }

        // Drawn from the swarm itself — the day it left and whose it was —
        // rather than from anything the map is keeping count of, so that
        // where a swarm goes does not depend on what else has been recorded.
        let draw = WorldGenerator.hash(
            seed: terrain.seed, salt: Self.settlingSalt,
            q: swarm.day, r: swarm.queenNumber ?? 0
        )
        let chosen = candidates[Int(draw % UInt64(candidates.count))]

        discover(chosen.chunk, ids: &ids, config: config, on: day, at: date)

        let title = swarm.queenNumber.flatMap { number in
            lineage.queens.first { $0.number == number }?.title
        }
        self.terrain?.record(
            at: chosen.chunk,
            siteType: chosen.type,
            feature: chosen.feature,
            // A swarm in a bare cavity is a small colony with everything
            // still to do, whatever it was when it left.
            state: .quiet,
            origin: .swarm,
            queenTitle: title,
            generation: lineage.generation + 1
        )

        let place = self.terrain?.generator.chunk(at: chosen.chunk).name ?? ""
        return .swarmSettled(place: place)
    }
}
