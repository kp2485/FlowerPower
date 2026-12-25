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
//  **And they swarm.** A colony that began the season in a state to swarm has
//  one day in it, drawn the same way, on which it may: `WildColonyFates` has
//  the chance, counted from the same colonies as the fates. The swarm hangs
//  where it left for `swarmLingerDays`, on offer, and that is how a player
//  goes back to a colony they left — not into it, but with what comes out of
//  it. A swarm nobody goes with takes a free cavity near the colony it came
//  from, on ground already known: it reveals nothing and changes nothing
//  about the colony being played, for the reason above.
//
//  Runs at the day boundary. On a map with no colonies on it, it does nothing.
//

import Foundation

public struct WildColonySystem: DailySystem {

    public init() {}

    /// The salt for a fate draw, apart from every salt the generator uses.
    static let fateSalt: UInt64 = 41

    /// The salts for which day of a season a colony might swarm on, and
    /// whether it does.
    static let swarmDaySalt: UInt64 = 43
    static let swarmSalt: UInt64 = 44

    public func updateDaily(_ world: inout World, _ context: inout TickContext) {
        guard world.terrain != nil else { return }

        settleLingeringSwarm(&world, &context)

        settleLingeringWildSwarm(&world, &context)

        guard var terrain = world.terrain else { return }
        let season = context.day / Season.daysPerSeason
        guard let settled = terrain.fatesSettledThrough else {
            // The first time this map is seen: count from now. A save from
            // before colonising has no colonies to have missed anything.
            terrain.fatesSettledThrough = season
            world.terrain = terrain
            return
        }

        if season > settled {
            // Usually one season. More after a jump in the clock, and each
            // is drawn in turn so a colony cannot skip a winter by not being
            // watched.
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

        // After the turn of the season, so that a colony is judged on what
        // it is at the start of the one it might swarm in.
        throwSwarms(&world, &context)
    }

    // MARK: - Swarms

    /// Whether a colony on the map throws a swarm today.
    ///
    /// Static and a pure function of the map, so that a test can ask it
    /// without a clock. Each colony has one day a season on which it might,
    /// inside the days of that season wild colonies were measured swarming
    /// on, and a chance that depends on what it was when the season began.
    /// Never in the season it went on the map: the colony a player has just
    /// left has only just swarmed.
    static func swarms(_ colony: WildColony, on day: Int, of terrain: Terrain) -> Bool {
        guard colony.isAlive, colony.seasons >= 1 else { return false }
        let season = Season(day: day)
        guard let window = WildColonyFates.swarmWindow(in: season) else { return false }

        let daysIn = ((day % Season.daysPerSeason) + Season.daysPerSeason) % Season.daysPerSeason
        let round = terrain.fateSeasons
        let draw = WorldGenerator.hash(
            seed: terrain.seed, salt: swarmDaySalt, q: colony.id, r: round
        )
        let itsDay = window.lowerBound + Int(draw % UInt64(window.count))
        guard daysIn == itsDay else { return false }

        let chance = WildColonyFates.swarmChance(
            from: colony.state, through: season,
            on: terrain.generator.biome(at: colony.chunk),
            established: colony.seasons >= WildColonyFates.firstYearSeasons
        )
        let roll = WorldGenerator.unit(
            seed: terrain.seed, salt: swarmSalt, q: colony.id, r: round
        )
        return roll < chance
    }

    /// Lets every colony whose day it is swarm.
    private func throwSwarms(_ world: inout World, _ context: inout TickContext) {
        guard let terrain = world.terrain, !terrain.wildColonies.isEmpty else { return }

        // Oldest first, which is the order they are kept in.
        for colony in terrain.wildColonies
        where Self.swarms(colony, on: context.day, of: terrain) {
            if let event = world.offerSwarm(from: colony, on: context.day) {
                context.emit(event)
            }
        }
    }

    /// A swarm from a colony on the map does not hang for ever either.
    private func settleLingeringWildSwarm(_ world: inout World, _ context: inout TickContext) {
        guard let swarm = world.terrain?.swarmOnOffer else { return }
        guard context.day - swarm.day >= context.config.swarmLingerDays else { return }

        if let event = world.settleWildSwarm() {
            context.emit(event)
        }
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

    /// Free cavities a swarm could reach, nearest first.
    ///
    /// - Parameters:
    ///   - known: whether to look only at ground the colony has discovered,
    ///     or only at ground it has not. Nil for both.
    ///   - centre: the parish the swarm is leaving. The nest's own, unless it
    ///     is a swarm from a colony somewhere else on the map. The nest's
    ///     cavity is never one of them: there is a colony in it, or the
    ///     player is being asked about that separately.
    func freeCavities(
        known: Bool?, within rings: Int, around centre: ChunkCoordinate = .origin
    ) -> [Terrain.Cavity] {
        guard let terrain, rings > 0 else { return [] }

        var found: [Terrain.Cavity] = []
        // Parish coordinates walk in rings exactly as cells do.
        let middle = HexCoordinate(q: centre.q, r: centre.r)
        // Ring by ring outward in the fixed clockwise walk, so "nearest
        // first" has one answer on every device.
        for radius in 1...rings {
            for step in middle.ring(radius: radius) {
                let chunk = ChunkCoordinate(q: step.q, r: step.r)
                guard chunk != .origin else { continue }
                guard (chunk.centre - centre.centre).metresFromOrigin <= Self.swarmRange else {
                    continue
                }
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
    /// - Parameter taken: a cavity it may not have, because the player is on
    ///   the way to it. Nil when nobody is going anywhere.
    /// - Returns: the event to tell the player with, or nil if the swarm left
    ///   the map.
    @discardableResult
    mutating func settleSwarmInTheWild(
        _ swarm: DepartedSwarm,
        ids: inout IDGenerator,
        config: SimulationConfig,
        on day: Int,
        at date: Date,
        avoiding taken: ChunkCoordinate? = nil
    ) -> SimEvent? {
        guard let terrain else { return nil }

        var candidates = Array(
            freeCavities(known: false, within: Self.swarmRings)
                .filter { $0.chunk != taken }.prefix(4)
        )
        if candidates.isEmpty {
            candidates = Array(
                freeCavities(known: true, within: Self.swarmRings)
                    .filter { $0.chunk != taken }.prefix(4)
            )
        }
        guard !candidates.isEmpty else { return nil }

        // Where its scouts agreed to go, if they agreed and nothing has
        // moved in since: see `SwarmDebate`. A swarm that could not agree,
        // or whose cavity has been taken, or that left before swarms argued,
        // goes by the draw as it always did.
        let agreed = swarm.debate?.chosen.flatMap { chunk -> Terrain.Cavity? in
            guard chunk != taken else { return nil }
            return freeCavities(known: nil, within: Self.swarmRings).first { $0.chunk == chunk }
        }

        // Drawn from the swarm itself — the day it left and whose it was —
        // rather than from anything the map is keeping count of, so that
        // where a swarm goes does not depend on what else has been recorded.
        let draw = WorldGenerator.hash(
            seed: terrain.seed, salt: Self.settlingSalt,
            q: swarm.day, r: swarm.queenNumber ?? 0
        )
        let chosen = agreed ?? candidates[Int(draw % UInt64(candidates.count))]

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

    // MARK: A swarm from a colony on the map

    /// The salt for where a wild colony's swarm settles.
    static let wildSettlingSalt: UInt64 = 45

    /// Puts a colony's swarm on offer.
    ///
    /// One at a time. A swarm that was still waiting has waited long enough
    /// when another colony swarms, exactly as the player's own does.
    ///
    /// - Returns: the event to tell the player with.
    @discardableResult
    mutating func offerSwarm(from colony: WildColony, on day: Int) -> SimEvent? {
        guard terrain != nil, colony.isAlive else { return nil }
        if terrain?.swarmOnOffer != nil { settleWildSwarm() }

        terrain?.swarmOnOffer = WildSwarm(
            colonyID: colony.id,
            chunk: colony.chunk,
            day: day,
            workers: WildColonyFates.swarmWorkers,
            queenTitle: colony.queenTitle,
            generation: colony.generation + 1
        )
        let place = terrain?.generator.chunk(at: colony.chunk).name ?? ""
        return .wildColonySwarmed(place: place)
    }

    /// Gives the swarm on offer a cavity of its own, and takes it off offer.
    ///
    /// One of the few free cavities nearest the colony it left, on ground
    /// the map already shows — unlike the player's own swarm, which goes
    /// somewhere new and makes it known. That difference is deliberate:
    /// this is the one thing a wild colony does that puts something on the
    /// map, and if it also lifted fog it would be changing the forage of the
    /// colony being played, and with it every number measured on one. A
    /// swarm with nowhere known to go leaves the map.
    ///
    /// - Parameter taken: a cavity it may not have, because the player is on
    ///   the way to it. Nil when nobody is going anywhere.
    /// - Returns: the event to tell the player with, or nil if it left.
    @discardableResult
    mutating func settleWildSwarm(avoiding taken: ChunkCoordinate? = nil) -> SimEvent? {
        guard let terrain, let swarm = terrain.swarmOnOffer else { return nil }
        self.terrain?.swarmOnOffer = nil

        let candidates = Array(
            freeCavities(known: true, within: Self.swarmRings, around: swarm.chunk)
                // And still on the map from where the player is.
                .filter { $0.chunk.centre.metresFromOrigin <= Self.swarmRange }
                .filter { $0.chunk != taken }
                .prefix(4)
        )
        guard !candidates.isEmpty else { return nil }

        let draw = WorldGenerator.hash(
            seed: terrain.seed, salt: Self.wildSettlingSalt,
            q: swarm.colonyID, r: terrain.fateSeasons
        )
        let chosen = candidates[Int(draw % UInt64(candidates.count))]

        self.terrain?.record(
            at: chosen.chunk,
            siteType: chosen.type,
            feature: chosen.feature,
            state: .quiet,
            origin: .wildSwarm,
            queenTitle: swarm.queenTitle,
            generation: swarm.generation
        )
        return .swarmSettled(place: terrain.generator.chunk(at: chosen.chunk).name)
    }
}
