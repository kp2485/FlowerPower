//
//  Sites.swift
//  FlowerPowerCore
//
//  Where a colony could live: the cavities the country has in it.
//
//  Until now a site was a choice from a list of ten. The player picked "inside
//  a wall" and the colony was inside a wall, nowhere in particular. Phase 3 of
//  `docs/WORLD.md` puts the cavity on the ground: a parish has an old oak in
//  it or it does not, and what a swarm is choosing between is the oak in the
//  wood at a kilometre and a half and the church wall in the village at four.
//
//  **One site to a parish, at its centre.** `WORLD.md` section 5 sketched
//  features scattered over a chunk's cells and none, one or two sites apiece.
//  This is none or one, and always the centre cell, for a reason that is
//  about the whole engine rather than about sites: the nest stands at
//  `HexCoordinate.origin` and every distance in the game is measured from
//  there. A colony that moves to a chunk's centre moves by a whole number of
//  chunks, so the map can be re-centred on the new nest exactly — every chunk
//  is still a chunk, every cell still belongs to the parish it did — and the
//  origin goes on being the nest. A site three cells off-centre would leave
//  the lattice askew under every colony after the first. See
//  `Terrain.recentre(on:)`.
//
//  Like everything the generator produces, a site is never stored. It is a
//  function of the seed and the coordinate, so the save does not grow with the
//  map. What *happens* at a site is stored — see `WildColony`.
//

/// What a cavity is in. Each feature offers exactly one kind of nest.
///
/// The list is `WORLD.md` section 4's "sites its features offer" column,
/// written as the things themselves: the player is not choosing a "human
/// structure", they are choosing the barn.
public enum SiteFeature: String, Codable, CaseIterable, Sendable {

    case hollowOak
    case windfall
    case willowBough
    case bankBurrow
    case oldSett
    case barnRoof
    case beeBox
    case churchWall
    case chimney
    case outcrop
    case rockCleft
    case dryMound
    // For the far country, where the tree is not an oak or a beech.
    case hollowTrunk
    case windfallen

    /// The kind of nest it is. Everything the engine does with a site —
    /// insulation, room, how easily it is held — comes from this, exactly as
    /// it did when the type was chosen from a list.
    public var siteType: HiveLocationType {
        switch self {
        case .hollowOak, .hollowTrunk: return .livingTreeCavity
        case .windfall, .windfallen: return .fallenTree
        case .willowBough: return .underTreeBranch
        case .bankBurrow, .oldSett: return .animalBurrow
        case .barnRoof, .chimney: return .humanStructure
        case .beeBox: return .nestbox
        case .churchWall: return .insideWalls
        case .outcrop: return .cliff
        case .rockCleft: return .cave
        case .dryMound: return .termiteMound
        }
    }

    /// What it is called, as it would follow "the swarm settled in".
    public var displayName: String {
        switch self {
        case .hollowOak: return "the hollow oak"
        case .windfall: return "the fallen beech"
        case .willowBough: return "a willow bough"
        case .bankBurrow: return "a burrow in the bank"
        case .oldSett: return "the old sett"
        case .barnRoof: return "the barn roof"
        case .beeBox: return "an empty bee box"
        case .churchWall: return "the church wall"
        case .chimney: return "a cold chimney"
        case .outcrop: return "the rock face"
        case .rockCleft: return "a cleft in the rock"
        case .dryMound: return "the dry mound"
        case .hollowTrunk: return "a hollow trunk"
        case .windfallen: return "a fallen trunk"
        }
    }

    /// The same, standing alone as a heading.
    public var title: String {
        switch self {
        case .hollowOak: return "Hollow Oak"
        case .windfall: return "Fallen Beech"
        case .willowBough: return "Willow Bough"
        case .bankBurrow: return "Bank Burrow"
        case .oldSett: return "Old Sett"
        case .barnRoof: return "Barn Roof"
        case .beeBox: return "Bee Box"
        case .churchWall: return "Church Wall"
        case .chimney: return "Cold Chimney"
        case .outcrop: return "Rock Face"
        case .rockCleft: return "Rock Cleft"
        case .dryMound: return "Dry Mound"
        case .hollowTrunk: return "Hollow Trunk"
        case .windfallen: return "Fallen Trunk"
        }
    }
}

public extension Biome {

    /// How often a parish of this ground has a cavity a colony could use.
    ///
    /// A wood is full of them and a meadow is mostly grass. The numbers are
    /// set so that the seven parishes a colony starts out knowing hold three
    /// or four sites between them: enough that following a swarm is a choice,
    /// few enough that sending scouts buys something a swarm can use.
    var siteChance: Double {
        switch self {
        case .woodland: return 0.80
        case .village: return 0.75
        case .hedgerow: return 0.60
        case .riverbank: return 0.55
        case .farmland: return 0.50
        case .heath: return 0.50
        case .meadow: return 0.45
        // Trees with holes in them, or rock, or neither.
        case .rainforest: return 0.80
        case .taiga: return 0.75
        case .bush: return 0.70
        case .savanna: return 0.60
        case .garrigue: return 0.55
        case .prairie: return 0.40
        case .desert: return 0.40
        }
    }

    /// What a cavity on this ground can be, each repeated by how likely it is.
    ///
    /// An expanded list for the reason `WorldGenerator.weightedSpecies` is
    /// one: the choice is then a modulo of a hash, which is exact integer
    /// arithmetic, and a reader can see the weighting rather than trust it.
    ///
    /// The cave is not in `WORLD.md`'s table and is here anyway, rarely, on
    /// the heath: it is one of the ten sites, and a kind of nest the world can
    /// never offer is a row of the site table nobody will see again.
    var siteFeatures: [SiteFeature] {
        switch self {
        case .meadow:
            return [.oldSett, .oldSett, .windfall]
        case .hedgerow:
            return [.hollowOak, .hollowOak, .windfall]
        case .woodland:
            return [.hollowOak, .hollowOak, .hollowOak, .windfall, .oldSett]
        case .riverbank:
            return [.windfall, .windfall, .willowBough, .bankBurrow]
        case .farmland:
            return [.barnRoof, .barnRoof, .beeBox]
        case .village:
            return [.churchWall, .churchWall, .chimney, .chimney, .beeBox]
        case .heath:
            return [.outcrop, .outcrop, .bankBurrow, .dryMound, .rockCleft]
        case .prairie:
            return [.oldSett, .bankBurrow, .hollowTrunk, .beeBox]
        case .garrigue:
            return [.rockCleft, .rockCleft, .outcrop, .hollowTrunk]
        case .savanna:
            // A dead termite mound is where a wild colony in Africa is as
            // likely to be as anywhere, which is why the site type exists.
            return [.dryMound, .dryMound, .hollowTrunk, .rockCleft]
        case .taiga:
            return [.hollowTrunk, .hollowTrunk, .windfallen, .outcrop]
        case .desert:
            return [.rockCleft, .rockCleft, .outcrop, .dryMound]
        case .rainforest:
            return [.hollowTrunk, .hollowTrunk, .hollowTrunk, .windfallen]
        case .bush:
            return [.hollowTrunk, .hollowTrunk, .windfallen, .outcrop]
        }
    }
}

/// A cavity in a parish, as the generator describes it.
public struct Site: Codable, Equatable, Sendable, Identifiable {

    /// The parish it is in. The cavity is at the parish's centre cell.
    public let chunk: ChunkCoordinate
    public let feature: SiteFeature

    public init(chunk: ChunkCoordinate, feature: SiteFeature) {
        self.chunk = chunk
        self.feature = feature
    }

    public var id: ChunkCoordinate { chunk }
    public var type: HiveLocationType { feature.siteType }

    /// Where it stands, measured from the nest like everything else.
    public var cell: HexCoordinate { chunk.centre }
    public var distanceMetres: Double { cell.metresFromOrigin }
}

extension WorldGenerator {

    /// Salts for the site draws, apart from the fields' and the hedges', so
    /// that retuning a biome boundary or the density of wild forage moves
    /// nobody's oak.
    private enum SiteSalt: UInt64 {
        case presence = 31
        case feature = 32
    }

    /// The cavity in a parish, if it has one. Pure, and the same every call.
    public func site(in chunk: ChunkCoordinate) -> Site? {
        let biome = self.biome(at: chunk)
        let place = absolute(chunk)

        let presence = Self.unit(
            seed: seed, salt: SiteSalt.presence.rawValue, q: place.q, r: place.r
        )
        guard presence < biome.siteChance else { return nil }

        let features = biome.siteFeatures
        guard !features.isEmpty else { return nil }
        let index = Self.index(
            seed: seed, salt: SiteSalt.feature.rawValue, coordinate: place, count: features.count
        )
        return Site(chunk: chunk, feature: features[index])
    }
}
