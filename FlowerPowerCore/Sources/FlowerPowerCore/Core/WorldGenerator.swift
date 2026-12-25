//
//  WorldGenerator.swift
//  FlowerPowerCore
//
//  The countryside, as a pure function of a seed and a coordinate.
//
//  Nothing the generator produces is ever stored. A chunk is regenerated on
//  demand, every time, which is why the save does not grow with the map and
//  why an old save can have a world derived around it. The save records only
//  what has *happened*: which ground has been discovered, what the player has
//  planted. See `Terrain`.
//
//  That makes determinism the whole contract, and a stricter one than the
//  colony's. The colony has to replay identically from a seed within a
//  process; a chunk has to come out the same on the phone, on the watch, in
//  `beesim` on Windows, and in a save opened next year. So the generator never
//  touches `Hasher` — Swift seeds it randomly once per process — never draws
//  from the colony's `SeededRandom`, and never iterates a `Dictionary`. It
//  does integer arithmetic on `(seed, salt, q, r)` and nothing else.
//  `WorldGeneratorTests` pins `chunk(at:)` against literal expected values for
//  a fixed seed, so a change to the hash that looks harmless fails a test
//  rather than quietly moving everybody's map.
//

/// Draws the country around the nest.
public struct WorldGenerator: Equatable, Sendable {

    public let seed: UInt64

    /// Which parish of the country the nest is standing in.
    ///
    /// Every coordinate this type is asked about is measured from the nest,
    /// because that is how the whole engine counts. The country itself does
    /// not move when a colony does, so the generator has to know where on it
    /// the nest is: a coordinate is shifted by this before it is hashed, and
    /// the answer comes back in the nest's terms again. Zero for a colony
    /// that has never moved, which is every colony before Phase 3 — so an old
    /// save draws exactly the map it always drew. See `Terrain.recentre(on:)`.
    public let origin: ChunkCoordinate

    /// Ground that is not what the fields say it is, because a photograph
    /// put it there. See `GroundFind`. Empty for every map before
    /// 2026-12-24 and for every map nobody has photographed anything
    /// far-fetched on, and then the generator is exactly the function of the
    /// seed it always was.
    public let finds: [GroundFind]

    public init(seed: UInt64, origin: ChunkCoordinate = .origin, finds: [GroundFind] = []) {
        self.seed = seed
        self.origin = origin
        self.finds = finds
    }

    /// A parish in the country's own terms rather than the nest's.
    func absolute(_ chunk: ChunkCoordinate) -> ChunkCoordinate {
        ChunkCoordinate(q: chunk.q + origin.q, r: chunk.r + origin.r)
    }

    /// A cell in the country's own terms. Chunk centres are a lattice, so the
    /// shift for a cell is simply the centre of the parish the nest is in.
    func absolute(_ cell: HexCoordinate) -> HexCoordinate {
        cell + origin.centre
    }

    // MARK: - The hash

    /// A small integer hash of a seed, a field salt and a lattice point.
    ///
    /// SplitMix64's mixing function with the coordinates folded in, which is
    /// the same arithmetic `SeededRandom` already trusts. Written out rather
    /// than reusing `SeededRandom` because this is not a stream: the same
    /// point must give the same answer whenever it is asked, in any order, in
    /// any process.
    ///
    /// `Int` is 64-bit on every platform the game targets, and the bit pattern
    /// is taken rather than the value so that negative coordinates — half the
    /// world — mix as well as positive ones.
    static func hash(seed: UInt64, salt: UInt64, q: Int, r: Int) -> UInt64 {
        var z = seed &+ (salt &* 0x9E37_79B9_7F4A_7C15)
        z = z &+ (UInt64(bitPattern: Int64(q)) &* 0xC2B2_AE3D_27D4_EB4F)
        z = z &+ (UInt64(bitPattern: Int64(r)) &* 0x1656_67B1_9E37_79F9)
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// The hash as a value in 0..<1, the same way `SeededRandom.unitValue`
    /// does it.
    static func unit(seed: UInt64, salt: UInt64, q: Int, r: Int) -> Double {
        Double(hash(seed: seed, salt: salt, q: q, r: r) >> 11)
            * (1.0 / 9_007_199_254_740_992.0)
    }

    // MARK: - The fields

    /// Which of the three noise fields a sample belongs to. The salt is what
    /// keeps them independent of one another; three fields drawn from the same
    /// salt would be the same field.
    enum Field: UInt64 {
        case wetness = 1
        case openness = 2
        case settlement = 3
    }

    /// How many chunks a feature of the landscape spans.
    ///
    /// The fields are sampled on a lattice this many chunks apart and
    /// interpolated between, which is what makes a biome a region rather than
    /// a speckle. Four chunks is about five kilometres — a river valley, a
    /// stretch of moor, a village and its fields. A chunk that straddles two
    /// is the interesting one, and there are enough of them at this scale.
    static let featureChunks = 4

    /// Smooth value noise over chunk coordinates.
    ///
    /// Value noise rather than anything cleverer: it is four hashes and three
    /// interpolations, it is exactly reproducible in integer arithmetic, and
    /// at this scale nobody can tell it from Perlin. The smoothstep is what
    /// stops the biome boundaries following the lattice.
    func field(_ field: Field, at chunk: ChunkCoordinate) -> Double {
        let chunk = absolute(chunk)
        let scale = Double(Self.featureChunks)
        let x = Double(chunk.q) / scale
        let y = Double(chunk.r) / scale

        let x0 = Int(x.rounded(.down))
        let y0 = Int(y.rounded(.down))
        let fx = Self.smooth(x - Double(x0))
        let fy = Self.smooth(y - Double(y0))

        let corner00 = Self.unit(seed: seed, salt: field.rawValue, q: x0, r: y0)
        let corner10 = Self.unit(seed: seed, salt: field.rawValue, q: x0 + 1, r: y0)
        let corner01 = Self.unit(seed: seed, salt: field.rawValue, q: x0, r: y0 + 1)
        let corner11 = Self.unit(seed: seed, salt: field.rawValue, q: x0 + 1, r: y0 + 1)

        let top = corner00 + (corner10 - corner00) * fx
        let bottom = corner01 + (corner11 - corner01) * fx
        return top + (bottom - top) * fy
    }

    /// Hermite smoothstep, so the interpolation has no corners in it.
    static func smooth(_ t: Double) -> Double {
        t * t * (3 - 2 * t)
    }

    /// How wet the ground is, 0...1.
    public func wetness(at chunk: ChunkCoordinate) -> Double { field(.wetness, at: chunk) }

    /// Grass against trees, 0 closed to 1 open.
    public func openness(at chunk: ChunkCoordinate) -> Double { field(.openness, at: chunk) }

    /// How near people are, 0...1.
    public func settlement(at chunk: ChunkCoordinate) -> Double { field(.settlement, at: chunk) }

    // MARK: - Biome

    /// Which biome the fields add up to.
    ///
    /// Read as a ladder, most decisive first, which is what `WORLD.md`
    /// section 5 describes: settlement overrides everything, because people
    /// are the one thing that replaces whatever was there; then the wet
    /// ground; then the dry open ground; then trees against grass. What falls
    /// between is hedgerow, which is the honest answer — a field margin *is*
    /// the boundary between two other things.
    ///
    /// Wet-and-closed is deliberately not modelled: there is no fen woodland
    /// in the catalogue, so it reads as riverbank, which has the willow in it.
    public func biome(at chunk: ChunkCoordinate) -> Biome {
        if !finds.isEmpty {
            let place = absolute(chunk)
            for find in finds where find.transplanted && find.place == place {
                return find.biome
            }
        }
        return fieldBiome(at: chunk)
    }

    /// What the fields alone say, whatever has been photographed since.
    func fieldBiome(at chunk: ChunkCoordinate) -> Biome {
        let settlement = self.settlement(at: chunk)
        let wetness = self.wetness(at: chunk)
        let openness = self.openness(at: chunk)

        if settlement > 0.72 { return .village }
        if settlement > 0.55, openness > 0.50, wetness < 0.55 { return .farmland }
        if wetness > 0.68 { return .riverbank }
        if wetness < 0.32, openness > 0.55 { return .heath }
        if openness < 0.38 { return .woodland }
        if openness > 0.58 { return .meadow }
        return .hedgerow
    }

    // MARK: - Chunks

    /// The chunk at a coordinate. Pure, and the same every call.
    public func chunk(at coordinate: ChunkCoordinate) -> Chunk {
        let biome = self.biome(at: coordinate)
        return Chunk(
            coordinate: coordinate,
            biome: biome,
            name: name(for: biome, at: coordinate)
        )
    }

    // MARK: - Wild flowers

    /// What grows wild in a chunk, and where.
    ///
    /// The generator's output is a *description* rather than a `FlowerPatch`:
    /// it says which cell, which species and how big the stand runs, and
    /// nothing about identifiers, capacity or the day. That is deliberate.
    /// Patches carry ids from the colony's `IDGenerator` and state the save
    /// has to keep, and neither of those can come out of a pure function of a
    /// coordinate — so the generator describes the ground and
    /// `World.discover(_:ids:config:)` is what turns a description into a
    /// patch, once, at the moment a bee finds it.
    public struct WildPatchSeed: Equatable, Sendable {

        /// Where it stands. Its distance from the nest follows from this.
        public let cell: HexCoordinate

        /// A `FlowerCatalogue` identifier.
        public let speciesID: String

        /// How big this particular stand is, against the biome's own base.
        /// Around 1.0, and multiplied by `Biome.wildAbundance` and the world's
        /// `SimulationConfig.wildPatchYield` to reach the patch's
        /// `capacityScale`.
        public let variation: Double

        public init(cell: HexCoordinate, speciesID: String, variation: Double) {
            self.cell = cell
            self.speciesID = speciesID
            self.variation = variation
        }
    }

    /// Salts for the wild-flower draws. Distinct from the field salts above,
    /// so moving a biome boundary does not shuffle every hedge in the county.
    private enum WildSalt: UInt64 {
        case placement = 21
        case species = 22
        case size = 23
    }

    /// The wild flowers of a chunk, in the chunk's own fixed cell order.
    ///
    /// Choosing *k* of the 37 cells without an RNG stream: every cell is given
    /// a hash, and the *k* smallest win, ties broken by the cell's position in
    /// the walk. That is a stable selection with no state, which is what lets
    /// a chunk be regenerated identically whenever anybody asks — on the
    /// phone, on the watch, and in a save opened next year.
    ///
    /// Species are drawn from the biome's list weighted by the catalogue's
    /// rarity, common most: a hedge is mostly bramble with the odd stand of
    /// something better, which is the whole reason `FlowerRarity` exists.
    /// Integer arithmetic throughout — a modulo of the hash — so nothing here
    /// can move with the floating-point unit.
    /// - Parameter density: multiplies the biome's own count, so how thick the
    ///   country is can be swept without editing seven numbers. One is the
    ///   table as written. The *choice* of cells does not move with it — the
    ///   ranking is the same ranking and a denser world simply takes more of
    ///   it — so raising the density adds hedges rather than rearranging them.
    public func wildPatches(
        in coordinate: ChunkCoordinate, density: Double = 1
    ) -> [WildPatchSeed] {
        let biome = self.biome(at: coordinate)
        let cells = coordinate.cells
        let scaled = Int((Double(biome.wildPatchCount) * max(0, density)).rounded())
        let wanted = min(scaled, cells.count)
        guard wanted > 0 else { return [] }

        // Rank the cells by their placement hash. The cell's position in the
        // walk is the tie-break, so two cells that hash the same still come
        // out in a fixed order.
        struct Ranked {
            let position: Int
            let cell: HexCoordinate
            let key: UInt64
        }

        var ranked: [Ranked] = []
        ranked.reserveCapacity(cells.count)
        for (position, cell) in cells.enumerated() {
            // Hashed where the cell is in the country, kept where it is from
            // the nest: the hedge stays in its field when the colony moves.
            let place = absolute(cell)
            let key = Self.hash(
                seed: seed, salt: WildSalt.placement.rawValue, q: place.q, r: place.r
            )
            ranked.append(Ranked(position: position, cell: cell, key: key))
        }
        ranked.sort { left, right in
            left.key == right.key ? left.position < right.position : left.key < right.key
        }

        let weighted = Self.weightedSpecies(for: biome)
        guard !weighted.isEmpty else { return [] }

        // Back into cell order before returning, so the patches of a chunk are
        // always created in the same sequence and take their identifiers from
        // the colony's counter in that sequence.
        let chosen = ranked.prefix(wanted).sorted { $0.position < $1.position }

        var seeds: [WildPatchSeed] = []
        seeds.reserveCapacity(chosen.count)
        for entry in chosen {
            let place = absolute(entry.cell)
            let draw = Self.hash(
                seed: seed, salt: WildSalt.species.rawValue, q: place.q, r: place.r
            )
            let index = Int(draw % UInt64(weighted.count))
            // A stand is 0.7 to 1.3 of the biome's base. Enough that two hedges
            // are not the same hedge; not enough that the ground's character
            // comes from the dice.
            let size = Self.unit(
                seed: seed, salt: WildSalt.size.rawValue, q: place.q, r: place.r
            )
            seeds.append(WildPatchSeed(
                cell: entry.cell,
                speciesID: weighted[index],
                variation: 0.7 + size * 0.6
            ))
        }
        return seeds
    }

    /// The biome's species list with each identifier repeated by how common
    /// the plant is, so a uniform draw over the expanded list is a draw
    /// weighted by rarity.
    ///
    /// An array rather than a running total because the lists are five to
    /// eleven entries long: the expanded list is at most thirty-odd strings,
    /// built once per chunk, and it makes the weighting something a reader can
    /// see rather than something they have to trust.
    static func weightedSpecies(for biome: Biome) -> [String] {
        var expanded: [String] = []
        for identifier in biome.species {
            let rarity = FlowerCatalogue.species(withID: identifier)?.rarity ?? .common
            let weight: Int
            switch rarity {
            case .common: weight = 4
            case .uncommon: weight = 2
            case .rare: weight = 1
            }
            expanded.append(contentsOf: repeatElement(identifier, count: weight))
        }
        return expanded
    }

    /// How much of a chunk's wild forage is actually standing on a given day.
    ///
    /// Capacity times whether the plant is in flower, summed over the chunk.
    /// It is what `ExplorationSystem` weighs a rumoured chunk by: a forager
    /// blundering into the next parish is far more likely to come back with
    /// news of it when there is a field of rape in it than when there is
    /// nothing out, which is the only sense in which the bees can be said to
    /// choose where they explore.
    public func wildRichness(
        in coordinate: ChunkCoordinate, during season: Season, density: Double = 1
    ) -> Double {
        let biome = self.biome(at: coordinate)
        return wildPatches(in: coordinate, density: density).reduce(0.0) { total, seed in
            guard let species = FlowerCatalogue.species(withID: seed.speciesID),
                  species.isInBloom(during: season)
            else { return total }
            return total + seed.variation * biome.wildAbundance
        }
    }

    /// The first seed at or after `start` whose home chunk is this biome.
    ///
    /// For `beesim --biome`, and for a test that wants particular ground
    /// underfoot. A linear scan rather than anything clever: the fields are
    /// smooth noise and every biome turns up within a few hundred seeds, and a
    /// scan is reproducible where a solver would not be.
    ///
    /// Returns nil rather than looping forever if a biome cannot be found
    /// within `limit` — a caller that asked for the impossible gets to say so.
    public static func seed(producing biome: Biome, from start: UInt64, limit: Int = 100_000) -> UInt64? {
        for offset in 0..<limit {
            let candidate = start &+ UInt64(offset)
            if WorldGenerator(seed: candidate).biome(at: .origin) == biome { return candidate }
        }
        return nil
    }

    // MARK: - Names

    /// What the ground is called.
    ///
    /// The player never sees "chunk (3, -1)"; they see a stretch of country
    /// with a name. Two words for most of it — a qualifier and a noun the
    /// biome supplies — and for a village the older form that English place
    /// names actually take, a thing at a place: *the Churchyard at
    /// Coldharbour*.
    ///
    /// Drawn from the same hash as the fields, on its own salts, so a chunk's
    /// name is as reproducible as its biome.
    ///
    /// **And no two within reach of each other are the same.** Eighty names
    /// a kind of ground, and fifty for a village, is not many for a map of a
    /// hundred parishes, and a name stopped being a label the day a swarm
    /// could be sent to one: two Almshouses at Nettlebed on a list of
    /// cavities are a choice the player cannot read. So a parish that would
    /// have the name of another within `nameReach` of it, and comes after it
    /// in a fixed order, is called something else — the same noun, with a
    /// word from a second list that the first never uses. The first of any
    /// such group keeps its name, which is why most parishes are called what
    /// they were before this existed.
    func name(for biome: Biome, at coordinate: ChunkCoordinate) -> String {
        let place = absolute(coordinate)
        let draws = Self.nameDraws(seed: seed, biome: biome, at: place)
        let noun = Self.nouns(for: biome)[draws.noun]

        let second: String
        if isFirstOfItsName(biome, atAbsolute: place) {
            second = biome == .village ? Self.places[draws.second] : Self.qualifiers[draws.second]
        } else {
            let other = secondName(for: biome, atAbsolute: place, depth: 0)
            second = biome == .village ? Self.otherPlaces[other] : Self.otherQualifiers[other]
        }
        return biome == .village ? "the \(noun) at \(second)" : "\(second) \(noun)"
    }

    /// The two draws a name is first made of: the noun, and the qualifier
    /// or, for a village, the place. Two parishes on the same kind of ground
    /// would have the same name exactly when these are the same.
    ///
    /// - Parameter place: an absolute coordinate.
    static func nameDraws(
        seed: UInt64, biome: Biome, at place: ChunkCoordinate
    ) -> (noun: Int, second: Int) {
        (
            noun: index(seed: seed, salt: 11, coordinate: place, count: nouns(for: biome).count),
            second: biome == .village
                ? index(seed: seed, salt: 13, coordinate: place, count: places.count)
                : index(seed: seed, salt: 12, coordinate: place, count: qualifiers.count)
        )
    }

    /// How far apart, in parishes, two parishes have to be before they may
    /// share a name. A little further than a swarm flies, so nothing a nest
    /// can reach is called what the nest is, and nothing in reach of
    /// anything is called what it is.
    static let nameReach = 6

    /// How many second names a parish has to choose from, in its own order.
    static let nameChoices = 6

    /// How many renamed parishes in a row are followed before giving up. A
    /// chain this long needs nine parishes, each within reach of the next
    /// and each wanting a second name the one before took.
    static let nameDepth = 8

    /// The parishes within reach of one that come before it, in the order
    /// names are given out in: by `q`, then by `r`, in the country's own
    /// coordinates. A hexagon of parishes is the pairs whose two steps and
    /// their sum are all short.
    private static func earlier(than place: ChunkCoordinate) -> [ChunkCoordinate] {
        var found: [ChunkCoordinate] = []
        let reach = nameReach
        for dq in -reach...0 {
            for dr in max(-reach, -reach - dq)...min(reach, reach - dq) {
                guard dq < 0 || dr < 0 else { continue }
                found.append(ChunkCoordinate(q: place.q + dq, r: place.r + dr))
            }
        }
        return found
    }

    /// Whether no earlier parish within reach would be called the same.
    ///
    /// Two hashes a parish, and the biome only of one whose draws match.
    ///
    /// - Parameter place: an absolute coordinate.
    func isFirstOfItsName(_ biome: Biome, atAbsolute place: ChunkCoordinate) -> Bool {
        // Asked in the country's own coordinates from here on.
        let country = origin == .origin && finds.isEmpty ? self : WorldGenerator(seed: seed)
        let nounCount = Self.nouns(for: biome).count
        let secondSalt: UInt64 = biome == .village ? 13 : 12
        let secondCount = biome == .village ? Self.places.count : Self.qualifiers.count
        let noun = Self.index(seed: seed, salt: 11, coordinate: place, count: nounCount)
        let second = Self.index(seed: seed, salt: secondSalt, coordinate: place, count: secondCount)

        for other in Self.earlier(than: place) {
            if Self.index(seed: seed, salt: 11, coordinate: other, count: nounCount) == noun,
               Self.index(seed: seed, salt: secondSalt, coordinate: other, count: secondCount) == second,
               country.biome(at: other) == biome {
                return false
            }
        }
        return true
    }

    /// The second names a parish would take, in the order it would take
    /// them: indices into `otherPlaces` for a village and `otherQualifiers`
    /// for anything else.
    private static func secondChoices(
        seed: UInt64, biome: Biome, at place: ChunkCoordinate
    ) -> [Int] {
        let count = biome == .village ? otherPlaces.count : otherQualifiers.count
        return (0..<nameChoices).map { choice in
            index(seed: seed, salt: 14 + UInt64(choice), coordinate: place, count: count)
        }
    }

    /// What a parish that cannot have its first name is called instead.
    ///
    /// The first of its own choices that no earlier renamed parish within
    /// reach, with the same noun, ended up with. Which means asking what
    /// those ended up with, which is this question again — but only of a
    /// parish that is itself renamed and shares one of these choices, and
    /// there are few enough of those that the asking stops almost at once.
    ///
    /// Two renamed parishes within reach can therefore never share a name,
    /// because the later looked at the earlier; and a renamed parish can
    /// never share one with a parish that kept its own, because the two
    /// lists have no word in common.
    ///
    /// - Parameter place: an absolute coordinate.
    /// - Returns: an index into the second list for this kind of ground.
    func secondName(for biome: Biome, atAbsolute place: ChunkCoordinate, depth: Int) -> Int {
        let country = origin == .origin && finds.isEmpty ? self : WorldGenerator(seed: seed)
        let nounCount = Self.nouns(for: biome).count
        let noun = Self.index(seed: seed, salt: 11, coordinate: place, count: nounCount)
        let choices = Self.secondChoices(seed: seed, biome: biome, at: place)

        var taken: [Int] = []
        for other in Self.earlier(than: place) {
            guard Self.index(seed: seed, salt: 11, coordinate: other, count: nounCount) == noun else {
                continue
            }
            let theirs = Self.secondChoices(seed: seed, biome: biome, at: other)
            guard theirs.contains(where: choices.contains),
                  country.biome(at: other) == biome,
                  !country.isFirstOfItsName(biome, atAbsolute: other)
            else { continue }
            taken.append(
                depth < Self.nameDepth
                    ? country.secondName(for: biome, atAbsolute: other, depth: depth + 1)
                    : theirs[0]
            )
        }
        // Every one of them taken is six earlier parishes of one noun, all
        // renamed, all within reach. Somebody is going to share.
        return choices.first { !taken.contains($0) } ?? choices[0]
    }

    /// The qualifiers a parish takes when its first name is another's. The
    /// same kind of word as `qualifiers`, and none of them in it.
    static let otherQualifiers: [String] = [
        "Rook", "Hare", "Elder", "Thorn", "Withy", "Clay", "Chalk", "Red",
        "Grey", "High", "Low", "Far", "Glebe", "Kiln", "Pound", "Tithe",
        "Warren", "Marl", "Rush", "Briar", "Lark", "Hazel", "Holly", "Crow"
    ]

    /// And the villages. None of them in `places`.
    static let otherPlaces: [String] = [
        "Wendlebury", "Ashcombe", "Fenwick", "Hartwell", "Littlecote",
        "Morton", "Netherby", "Orchardleigh", "Pennington", "Radwell",
        "Saxby", "Tidmarsh", "Upcott", "Wickham", "Yarnton",
        "Barrowden", "Chilcote", "Dunmere", "Elmstead", "Foxholes"
    ]

    /// An index into a word list, from the hash. Modulo rather than a scaled
    /// unit value, so the choice is exact integer arithmetic and cannot move
    /// with the floating-point unit.
    static func index(
        seed: UInt64, salt: UInt64, coordinate: ChunkCoordinate, count: Int
    ) -> Int {
        guard count > 0 else { return 0 }
        return Int(hash(seed: seed, salt: salt, q: coordinate.q, r: coordinate.r) % UInt64(count))
    }

    /// English landscape qualifiers, the kind an Ordnance Survey sheet is full
    /// of. Deliberately plain: the name should sound like somewhere, not like
    /// a fantasy map.
    static let qualifiers: [String] = [
        "Mill", "Long", "Hollow", "Nether", "Upper", "Cold", "Broad", "Stony",
        "Fox", "Heron", "Alder", "Ash", "Black", "White", "Old", "Green"
    ]

    /// Villages to hang a churchyard or a lime avenue on.
    static let places: [String] = [
        "Coldharbour", "Nettlebed", "Thornbury", "Marsham", "Oakley",
        "Winterbourne", "Hallowfield", "Draycott", "Stanton", "Belchworth"
    ]

    /// What each kind of ground is called, in a fixed order.
    static func nouns(for biome: Biome) -> [String] {
        switch biome {
        case .meadow: return ["Meadow", "Leas", "Pasture", "Green", "Mead"]
        case .hedgerow: return ["Hedges", "Margin", "Balk", "Headland", "Shaw"]
        case .woodland: return ["Wood", "Copse", "Holt", "Hanger", "Spinney"]
        case .riverbank: return ["Reach", "Withies", "Water", "Carr", "Ford"]
        case .farmland: return ["Field", "Furlong", "Acres", "Tilth", "Stubble"]
        case .village: return ["Churchyard", "Green", "Gardens", "Almshouses", "Lime Walk"]
        case .heath: return ["Bank", "Moor", "Heath", "Down", "Tops"]
        // The far country keeps the map's plain qualifiers — "Long", "Stony",
        // "Fox" — and takes its own word for the ground: Long Coulee, Stony
        // Wash, Black Spruces.
        case .prairie: return ["Prairie", "Coulee", "Swale", "Bluestem", "Draw"]
        case .garrigue: return ["Garrigue", "Terraces", "Maquis", "Hillside", "Scrub"]
        case .savanna: return ["Thornveld", "Bushveld", "Kopje", "Pan", "Savanna"]
        case .taiga: return ["Spruces", "Burn", "Muskeg", "Birches", "Taiga"]
        case .desert: return ["Wash", "Mesa", "Arroyo", "Flats", "Bajada"]
        case .rainforest: return ["Canopy", "Clearing", "Creek", "Ridge", "Rainforest"]
        case .bush: return ["Gully", "Mallee", "Bush", "Ridge", "Scrub"]
        }
    }
}

/// One generated stretch of country.
///
/// A value, not a record: nothing here is saved, and two `Chunk`s from the
/// same seed and coordinate are equal because they are the same arithmetic run
/// twice. `Codable` only so it can ride along on a snapshot to the watch.
public struct Chunk: Codable, Equatable, Sendable, Identifiable {

    public let coordinate: ChunkCoordinate
    public let biome: Biome
    /// What the player sees instead of a coordinate.
    public let name: String

    public init(coordinate: ChunkCoordinate, biome: Biome, name: String) {
        self.coordinate = coordinate
        self.biome = biome
        self.name = name
    }

    public var id: ChunkCoordinate { coordinate }

    /// The cell at the middle of it.
    public var centre: HexCoordinate { coordinate.centre }
}
