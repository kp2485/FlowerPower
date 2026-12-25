//
//  HomeGround.swift
//  FlowerPowerCore
//
//  Where a plant is from.
//
//  A photograph is planted in the garden beside the nest, wherever it was
//  taken and whatever it is of. Since 2026-12-24 it also says something about
//  the country: every plant has ground it belongs on, and the first
//  photograph of something from ground the map does not have yet adds a
//  stretch of that ground to the map — with what grows wild on it, and what
//  hunts there. A coneflower in a border in Kent is a prairie plant, and the
//  prairie it brings has skunks in it.
//
//  Three tables, tried in order of how much is known about the plant: the
//  species, when the game has it; its genus; its family. A plant placed only
//  to a family that grows everywhere — a daisy, a pea — brings nothing,
//  because "Asteraceae" is not from anywhere.
//
//  The assignments are where a plant is *native*, not where it is grown.
//  Lavender is in half the gardens in England and is a plant of dry
//  Mediterranean hills. Where a genus spans continents it goes to the ground
//  the player is likeliest to mean by it, and the lists are short on purpose:
//  a wrong home is worse than none.
//

import Foundation

public extension Biome {

    /// The ground a species belongs on, or nil if nothing is known.
    static func homeGround(of species: FlowerSpecies) -> Biome? {
        if let known = speciesHome[species.id] { return known }

        // Anything else the catalogue lists grows on one of the seven at
        // home, and the first that names it is where its field note put it.
        if FlowerCatalogue.species(withID: species.id) != nil,
           let listed = native.first(where: { $0.species.contains(species.id) }) {
            return listed
        }

        return homeGround(of: species.taxon)
    }

    /// The ground a plant placed only by its taxon belongs on.
    static func homeGround(of taxon: Taxon) -> Biome? {
        if let genus = taxon.genus?.lowercased(), let known = genusHome[genus] {
            return known
        }
        return familyHome[taxon.family.rawValue]
    }

    /// Species whose home is not where the catalogue's field notes found
    /// them growing, and the far flora.
    private static let speciesHome: [String: Biome] = [
        // Four of the catalogue's thirty are prairie natives.
        "echinacea": .prairie, "goldenrod": .prairie, "aster": .prairie, "sunflower": .prairie,
        // And three are from dry Mediterranean hills.
        "lavender": .garrigue, "rosemary": .garrigue, "borage": .garrigue,
        // Phacelia is a plant of the Californian and Sonoran dry country,
        // however much of it is sown on English headlands.
        "phacelia": .desert,

        "thyme": .garrigue,
        "acacia": .savanna, "aloe": .savanna,
        "fireweed": .taiga,
        "mesquite": .desert, "prickly_pear": .desert,
        "eucalyptus": .bush, "banksia": .bush,
        "coffee": .rainforest, "coconut_palm": .rainforest
    ]

    private static let genusHome: [String: Biome] = {
        var table: [String: Biome] = [:]
        func add(_ biome: Biome, _ genera: [String]) {
            for genus in genera { table[genus] = biome }
        }
        add(.prairie, [
            "echinacea", "solidago", "helianthus", "symphyotrichum", "rudbeckia", "liatris",
            "monarda", "asclepias", "ratibida", "silphium", "baptisia", "dalea",
            "coreopsis", "gaillardia"
        ])
        add(.garrigue, [
            "lavandula", "thymus", "cistus", "rosmarinus", "origanum", "olea", "citrus",
            "helichrysum", "myrtus", "nerium", "santolina", "satureja", "borago"
        ])
        add(.savanna, [
            "vachellia", "senegalia", "aloe", "adansonia", "combretum", "sclerocarya",
            "protea", "leucospermum", "strelitzia", "kniphofia", "gazania", "agapanthus",
            // The Cape's garden exports. Fynbos and karoo are not savanna,
            // and "southern Africa" is as near as seven grounds come.
            "lampranthus", "carpobrotus", "delosperma", "mesembryanthemum", "drosanthemum",
            "pelargonium", "osteospermum", "dimorphotheca", "arctotis", "zantedeschia",
            "clivia", "crocosmia", "freesia", "gerbera"
        ])
        add(.taiga, ["chamaenerion", "epilobium", "vaccinium", "linnaea", "rhododendron"])
        add(.desert, [
            "opuntia", "prosopis", "carnegiea", "cylindropuntia", "echinocereus",
            "ferocactus", "mammillaria", "agave", "yucca", "larrea", "fouquieria",
            "encelia", "parkinsonia", "phacelia"
        ])
        add(.rainforest, [
            "coffea", "cocos", "heliconia", "plumeria", "bougainvillea", "musa",
            "anthurium", "passiflora", "theobroma", "mangifera", "persea", "carica", "ixora"
        ])
        add(.bush, [
            "eucalyptus", "corymbia", "banksia", "grevillea", "callistemon", "melaleuca",
            "acacia", "leptospermum", "hakea", "anigozanthos", "telopea"
        ])
        // At home.
        add(.heath, ["calluna", "erica", "ulex"])
        add(.riverbank, ["salix", "impatiens", "iris", "caltha"])
        add(.woodland, ["hyacinthoides", "digitalis", "anemone", "allium"])
        add(.meadow, ["trifolium", "taraxacum", "cirsium", "filipendula", "ranunculus"])
        add(.hedgerow, ["crataegus", "rubus", "hedera", "rosa", "prunus"])
        add(.farmland, ["brassica", "papaver"])
        return table
    }()

    /// Families that are from somewhere. Most are not.
    private static let familyHome: [String: Biome] = [
        "cactaceae": .desert,
        "proteaceae": .bush,
        "myrtaceae": .bush,
        "asphodelaceae": .savanna,
        // Ice plants: nearly all of the family is southern African.
        "aizoaceae": .savanna,
        "orchidaceae": .rainforest,
        "zingiberaceae": .rainforest,
        "arecaceae": .rainforest,
        "araceae": .rainforest,
        "passifloraceae": .rainforest,
        "bromeliaceae": .rainforest,
        "heliconiaceae": .rainforest,
        "musaceae": .rainforest,
        "cistaceae": .garrigue,
        "ericaceae": .heath,
        "salicaceae": .riverbank,
        "nymphaeaceae": .riverbank,
        "nelumbonaceae": .riverbank,
        "fagaceae": .woodland,
        "betulaceae": .woodland,
        "poaceae": .meadow
    ]
}
