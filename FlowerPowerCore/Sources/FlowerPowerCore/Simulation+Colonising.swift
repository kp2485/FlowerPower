//
//  Simulation+Colonising.swift
//  FlowerPowerCore
//
//  Phase 3 of `docs/WORLD.md`: colonies come and go, and the map stays.
//
//  Until now every new colony was a new world. Following a swarm built a
//  simulation from a fresh seed, with a fresh countryside round it, and the
//  garden was lifted up and set down beside the new nest as if it had legs.
//  The colony that was left simply stopped existing.
//
//  Here a new colony settles on the map the last one lived on. The ground is
//  the same ground, re-centred on the new nest (`Terrain.recentre(on:)`), so
//  the flowers stay in the cells they were planted in and are now however far
//  away that is; the nest that was left goes on the map as a colony, or as an
//  empty cavity with comb in it; and the place a swarm goes is a cavity the
//  country actually has, not a row in a list.
//
//  Three ways a nest changes, and they share everything but who arrives:
//
//  - **Settling** (`settling(_:at:…)`) founds a new colony — from the swarm
//    that just left, from a swarm somebody sent, or from one that turns up
//    after the last colony died — and returns it as a new `Simulation`.
//  - **Absconding** (`abscond(to:)`) moves the colony the player has, in
//    place: same queen, same record, a bare cavity somewhere else.
//  - **A swarm nobody followed** settles itself; see `WildColonySystem`.
//

import Foundation

// MARK: - What a new colony is handed

extension Simulation {

    /// The map and the calendar a colony is founded onto, when it is not the
    /// first colony there.
    ///
    /// Public only because `newGame` takes one. It cannot be made outside the
    /// engine: a map has to be re-centred and its old nest recorded before a
    /// colony is put on it, and `settling(_:at:…)` is what does that.
    public struct Ground: Sendable {
        /// Already re-centred on the new nest.
        var terrain: Terrain
        var clock: SimClock
        /// Drawn comb waiting in the cavity.
        var combLeft: Int
    }

    /// The comb a colony starts with in a cavity somebody left comb in.
    ///
    /// Mostly worker comb, as a colony's is. Never less than the colony would
    /// have had anyway, and never more than the cavity holds.
    static func comb(left: Int, atLeast floor: Comb, capacity: Int) -> Comb {
        let usable = min(max(0, left), capacity)
        let workers = max(floor[.worker], Int(Double(usable) * 0.85))
        let drones = max(floor[.drone], usable - Int(Double(usable) * 0.85))
        return Comb(workerCells: workers, droneCells: drones, capacity: capacity)
    }
}

// MARK: - Where a swarm could go

/// A cavity on the map, as a choice put to the player.
///
/// Everything a screen needs to draw the choice, worked out here so that the
/// interface does no hex arithmetic and asks the generator nothing.
public struct SiteOption: Codable, Equatable, Sendable, Identifiable {

    /// The parish it is in, measured from the present nest.
    public let chunk: ChunkCoordinate
    public let siteType: HiveLocationType
    /// What the cavity is in, when the ground decided it.
    public let feature: SiteFeature?

    /// What the ground is called, and what kind of ground it is.
    public let placeName: String
    public let biome: Biome

    public let distanceMetres: Double
    /// Which way it lies, as a word, or nil for the nest the colony is in.
    public let direction: String?

    /// Drawn comb a dead colony left there.
    public let combLeft: Int

    /// Whether the colony had already found this ground, or the swarm's own
    /// scouts did. A swarm looks further than a colony's foragers have had
    /// reason to, so there is always somewhere to go.
    public let isKnownGround: Bool

    /// The cavity the colony is in now. Only offered to a colony that has
    /// died there: a swarm does not move back into a nest that is occupied.
    public let isPresentNest: Bool

    /// Why a cavity that was lived in is empty, when the map knows.
    public let past: WildColony.Origin?

    public var id: ChunkCoordinate { chunk }

    /// What it is called as a heading.
    public var title: String { feature?.title ?? siteType.displayName }

    public init(
        chunk: ChunkCoordinate,
        siteType: HiveLocationType,
        feature: SiteFeature?,
        placeName: String,
        biome: Biome,
        distanceMetres: Double,
        direction: String?,
        combLeft: Int,
        isKnownGround: Bool,
        isPresentNest: Bool,
        past: WildColony.Origin?
    ) {
        self.chunk = chunk
        self.siteType = siteType
        self.feature = feature
        self.placeName = placeName
        self.biome = biome
        self.distanceMetres = distanceMetres
        self.direction = direction
        self.combLeft = combLeft
        self.isKnownGround = isKnownGround
        self.isPresentNest = isPresentNest
        self.past = past
    }
}

extension Simulation {

    /// How few choices a swarm is ever offered, when the country has that
    /// many. Below this the swarm's own scouts go looking.
    public static let fewestSiteOptions = 3

    /// How many of the nearest known cavities are offered before the list is
    /// filled out by kind of ground instead.
    public static let nearestSiteOptions = 6

    /// The most a list of sites runs to.
    public static let mostSiteOptions = 12

    /// Cavities a swarm from this nest could settle in, nearest first.
    ///
    /// The nearest few on ground the colony knows, and then the nearest on
    /// each kind of ground not yet on the list, known or not — the point of
    /// a far site is that it is a different year, and the moor at seven
    /// kilometres should be offered when six bee boxes are nearer. Ground
    /// nobody has been to is marked as found by the swarm's own scouts, who
    /// range further than foragers have reason to.
    ///
    /// - Parameters:
    ///   - includingPresentNest: offers the cavity the colony is in, with its
    ///     comb. For a colony that has died there.
    ///   - centre: the parish the swarm is leaving, when it is not the
    ///     nest's — a swarm from a colony somewhere else on the map. Which
    ///     cavities are in reach is measured from there. How far away each
    ///     is said to be is still measured from the nest, as it is on every
    ///     other screen, and the list is in that order.
    public func siteOptions(
        includingPresentNest: Bool = false,
        from centre: ChunkCoordinate = .origin
    ) -> [SiteOption] {
        world.siteOptions(includingPresentNest: includingPresentNest, from: centre)
    }
}

extension World {

    /// The list behind `Simulation.siteOptions`, on the world itself so that
    /// a swarm's scouts can be given it on the day they leave: the debate is
    /// held over exactly the cavities the player is later shown.
    public func siteOptions(
        includingPresentNest: Bool = false,
        from centre: ChunkCoordinate = .origin
    ) -> [SiteOption] {
        guard let terrain else { return [] }
        let generator = terrain.generator

        func option(_ cavity: Terrain.Cavity, known: Bool) -> SiteOption {
            let chunk = generator.chunk(at: cavity.chunk)
            return SiteOption(
                chunk: cavity.chunk,
                siteType: cavity.type,
                feature: cavity.feature,
                placeName: chunk.name,
                biome: chunk.biome,
                distanceMetres: cavity.chunk.centre.metresFromOrigin,
                direction: HexCoordinate.origin.direction(to: cavity.chunk.centre),
                combLeft: cavity.combLeft,
                isKnownGround: known,
                isPresentNest: false,
                past: terrain.colony(at: cavity.chunk)?.origin
            )
        }

        var options: [SiteOption] = []

        if includingPresentNest {
            let home = terrain.homeChunk
            options.append(SiteOption(
                chunk: .origin,
                siteType: hive.location.type,
                feature: terrain.nestFeature,
                placeName: home.name,
                biome: home.biome,
                distanceMetres: 0,
                direction: nil,
                combLeft: hive.comb.builtCells,
                isKnownGround: true,
                isPresentNest: true,
                past: nil
            ))
        }

        // Every free cavity in range, nearest first, on ground the colony
        // knows and ground it does not.
        let all = freeCavities(known: nil, within: Self.swarmRings, around: centre)
        let known = all.filter { terrain.hasDiscovered($0.chunk) }

        var chosen = Set(known.prefix(Simulation.nearestSiteOptions).map(\.chunk))
        var grounds = Set(chosen.map { generator.biome(at: $0) })

        // Then the nearest on each kind of ground not yet on the list,
        // wherever it is. This is what makes the choice a choice: a village
        // colony's six nearest cavities are six bee boxes, and the heath is
        // three parishes further on.
        for cavity in all where chosen.count < Simulation.mostSiteOptions {
            let biome = generator.biome(at: cavity.chunk)
            guard !grounds.contains(biome) else { continue }
            grounds.insert(biome)
            chosen.insert(cavity.chunk)
        }

        // And never fewer than a few, if the country has them.
        for cavity in all where chosen.count < Simulation.fewestSiteOptions {
            chosen.insert(cavity.chunk)
        }

        // Read back out of `all`, which is in its own fixed order: the sets
        // above are only ever asked a question, so their hash order cannot
        // reach the list.
        //
        // Nearest first by the flight, with the ring walk settling a tie: a
        // ring of parishes is not all one distance away.
        options += all
            .enumerated()
            .filter { chosen.contains($0.element.chunk) }
            .sorted { one, other in
                let near = one.element.chunk.centre.metresFromOrigin
                let far = other.element.chunk.centre.metresFromOrigin
                return near != far ? near < far : one.offset < other.offset
            }
            .map { option($0.element, known: terrain.hasDiscovered($0.element.chunk)) }

        return options
    }
}

// MARK: - Settling

extension Simulation {

    /// A new colony on this map, at a cavity the map has.
    ///
    /// - Parameters:
    ///   - swarm: who arrives. The swarm that left this colony, or one
    ///     somebody sent; nil for a swarm from off the map, which is a
    ///     founding colony exactly as `newGame(at:)` makes one.
    ///   - chunk: the parish of the cavity. `.origin` is the nest the colony
    ///     is in now, and is only accepted when that colony is dead.
    ///   - keepingCalendar: whether the new colony starts on today's date or
    ///     at the next spring. A swarm that is followed settles the day it is
    ///     followed, so it keeps the calendar — a swarm in June has June's
    ///     forage and half a summer left, which is the honest cost of leaving
    ///     and was not charged before. A colony begun after another died
    ///     starts at the next spring, as it always has, and the colonies on
    ///     the map are given the seasons in between.
    ///
    /// The nest that is left goes on the map. If the colony in it is alive it
    /// becomes a wild colony in the state the engine judges it to be in; if
    /// it is dead its cavity is recorded with the comb still in it.
    ///
    /// - Returns: the new colony, or nil if there is no free cavity there.
    public func settling(
        _ swarm: DepartedSwarm?,
        at chunk: ChunkCoordinate,
        startingAt date: Date,
        seed: UInt64,
        keepingCalendar: Bool,
        generation: Int? = nil,
        queenName: String? = nil,
        from centre: ChunkCoordinate = .origin
    ) -> Simulation? {
        // A swarm from a colony on the map that is still hanging when the
        // player goes somewhere finds its own cavity first. It is dated by a
        // clock that is about to start again, and it should not be offered
        // from a nest the player no longer lives in. Any cavity but the one
        // the player has just chosen.
        if world.terrain?.swarmOnOffer != nil {
            var settled = self
            settled.world.settleWildSwarm(avoiding: chunk)
            return settled.settling(
                swarm, at: chunk, startingAt: date, seed: seed,
                keepingCalendar: keepingCalendar, generation: generation,
                queenName: queenName, from: centre
            )
        }

        guard var terrain = world.terrain else { return nil }

        // Where they are going.
        let type: HiveLocationType
        let feature: SiteFeature?
        let combLeft: Int
        if chunk == .origin {
            guard world.hive.isCollapsed else { return nil }
            type = world.hive.location.type
            feature = terrain.nestFeature
            combLeft = world.hive.comb.builtCells
        } else {
            guard (chunk.centre - centre.centre).metresFromOrigin <= World.swarmRange,
                  let cavity = terrain.cavity(at: chunk), cavity.isFree
            else { return nil }
            type = cavity.type
            feature = cavity.feature
            combLeft = cavity.combLeft

            // What they are leaving.
            leaveNestOnMap(&terrain, abandoned: false)
            terrain.clearRecord(at: chunk)
            terrain.recentre(on: chunk)
            terrain.nestFeature = feature
        }

        // What day it is there.
        var successor: SimClock
        if keepingCalendar {
            let dayOfYear = ((clock.day % Season.daysPerYear) + Season.daysPerYear) % Season.daysPerYear
            successor = SimClock(
                epoch: date,
                tick: dayOfYear * SimClock.ticksPerDay + clock.hourOfDay,
                realSecondsPerTick: clock.realSecondsPerTick,
                maxCatchUpDays: clock.maxCatchUpDays,
                winterSpeed: clock.winterSpeed
            )
            // The year starts again with the colony; the season does not.
            if terrain.fatesSettledThrough != nil {
                terrain.fatesSettledThrough = successor.day / Season.daysPerSeason
            }
        } else {
            successor = SimClock(
                epoch: date,
                realSecondsPerTick: clock.realSecondsPerTick,
                maxCatchUpDays: clock.maxCatchUpDays,
                winterSpeed: clock.winterSpeed
            )
            // Whatever is left of this year passes for the colonies on the
            // map, so that "next spring" is next spring for them as well.
            let seasonOfYear = Season.allCases.firstIndex(of: season) ?? 0
            for index in seasonOfYear..<Season.allCases.count {
                WildColonySystem.settle(&terrain, through: Season.allCases[index])
            }
            terrain.fatesSettledThrough = 0
        }
        successor.resume(at: date)

        // The flowers stay in the ground they were planted in, which is now
        // measured from somewhere else.
        let shift = chunk.centre
        let flowers = patches.map { patch -> FlowerPatch in
            var moved = patch
            if let cell = patch.cell { moved.cell = cell - shift }
            return moved
        }

        let ground = Ground(terrain: terrain, clock: successor, combLeft: combLeft)
        let location = HiveLocation(type: type)
        let line = generation ?? world.lineage.generation + 1

        if let swarm {
            return Simulation.newGame(
                fromSwarm: swarm, at: location, startingAt: date, config: config,
                seed: seed, inheriting: flowers, inheritedOnDay: clock.day,
                importedShares: world.importedShares,
                generation: line, queenName: queenName, on: ground
            )
        }
        var founded = Simulation.newGame(
            at: location, startingAt: date, config: config, seed: seed,
            inheriting: flowers, inheritedOnDay: clock.day,
            importedShares: world.importedShares, on: ground
        )
        founded.world.lineage.generation = line
        return founded
    }

    /// Records the nest the colony is in as a place on the map: a colony, if
    /// there are bees to leave in it, and otherwise the cavity and its comb.
    ///
    /// - Parameter abandoned: every adult has gone, so what is left is comb
    ///   and brood however well the colony was doing.
    func leaveNestOnMap(_ terrain: inout Terrain, abandoned: Bool) {
        let alive = !world.hive.isCollapsed && !abandoned
        let state = alive
            ? WildColonyState(ColonyStatus.evaluate(hive: world.hive, season: season, config: config))
            : .gone
        terrain.record(
            at: .origin,
            siteType: world.hive.location.type,
            feature: terrain.nestFeature,
            // A colony judged collapsed by its numbers is gone, bees or not.
            state: state,
            origin: abandoned ? .abandoned : (alive ? .stayedBehind : .died),
            queenTitle: world.lineage.reigning?.title,
            generation: world.lineage.generation,
            combLeft: state.isAlive ? 0 : world.hive.comb.builtCells
        )
    }

    /// The colony that would follow the swarm that just left, at a cavity on
    /// the map.
    public func followingSwarm(
        toSiteAt chunk: ChunkCoordinate,
        startingAt date: Date,
        seed: UInt64,
        keepingCalendar: Bool = true
    ) -> Simulation? {
        guard let swarm = world.lastSwarm, chunk != .origin else { return nil }
        return settling(
            swarm, at: chunk, startingAt: date, seed: seed,
            keepingCalendar: keepingCalendar,
            queenName: world.lineage.queens.first { $0.number == swarm.queenNumber }?.name
        )
    }
}

// MARK: - Going with a swarm from a colony on the map

extension Simulation {

    /// The swarm one of the colonies on the map has thrown, if it is still
    /// hanging.
    public var wildSwarm: WildSwarm? { world.terrain?.swarmOnOffer }

    /// Where the swarm on offer could settle: the cavities in reach of the
    /// colony it left.
    public func wildSwarmSiteOptions() -> [SiteOption] {
        guard let swarm = wildSwarm else { return [] }
        return siteOptions(from: swarm.chunk)
    }

    /// The colony that would go with the swarm on offer, at a cavity in
    /// reach of the colony it came from.
    ///
    /// This is the way back to a colony the player left. The colony being
    /// played stays where it is and goes on the map in its turn, exactly as
    /// when the player follows a swarm of its own — and a swarm of its own
    /// that was still waiting is let go first, to find a cavity. The new
    /// colony keeps the calendar and is the next in the player's line.
    ///
    /// The queen is the old colony's daughter line, not a queen the player
    /// has a record of, so she is the first of a new list.
    ///
    /// - Returns: the new colony, or nil if no swarm is on offer or there is
    ///   no free cavity there in its reach.
    public func followingWildSwarm(
        toSiteAt chunk: ChunkCoordinate,
        startingAt date: Date,
        seed: UInt64
    ) -> Simulation? {
        guard let offer = wildSwarm, chunk != .origin else { return nil }

        // A swarm of this colony's own goes anywhere but where the player
        // is going, and the one on offer is the one being followed.
        var leaving = self
        leaving.releaseLastSwarm(avoiding: chunk)
        leaving.world.terrain?.swarmOnOffer = nil

        return leaving.settling(
            offer.departedSwarm(config: config), at: chunk, startingAt: date, seed: seed,
            keepingCalendar: true, from: offer.chunk
        )
    }

    /// Lets the swarm on offer go, to find a cavity of its own now rather
    /// than when it has hung long enough.
    ///
    /// - Returns: the event to tell the player with, if it found one.
    @discardableResult
    public mutating func releaseWildSwarm() -> SimEvent? {
        world.settleWildSwarm()
    }
}

// MARK: - Absconding

extension Simulation {

    /// Moves the colony to a cavity on the map.
    ///
    /// What `relocate(to:)` has always done — the adults go, with what honey
    /// they can carry, and everything else stays — but to a place. The nest
    /// that is left is recorded as an empty cavity with its comb in it, the
    /// map is re-centred on the new one, and the garden is left where it was
    /// planted.
    ///
    /// - Returns: whether the colony moved. False when there is no free
    ///   cavity in that parish, or it is out of range.
    @discardableResult
    public mutating func abscond(to chunk: ChunkCoordinate) -> Bool {
        guard chunk != .origin, var terrain = world.terrain else { return false }
        guard chunk.centre.metresFromOrigin <= World.swarmRange,
              let cavity = terrain.cavity(at: chunk), cavity.isFree
        else { return false }

        leaveNestOnMap(&terrain, abandoned: true)
        terrain.clearRecord(at: chunk)
        terrain.recentre(on: chunk)
        terrain.nestFeature = cavity.feature
        world.terrain = terrain

        relocate(to: HiveLocation(type: cavity.type))
        world.hive.comb = Self.comb(
            left: cavity.combLeft, atLeast: world.hive.comb,
            capacity: cavity.type.maximumCells
        )

        // The flowers stay where they are, and are measured from here now.
        let shift = chunk.centre
        for index in world.patches.indices where !world.patches[index].isWild {
            guard let cell = world.patches[index].cell else { continue }
            world.patches[index].cell = cell - shift
            world.patches[index].distanceMetres = (cell - shift).metresFromOrigin
        }

        // And the hedges are the same hedges at new distances. Dug up and
        // planted again rather than moved one by one: a wild stand's cell is
        // in its identifier, and what was out of range may not be now.
        world.removeWildPatches()
        replantWildFlowers()
        clearWildPatchesUnderTheGarden()

        // Nobody is out looking at ground measured from a nest they have left.
        world.scoutingParty = nil
        return true
    }

    /// Stays with the colony and lets the swarm go, which now means it finds
    /// a cavity of its own and goes on the map.
    ///
    /// - Parameter taken: a cavity it may not have, because the player is on
    ///   the way to it.
    public mutating func releaseLastSwarm(avoiding taken: ChunkCoordinate? = nil) {
        guard let swarm = world.lastSwarm else { return }
        world.settleSwarmInTheWild(
            swarm, ids: &ids, config: config,
            on: clock.day, at: clock.date(atTick: clock.tick),
            avoiding: taken
        )
        world.lastSwarm = nil
    }
}

// MARK: - The scouts' debate

extension World {

    /// Apart from the generator's salts and the settling draw.
    static let debateSalt: UInt64 = 53

    /// Holds the departed swarm's debate, if it has not been held.
    ///
    /// Called on the day a swarm leaves. The scouts are given every cavity
    /// the player would be offered, and what they decide is kept on the
    /// swarm. Seeded from the map, the day and the queen, never from the
    /// colony's own dice: see `SwarmDebate.init`.
    mutating func holdSwarmDebate() {
        guard var swarm = lastSwarm, swarm.debate == nil, let terrain else { return }

        let sites = siteOptions().map { option in
            SwarmDebate.Site(
                chunk: option.chunk, siteType: option.siteType, feature: option.feature,
                placeName: option.placeName, distanceMetres: option.distanceMetres,
                combLeft: option.combLeft
            )
        }
        guard !sites.isEmpty else { return }

        swarm.debate = SwarmDebate(
            sites: sites,
            swarmBees: swarm.beeCount,
            seed: WorldGenerator.hash(
                seed: terrain.seed, salt: Self.debateSalt,
                q: swarm.day, r: swarm.queenNumber ?? 0
            )
        )
        lastSwarm = swarm
    }
}

extension Simulation {

    /// How many rounds of the departed swarm's debate have been danced.
    public var swarmDebateRounds: Int {
        guard let swarm = world.lastSwarm else { return 0 }
        return SwarmDebate.rounds(since: swarm.day, day: clock.day, hour: clock.hourOfDay)
    }

    /// Where the departed swarm's scouts have agreed to go, once they have,
    /// and if the cavity is still there to be had.
    public var swarmsChoice: SiteOption? {
        guard let debate = world.lastSwarm?.debate,
              debate.isDecided(after: swarmDebateRounds),
              let chosen = debate.chosen
        else { return nil }
        return siteOptions().first { $0.chunk == chosen }
    }
}
