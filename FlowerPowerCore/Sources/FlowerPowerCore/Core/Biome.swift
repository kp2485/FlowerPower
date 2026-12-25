//
//  Biome.swift
//  FlowerPowerCore
//
//  The kinds of country the world is made of: seven the map is generated
//  from, and seven more that arrive with a photograph.
//
//  They come from the field guide rather than the other way round. The thirty
//  species in `FlowerCatalogue` already say where they grow — "in every mown
//  lawn", "in stands along riverbanks", "colouring whole moors from August" —
//  so the table below is the catalogue sorted by habitat rather than a set of
//  places invented and then stocked.
//
//  Phase 1 uses the biome only for a name and a colour on the map. The species
//  lists are here already because Phase 2 needs them to place wild patches,
//  and because writing them down now is what makes `BiomeTests` able to assert
//  that every identifier in them resolves — a typo in a list nobody reads yet
//  is a typo that surfaces months later as an empty hedgerow.
//

/// A stretch of country, as the generator classifies it.
public enum Biome: String, Codable, CaseIterable, Sendable, Comparable {

    case meadow
    case hedgerow
    case woodland
    case riverbank
    case farmland
    case village
    case heath

    // Far country. The generator never makes these on its own: each arrives
    // when the player photographs something that grows there — see
    // `homeGround(of:)` and `Terrain.transplants`. Added after the seven so
    // that nothing already ordered by `<` moves.
    case prairie
    case garrigue
    case savanna
    case taiga
    case desert
    case rainforest
    case bush

    /// The seven the generator draws a map from. English lowland, all of it.
    public static let native: [Biome] = [
        .meadow, .hedgerow, .woodland, .riverbank, .farmland, .village, .heath
    ]

    /// Whether this ground only ever arrives with a photograph.
    public var isFarCountry: Bool { !Self.native.contains(self) }

    /// The ground at home whose measured fates a far ground borrows.
    ///
    /// `WildColonyFates` is a table `beesim --fates` measures by playing
    /// hundreds of colonies on each ground, and it has been taken for the
    /// seven at home only. Until the far country is measured too, a colony
    /// on the map there lives and dies as one does on the nearest thing to
    /// it. Itself, for the seven.
    public var fateAnalogue: Biome {
        switch self {
        case .meadow, .hedgerow, .woodland, .riverbank, .farmland, .village, .heath:
            return self
        case .prairie: return .meadow
        case .garrigue, .savanna, .desert: return .heath
        case .taiga, .rainforest, .bush: return .woodland
        }
    }

    /// `CaseIterable` order, so anything that needs a deterministic sequence
    /// of biomes can sort rather than iterate a dictionary.
    public static func < (lhs: Biome, rhs: Biome) -> Bool {
        guard let left = allCases.firstIndex(of: lhs),
              let right = allCases.firstIndex(of: rhs)
        else { return false }
        return left < right
    }

    public var displayName: String {
        switch self {
        case .meadow: return "Meadow"
        case .hedgerow: return "Hedgerow"
        case .woodland: return "Woodland"
        case .riverbank: return "Riverbank"
        case .farmland: return "Farmland"
        case .village: return "Village"
        case .heath: return "Heath"
        case .prairie: return "Prairie"
        case .garrigue: return "Garrigue"
        case .savanna: return "Savanna"
        case .taiga: return "Taiga"
        case .desert: return "Desert"
        case .rainforest: return "Rainforest"
        case .bush: return "Bush"
        }
    }

    /// Where in the world it is, for the far country, in a word or two.
    /// Nil for the seven at home, which are where the game has always been.
    public var whereabouts: String? {
        switch self {
        case .meadow, .hedgerow, .woodland, .riverbank, .farmland, .village, .heath:
            return nil
        case .prairie: return "North America"
        case .garrigue: return "the Mediterranean"
        case .savanna: return "southern Africa"
        case .taiga: return "the northern forest"
        case .desert: return "the Sonoran desert"
        case .rainforest: return "the tropics"
        case .bush: return "Australia"
        }
    }

    /// What the ground is like, in a sentence a player can read the year off.
    ///
    /// Written to the pattern `HiveLocationType.summary` set: what it is, and
    /// then the one thing about it that decides how a colony fares there. An
    /// exhaustive switch over an engine type, so adding a biome fails to build
    /// rather than quietly leaving a map label empty.
    public var summary: String {
        switch self {
        case .meadow:
            return "Clover, dandelion and thistle in grass. Something out from "
                + "spring to autumn, never a flow and never nothing."
        case .hedgerow:
            return "Hawthorn, bramble and ivy along the field margins. A spring "
                + "flow, bramble all summer, and the last forage of the year."
        case .woodland:
            return "Bluebells the bees can barely reach and foxgloves they "
                + "cannot. Safe, shaded and hungry until the ivy comes."
        case .riverbank:
            return "Willow on the damp ground and balsam in stands along the "
                + "water. The first flow of the year, and the last big one."
        case .farmland:
            return "Rape and sunflowers by the field. One enormous fortnight of "
                + "yellow, and very little on either side of it."
        case .village:
            return "Gardens, churchyard and street limes. The only ground in "
                + "the game with something in flower all winter."
        case .heath:
            return "Heather and bugloss on acid, peaty ground. Nearly nothing "
                + "until August, and then the richest flow there is."
        case .prairie:
            return "Coneflower, goldenrod and sunflowers in tall grass. Little "
                + "before midsummer, then gold until the frost."
        case .garrigue:
            return "Lavender, rosemary and thyme on dry limestone. Rosemary in "
                + "a mild winter and thyme through the heat."
        case .savanna:
            return "Thorn trees and aloes in dry grass. The thorns flower after "
                + "rain and the aloes in winter, with a hungry autumn between."
        case .taiga:
            return "Fireweed on the burns and willow along the creeks. Nothing "
                + "until the thaw, then a few weeks as rich as anywhere."
        case .desert:
            return "Mesquite along the washes and prickly pear on the flats. A "
                + "short spring of plenty and a long dry year around it."
        case .rainforest:
            return "Palms in flower every month and coffee for three white days "
                + "after rain. Never a dearth and never a great flow."
        case .bush:
            return "Gums and banksias on poor sand. The gums give honey by the "
                + "canopy-load and pollen a colony cannot live on alone."
        }
    }

    /// Catalogue identifiers of what grows here, in a fixed order.
    ///
    /// Taken from the field notes: each species is listed under the ground its
    /// note describes. A few appear twice on purpose — hawthorn and ivy grow
    /// in a hedge and on a woodland ride, meadowsweet on a damp meadow and a
    /// ditch side — because that is true, and because a biome that shares
    /// nothing with its neighbours makes the map a set of islands rather than
    /// a country.
    ///
    /// Identifiers rather than `FlowerSpecies` values so this stays a plain
    /// table: `FlowerCatalogue.species(withID:)` resolves them, and
    /// `BiomeTests` checks that every one of them does.
    public var species: [String] {
        switch self {
        case .meadow:
            return ["white_clover", "dandelion", "thistle", "meadowsweet"]
        case .hedgerow:
            return ["hawthorn", "bramble", "borage", "phacelia", "poppy", "ivy"]
        case .woodland:
            return ["bluebell", "foxglove", "hawthorn", "ivy"]
        case .riverbank:
            return ["willow", "balsam", "meadowsweet"]
        case .farmland:
            return ["oilseed_rape", "sunflower", "phacelia", "poppy"]
        case .village:
            return [
                "crocus", "lavender", "echinacea", "aster", "sedum", "rosemary",
                "winter_heather", "mahonia", "lime", "apple", "cherry"
            ]
        case .heath:
            return ["heather", "goldenrod", "vipers_bugloss"]
        // The far country. Catalogue species where they are natives of it —
        // coneflower, goldenrod, the Michaelmas daisy and the sunflower are
        // all prairie plants, however long they have stood in English
        // borders — and `FarFlora` for the rest.
        case .prairie:
            return ["echinacea", "goldenrod", "aster", "sunflower"]
        case .garrigue:
            return ["lavender", "rosemary", "thyme", "borage", "vipers_bugloss", "thistle"]
        case .savanna:
            return ["acacia", "aloe"]
        case .taiga:
            return ["fireweed", "willow", "bramble", "heather"]
        case .desert:
            return ["mesquite", "prickly_pear", "phacelia"]
        case .rainforest:
            return ["coconut_palm", "coffee"]
        case .bush:
            return ["eucalyptus", "banksia"]
        }
    }

    /// The species themselves, resolved through the catalogue.
    ///
    /// Anything that fails to resolve is dropped rather than crashing, for the
    /// same reason `ChunkCoordinate.containing` does not trap: a missing
    /// flower is a thinner hedge, and a trap is somebody's phone closing.
    public var flowers: [FlowerSpecies] {
        species.compactMap(FlowerCatalogue.species(withID:))
    }

    // MARK: - How much grows there

    /// Wild patches the generator places in one 37-cell chunk of this ground.
    ///
    /// Sparse on purpose. Most of a chunk is grass, canopy or crop with
    /// nothing a bee can work; four to six stands in a parish is what a
    /// hedgerow, a strip of headland and a corner of nettles actually amounts
    /// to. The numbers differ by how much of the ground is workable rather
    /// than by how good it is — a wood is mostly closed canopy, a village is
    /// gardens all the way through — and how *rich* each stand is belongs to
    /// `wildAbundance` below, so the two levers stay separable when they are
    /// swept.
    public var wildPatchCount: Int {
        switch self {
        case .meadow: return 6
        case .hedgerow: return 5
        case .woodland: return 4
        case .riverbank: return 5
        case .farmland: return 4
        case .village: return 6
        case .heath: return 4
        case .prairie: return 6
        case .garrigue: return 5
        case .savanna: return 4
        case .taiga: return 4
        case .desert: return 4
        case .rainforest: return 5
        case .bush: return 5
        }
    }

    /// How big a wild stand of this ground runs, against the world's
    /// `SimulationConfig.wildPatchYield`.
    ///
    /// A field of rape is one stand and it is enormous; a bluebell carpet is
    /// one stand the bees can barely reach into. This is the per-biome base
    /// `WORLD.md` section 5 asks for, and it is deliberately the smaller of
    /// the two levers: the shape of a biome's year comes from its species'
    /// bloom calendars, not from this.
    public var wildAbundance: Double {
        switch self {
        case .meadow: return 1.0
        case .hedgerow: return 1.0
        case .woodland: return 0.8
        case .riverbank: return 1.0
        case .farmland: return 1.4
        case .village: return 0.9
        case .heath: return 1.3
        // A burn of fireweed or a stand of gums in flower is one enormous
        // patch; a desert wash is thin however good the mesquite is.
        case .prairie: return 1.1
        case .garrigue: return 0.9
        case .savanna: return 1.0
        case .taiga: return 1.3
        case .desert: return 0.8
        case .rainforest: return 0.8
        case .bush: return 1.4
        }
    }

    // MARK: - Who hunts there, and what is going round

    /// What a predator's daily chance is multiplied by on this ground.
    ///
    /// **Zero for an animal that does not live there.** Until 2026-12-24 every
    /// animal not named for a ground was 0.6 on it, which put bears on English
    /// moors, raccoons in churchyards and a honey badger in every wood: the
    /// roster is from four continents and the map was one county. Now each
    /// ground lists who hunts on it, and an animal with a range
    /// (`Predator.isCosmopolitan` false) that is not on the list is not there
    /// at all. The seven grounds at home keep only what lives in lowland
    /// Britain; the far country is where the rest of the roster belongs.
    ///
    /// An animal found everywhere bees are — wasps, ants, wax moths, mice,
    /// robbers, people — is `elsewhere` on ground that does not name it,
    /// below one as before: a churchyard has ants, it is just not ant country.
    ///
    /// Written as nested switches rather than a dictionary for the reason the
    /// whole engine avoids them: a `Dictionary` is iterated in `Hasher` order,
    /// and while this one is only ever looked up, a table nobody can
    /// accidentally iterate is a table that cannot go wrong.
    public func predatorMultiplier(for predator: Predator) -> Double {
        if let named = namedMultiplier(for: predator) { return named }
        return predator.isCosmopolitan ? 0.6 : 0
    }

    /// The ground's own table: who it is known for, and how much.
    private func namedMultiplier(for predator: Predator) -> Double? {
        switch self {
        case .meadow:
            switch predator {
            case .toad: return 1.7
            case .ant: return 1.6
            case .crabSpider: return 1.9
            default: return nil
            }
        case .hedgerow:
            switch predator {
            case .wasp: return 1.7
            case .hornet: return 1.8
            case .mouse: return 1.6
            case .shrike: return 1.9
            default: return nil
            }
        case .woodland:
            switch predator {
            case .woodpecker: return 2.0
            case .honeyBuzzard: return 1.9
            case .mouse: return 1.7
            case .waxMoth: return 1.6
            case .hornet: return 1.2
            default: return nil
            }
        case .riverbank:
            switch predator {
            case .toad: return 1.9
            case .dragonfly: return 1.9
            case .mouse: return 1.6
            default: return nil
            }
        case .farmland:
            switch predator {
            // The farmer, as the `human` catastrophe: a chunk of arable is
            // where a hive is sprayed, mown round or simply moved.
            case .human: return 1.8
            case .robberBee: return 1.9
            case .ant: return 1.5
            default: return nil
            }
        case .village:
            switch predator {
            case .wasp: return 2.0
            case .human: return 1.5
            // Other people's bees, and the green woodpecker on the church
            // wall in a hard winter.
            case .robberBee: return 1.4
            case .woodpecker: return 1.0
            default: return nil
            }
        case .heath:
            switch predator {
            case .shrike: return 1.7
            // The heather crab spider is the one that sits in the bells.
            case .crabSpider: return 1.7
            case .dragonfly: return 1.5
            case .ant: return 1.5
            default: return nil
            }

        // MARK: The far country

        case .prairie:
            switch predator {
            // The skunk scratches at the entrance after dark and eats what
            // comes out to see: the textbook pest of an American apiary.
            case .skunk: return 2.0
            case .raccoon: return 1.8
            case .opossum: return 1.6
            case .bear: return 1.0
            case .prayingMantis: return 1.5
            case .hiveBeetle: return 1.4
            default: return nil
            }
        case .garrigue:
            switch predator {
            case .beeEater: return 2.0
            case .prayingMantis: return 1.8
            case .hornet: return 1.8
            case .shrike: return 1.5
            case .crabSpider: return 1.4
            case .ant: return 1.4
            default: return nil
            }
        case .savanna:
            switch predator {
            // Where the honey badger actually lives, and the small hive
            // beetle, and people who have taken honey from wild nests for as
            // long as there have been people.
            case .badger: return 2.0
            case .hiveBeetle: return 2.0
            case .beeEater: return 1.8
            case .ant: return 1.8
            case .human: return 1.6
            default: return nil
            }
        case .taiga:
            switch predator {
            case .bear: return 2.0
            case .woodpecker: return 1.8
            case .mouse: return 1.7
            case .honeyBuzzard: return 1.2
            default: return nil
            }
        case .desert:
            switch predator {
            case .ant: return 1.9
            case .toad: return 1.5
            case .skunk: return 1.3
            case .prayingMantis: return 1.4
            case .crabSpider: return 1.3
            default: return nil
            }
        case .rainforest:
            switch predator {
            // Army ants take a nest in a night, and wax moth breeds all year
            // where there is no winter to stop it.
            case .ant: return 2.0
            case .waxMoth: return 1.9
            case .hiveBeetle: return 1.7
            case .hornet: return 1.7
            case .toad: return 1.6
            default: return nil
            }
        case .bush:
            switch predator {
            // The rainbow bee-eater, the cane toad under the entrance at
            // night, and the hive beetle that came in 2002.
            case .beeEater: return 1.8
            case .toad: return 1.9
            case .hiveBeetle: return 1.6
            case .ant: return 1.6
            default: return nil
            }
        }
    }

    /// Who hunts on this ground, most characteristic first: everything the
    /// table names, in the order of its multiplier and then of the roster.
    public var hunters: [Predator] {
        Predator.allCases
            .compactMap { predator in namedMultiplier(for: predator).map { (predator, $0) } }
            .enumerated()
            .sorted { $0.element.1 != $1.element.1 ? $0.element.1 > $1.element.1 : $0.offset < $1.offset }
            .map(\.element.0)
    }

    /// What a pathogen's daily arrival chance is multiplied by on this ground.
    ///
    /// Three claims and no more. **Nosema** is a wet-ground disease: its
    /// spores persist in damp and a cluster that cannot fly to void itself
    /// carries it, so a riverbank is the worst place for it and a dry heath
    /// the best. **Chalkbrood** is a fungus of a damp, cool, shaded nest,
    /// which is a wood. **Varroa is neutral everywhere**, because it arrives
    /// on bees rather than out of the ground, and pretending the moor has
    /// fewer mites would be inventing an effect to fill a row of the table.
    /// Foulbrood leans on where other people's bees are.
    public func pathogenMultiplier(for pathogen: Pathogen) -> Double {
        switch pathogen {
        case .varroa, .deformedWingVirus:
            return 1.0

        case .nosema:
            switch self {
            case .riverbank: return 1.8
            case .meadow: return 1.2
            case .woodland: return 1.1
            case .village: return 1.0
            case .hedgerow: return 0.9
            case .farmland: return 0.9
            case .heath: return 0.7
            // Wet and warm is nosema's ground; dry is not.
            case .rainforest: return 1.6
            case .taiga: return 1.2
            case .prairie: return 1.0
            case .bush: return 0.9
            case .savanna: return 0.8
            case .garrigue: return 0.7
            case .desert: return 0.6
            }

        case .chalkbrood:
            switch self {
            case .woodland: return 1.8
            case .riverbank: return 1.4
            case .hedgerow: return 1.0
            case .meadow: return 0.9
            case .village: return 0.9
            case .farmland: return 0.8
            case .heath: return 0.7
            case .rainforest: return 1.6
            case .taiga: return 1.5
            case .prairie: return 1.0
            case .bush: return 0.9
            case .savanna: return 0.7
            case .garrigue: return 0.7
            case .desert: return 0.6
            }

        case .americanFoulbrood:
            // It travels in robbed honey and on secondhand comb, so it is a
            // disease of places with other colonies in them.
            switch self {
            case .farmland: return 1.5
            case .village: return 1.3
            case .hedgerow: return 1.0
            case .meadow: return 1.0
            case .riverbank: return 0.9
            case .woodland: return 0.8
            case .heath: return 0.8
            // Where bees are kept in number, and where they are not.
            case .prairie: return 1.3
            case .bush: return 1.2
            case .garrigue: return 1.1
            case .savanna: return 0.9
            case .rainforest: return 0.9
            case .desert: return 0.8
            case .taiga: return 0.7
            }
        }
    }
}

// MARK: - Turning a table down

extension SimulationConfig {

    /// Scales a biome multiplier's *deviation* from one, so the whole biome
    /// effect can be turned off with a single number.
    ///
    /// `biomeThreatScale = 0` gives 1.0 for everything, which is the engine
    /// exactly as it was before biomes touched it — the row every measurement
    /// of the tables is taken against. `1` is the table as written, and
    /// anything above it widens the spread between biomes without anybody
    /// having to edit fourteen numbers by hand.
    public func scaled(_ multiplier: Double) -> Double {
        max(0, 1 + (multiplier - 1) * biomeThreatScale)
    }
}
