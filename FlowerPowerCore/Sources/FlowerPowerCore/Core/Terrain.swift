//
//  Terrain.swift
//  FlowerPowerCore
//
//  What the save records about the world: the seed it was drawn from, where
//  the nest stands, which ground has been discovered, and how far the garden
//  has grown. Nothing that can be regenerated is in here — the biomes, the
//  names and eventually the wild flowers all come back out of
//  `WorldGenerator` from the seed, which is why a two-year colony's save is no
//  larger than a two-day one's.
//

/// The world around one colony, as far as it is a matter of record.
public struct Terrain: Codable, Equatable, Sendable {

    /// The seed every chunk is drawn from. Not the colony's seed: the
    /// countryside must not change when the colony's random stream does, and
    /// a colony replayed from a save must find the same ground it left.
    public var seed: UInt64

    /// The chunk the nest is in. The nest itself stands at
    /// `HexCoordinate.origin`, which is why the home chunk is the one whose
    /// centre cell is the origin — `ChunkCoordinate.origin`.
    public var home: ChunkCoordinate

    /// Ground the colony knows about, in the order it came to know it.
    ///
    /// An array rather than a `Set` for one reason and it is the important
    /// one: a `Set` iterated for output comes back in `Hasher` order, which
    /// Swift randomises once per process, and the map would draw itself
    /// differently on every launch. See `PLAN.md` section 4.
    public var discovered: [ChunkCoordinate]

    /// How many rings of the garden are open. One to begin with — the six
    /// cells around the nest, all at 200 m.
    ///
    /// Ten flowers opens the second ring and ten families the third, which is
    /// `MilestoneSystem`'s doing; and planting into a garden that is already
    /// full opens the next one rather than refusing the flower, because
    /// turning away a photograph the player went out and took is the one thing
    /// the garden must never do.
    public var gardenRings: Int

    // MARK: Colonising

    /// Which parish of the country the nest is standing in.
    ///
    /// The nest is always `HexCoordinate.origin` and every coordinate in the
    /// save is measured from it. The country is not: it is a function of the
    /// seed and of where on it something is. This is the difference between
    /// the two — how far, in whole parishes, the nest has moved from where the
    /// first colony on this map was founded. `generator` hands it on, and
    /// `recentre(on:)` is the only thing that changes it.
    public var origin: ChunkCoordinate

    /// What the nest is in, when the ground decided it: the hollow oak, the
    /// church wall. Nil for a nest whose site was chosen from a list, which
    /// is every first colony.
    public var nestFeature: SiteFeature?

    /// Colonies the player is not living in, and the cavities they left.
    /// Oldest first; an array for the reason `discovered` is one.
    public var wildColonies: [WildColony]

    /// The number the next recorded colony takes. Counted rather than derived
    /// from the list, so pruning an old record can never hand its number —
    /// and with it its fate draws — to a new colony.
    public var nextWildColonyID: Int

    /// The season, counted from the clock's own day zero, up to which the
    /// wild colonies' fates have been drawn. Nil until `WildColonySystem`
    /// first sees the map, which is how a save from before Phase 3 starts
    /// counting from today rather than from the day it was founded.
    public var fatesSettledThrough: Int?

    /// How many seasons of fates have been drawn on this map, ever. The
    /// clock starts again with each colony and this does not, so it is what
    /// keeps one season's draw from repeating the last colony's.
    public var fateSeasons: Int

    /// A swarm one of the colonies on the map has thrown, which the player
    /// may go with. One at a time: a second settles the first.
    public var swarmOnOffer: WildSwarm?

    // MARK: Photographed ground

    /// Ground a photograph brought onto the map, oldest first. See
    /// `GroundFind` and `find(_:from:on:)`.
    public var finds: [GroundFind]

    public init(
        seed: UInt64,
        home: ChunkCoordinate = .origin,
        discovered: [ChunkCoordinate]? = nil,
        gardenRings: Int = 1
    ) {
        self.seed = seed
        self.home = home
        // A founding swarm's scouts have already been over the home chunk and
        // the six around it; that much is known before the first bee flies.
        self.discovered = discovered ?? ([home] + home.neighbours)
        self.gardenRings = max(1, gardenRings)
        self.origin = .origin
        self.nestFeature = nil
        self.wildColonies = []
        self.nextWildColonyID = 1
        self.fatesSettledThrough = nil
        self.fateSeasons = 0
        self.swarmOnOffer = nil
        self.finds = []
    }

    /// Decoded by hand for the reason `World` is: everything under
    /// "Colonising" arrived after the first save with a terrain in it, and a
    /// synthesised decoder throws on a key that is not there. The first four
    /// keys have been in every terrain ever written.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        seed = try container.decode(UInt64.self, forKey: .seed)
        home = try container.decode(ChunkCoordinate.self, forKey: .home)
        discovered = try container.decode([ChunkCoordinate].self, forKey: .discovered)
        gardenRings = max(1, try container.decode(Int.self, forKey: .gardenRings))

        origin = try container.decodeIfPresent(ChunkCoordinate.self, forKey: .origin) ?? .origin
        nestFeature = try container.decodeIfPresent(SiteFeature.self, forKey: .nestFeature)
        wildColonies = try container.decodeIfPresent(
            [WildColony].self, forKey: .wildColonies
        ) ?? []
        // A backup is a file somebody can be sent. A counter behind the list
        // it counts would give two colonies one number.
        let stored = try container.decodeIfPresent(Int.self, forKey: .nextWildColonyID) ?? 1
        nextWildColonyID = max(stored, (wildColonies.map(\.id).max() ?? 0) + 1)
        fatesSettledThrough = try container.decodeIfPresent(Int.self, forKey: .fatesSettledThrough)
        fateSeasons = max(0, try container.decodeIfPresent(Int.self, forKey: .fateSeasons) ?? 0)
        swarmOnOffer = try container.decodeIfPresent(WildSwarm.self, forKey: .swarmOnOffer)
        // One find at a time, and one that cannot be read is left out: a
        // parish going back to what the fields say is a small loss, and a
        // save that will not open is the whole colony.
        finds = (try container.decodeIfPresent([Readable<GroundFind>].self, forKey: .finds) ?? [])
            .compactMap(\.value)
    }

    /// The generator this terrain's country comes out of.
    public var generator: WorldGenerator {
        WorldGenerator(seed: seed, origin: origin, finds: finds)
    }

    /// The home chunk, drawn.
    public var homeChunk: Chunk { generator.chunk(at: home) }

    /// The six chunks around home, drawn, in the fixed clockwise order.
    public var neighbouringChunks: [Chunk] {
        home.neighbours.map(generator.chunk(at:))
    }

    /// The home chunk's biome without building its name.
    ///
    /// `homeChunk` is asked for by the interface a few times a refresh;
    /// `homeBiome` is asked for by `ThreatSystem` once per predator per day,
    /// which is twenty-one string constructions a day for a label nobody
    /// reads. Same arithmetic, none of the naming.
    public var homeBiome: Biome { generator.biome(at: home) }

    /// Everything the colony knows, drawn, in the order it came to know it.
    ///
    /// The map can show more than seven chunks now, so this is what it draws
    /// from. Order is `discovered`'s own — arrival order — which puts the home
    /// chunk and its six first and everything the foragers and the scouts
    /// found after them.
    public var discoveredChunks: [Chunk] {
        discovered.map(generator.chunk(at:))
    }

    // MARK: - The fog

    /// Ground the dancers have pointed at: an undiscovered chunk touching a
    /// discovered one, and within the range a bee can actually fly.
    ///
    /// Derived rather than stored, which is the whole reason it is correct.
    /// A stored rumour would have to be kept in step with every discovery, and
    /// a save that got out of step would show a rumour of ground the colony
    /// already stands on.
    ///
    /// In a fixed order: discovered chunks in arrival order, and each one's
    /// neighbours in `HexCoordinate.directions` order — east first, clockwise.
    /// An array rather than a `Set` for the reason `discovered` is one.
    public var rumoured: [ChunkCoordinate] {
        var known = Set(discovered)
        var result: [ChunkCoordinate] = []

        for chunk in discovered {
            for neighbour in chunk.neighbours {
                guard !known.contains(neighbour) else { continue }
                guard Self.isWithinFlight(neighbour) else { continue }
                known.insert(neighbour)
                result.append(neighbour)
            }
        }
        return result
    }

    /// Whether a chunk is close enough that a bee could have been there.
    ///
    /// Measured to the chunk's centre cell, which is the cell the chunk is
    /// named for. `FlowerPatch.maximumForagingRange` is the engine's own edge
    /// and the only edge the world has: past it a patch's distance efficiency
    /// is zero, so ground out there could never be worth anything even if
    /// somebody drew it.
    public static func isWithinFlight(_ chunk: ChunkCoordinate) -> Bool {
        chunk.centre.metresFromOrigin <= FlowerPatch.maximumForagingRange
    }

    // MARK: - The garden

    /// Every cell of the garden that is open, innermost ring first and
    /// clockwise within each ring.
    ///
    /// This is the planting order and the drawing order, and it is fixed: a
    /// player's garden must keep its shape between launches, so nothing here
    /// may ever be sorted by anything but the ring walk.
    ///
    /// The nest's own cell is not in it. The bees live there.
    public var gardenCells: [HexCoordinate] {
        (1...max(1, gardenRings)).flatMap { HexCoordinate.origin.ring(radius: $0) }
    }

    /// Cells in the ring that would be opened next.
    public func cells(inRing ring: Int) -> [HexCoordinate] {
        HexCoordinate.origin.ring(radius: max(1, ring))
    }

    /// Opens the next ring and hands back the cells it added.
    @discardableResult
    public mutating func openNextRing() -> [HexCoordinate] {
        gardenRings += 1
        return cells(inRing: gardenRings)
    }

    /// Opens rings until at least `rings` are open. Never closes one: a
    /// milestone awarded on a garden that has already grown past it should do
    /// nothing rather than take cells away.
    public mutating func unlockRings(upTo rings: Int) {
        gardenRings = max(gardenRings, rings)
    }

    /// Records ground as known, if it is not already. Order is arrival order.
    public mutating func discover(_ chunk: ChunkCoordinate) {
        guard !discovered.contains(chunk) else { return }
        discovered.append(chunk)
    }

    public func hasDiscovered(_ chunk: ChunkCoordinate) -> Bool {
        discovered.contains(chunk)
    }

    // MARK: - Colonies on the map

    /// How many records of dead colonies the map keeps. A cavity whose record
    /// is dropped goes back to being whatever the ground says it is.
    public static let goneColonyLimit = 24

    /// Colonies still alive, oldest first.
    public var livingColonies: [WildColony] { wildColonies.filter(\.isAlive) }

    /// Whatever is recorded at a parish: a colony living there, or the cavity
    /// one left. The newest record wins, which is the one that is true now.
    public func colony(at chunk: ChunkCoordinate) -> WildColony? {
        wildColonies.last { $0.chunk == chunk }
    }

    /// Puts a colony on the map and hands back the record.
    ///
    /// Anything already recorded at that parish is replaced: a cavity holds
    /// one colony, and a swarm that settles where another died is the colony
    /// there now.
    @discardableResult
    public mutating func record(
        at chunk: ChunkCoordinate,
        siteType: HiveLocationType,
        feature: SiteFeature?,
        state: WildColonyState,
        origin: WildColony.Origin,
        queenTitle: String? = nil,
        generation: Int = 1,
        combLeft: Int = 0
    ) -> WildColony {
        wildColonies.removeAll { $0.chunk == chunk }
        let colony = WildColony(
            id: nextWildColonyID, chunk: chunk, siteType: siteType, feature: feature,
            state: state, origin: origin, queenTitle: queenTitle,
            generation: generation, combLeft: combLeft
        )
        nextWildColonyID += 1
        wildColonies.append(colony)
        pruneGoneColonies()
        return colony
    }

    /// Forgets whatever is recorded at a parish. For the cavity a colony is
    /// about to move into.
    public mutating func clearRecord(at chunk: ChunkCoordinate) {
        wildColonies.removeAll { $0.chunk == chunk }
    }

    /// Drops the oldest records of dead colonies past the limit. Living ones
    /// are never dropped.
    mutating func pruneGoneColonies() {
        let gone = wildColonies.filter { !$0.isAlive }
        guard gone.count > Self.goneColonyLimit else { return }
        let dropped = Set(gone.prefix(gone.count - Self.goneColonyLimit).map(\.id))
        wildColonies.removeAll { dropped.contains($0.id) }
    }

    // MARK: - Sites

    /// A cavity a colony could live in, with what the map knows about it.
    public struct Cavity: Equatable, Sendable {
        public let chunk: ChunkCoordinate
        public let type: HiveLocationType
        public let feature: SiteFeature?
        /// Drawn comb a dead colony left there.
        public let combLeft: Int
        /// The colony living in it, if one is.
        public let occupant: WildColony?

        public var isFree: Bool { occupant == nil }
    }

    /// The cavity in a parish, if there is one.
    ///
    /// A record comes first and the ground second. Where a colony has lived,
    /// the cavity is what that colony lived in — which for a player's first
    /// nest is the site they chose from a list, whatever the generator would
    /// have put there — and where none has, it is whatever the seed says.
    public func cavity(at chunk: ChunkCoordinate) -> Cavity? {
        if let record = colony(at: chunk) {
            return Cavity(
                chunk: chunk, type: record.siteType, feature: record.feature,
                combLeft: record.isAlive ? 0 : record.combLeft,
                occupant: record.isAlive ? record : nil
            )
        }
        guard let site = generator.site(in: chunk) else { return nil }
        return Cavity(
            chunk: chunk, type: site.type, feature: site.feature, combLeft: 0, occupant: nil
        )
    }

    // MARK: - Moving the nest

    /// Makes a parish the one the nest is in.
    ///
    /// The nest is the origin; that is the rule everything else in the engine
    /// is written to. So the colony does not move across the map — the map
    /// moves under the colony, by a whole number of parishes, which is the
    /// one kind of move that leaves the lattice exactly where it was. Every
    /// recorded coordinate is shifted the same way, `origin` remembers how
    /// far the nest has come, and the generator, told that, goes on drawing
    /// the same oak in the same wood.
    ///
    /// Patches are not here to be moved: they belong to the `World`, and
    /// `Simulation` shifts their cells by the same parish in the same breath.
    ///
    /// The new home and the six round it go to the front of `discovered` —
    /// a swarm's scouts have been over that much, exactly as a founding
    /// swarm's have — and the garden starts again at one ring, because the
    /// garden is the ground beside the nest and this is new ground.
    public mutating func recentre(on chunk: ChunkCoordinate) {
        guard chunk != .origin else { return }

        func moved(_ place: ChunkCoordinate) -> ChunkCoordinate {
            ChunkCoordinate(q: place.q - chunk.q, r: place.r - chunk.r)
        }

        origin = ChunkCoordinate(q: origin.q + chunk.q, r: origin.r + chunk.r)

        let doorstep = [ChunkCoordinate.origin] + ChunkCoordinate.origin.neighbours
        discovered = doorstep + discovered.map(moved).filter { !doorstep.contains($0) }

        for index in wildColonies.indices {
            wildColonies[index].chunk = moved(wildColonies[index].chunk)
        }
        if let swarm = swarmOnOffer {
            swarmOnOffer?.chunk = moved(swarm.chunk)
        }

        home = .origin
        gardenRings = 1
    }
}
