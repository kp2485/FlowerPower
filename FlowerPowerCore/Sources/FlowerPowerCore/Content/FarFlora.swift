//
//  FarFlora.swift
//  FlowerPowerCore
//
//  What grows on the ground the catalogue never went to.
//
//  The thirty species in `FlowerCatalogue.all` are a temperate, largely
//  British list, because that is where the field notes were made. The world
//  has other country in it since 2026-12-24 — prairie, garrigue, savanna,
//  taiga, desert, rainforest and eucalypt bush — and each needs something for
//  a bee to work. These ten are the plants a beekeeper in each of those places
//  would name first.
//
//  They are **wild only**. None is in `all`, so none appears in the field
//  guide, counts toward the collection or is suggested by the bloom prompt: a
//  player in Kent is not told the aloes are out. `species(withID:)` resolves
//  them, which is all a wild stand needs. A photograph of one of them is
//  placed by its taxon like any other plant outside the catalogue, and brings
//  its home ground with it — see `Biome.homeGround(of:)`.
//
//  Traits are typical values on the catalogue's own scale, set against the
//  species already there (fireweed beside lime, aloe's protein above
//  everything). They are from the honey-plant literature as remembered and
//  have not been checked figure by figure against a source; the ordering
//  between them is the part to trust.
//

import Foundation

public extension FlowerCatalogue {

    /// The staple of Mediterranean hill honey. Small flowers a honey bee
    /// reaches easily, strong nectar, little pollen.
    static let thyme = FlowerSpecies(
        id: "thyme", commonName: "Wild Thyme",
        taxon: Taxon(family: .lamiaceae, genus: "Thymus", specificEpithet: "vulgaris"),
        rarity: .common,
        bloomSeasons: [.summer],
        traits: FloralTraits(
            corollaDepthMillimetres: 4, nectarSugarConcentration: 0.42,
            nectarVolume: 1.2, pollenProteinFraction: 0.2,
            pollenAminoAcidCompleteness: 0.9, pollenAbundance: 0.5
        )
    )

    /// Sweet thorn. Yellow puffballs that are mostly stamen: a pollen tree
    /// first, with good protein, flowering after rain.
    static let acacia = FlowerSpecies(
        id: "acacia", commonName: "Sweet Thorn",
        taxon: Taxon(family: .fabaceae, genus: "Vachellia", specificEpithet: "karroo"),
        rarity: .common,
        bloomSeasons: [.spring, .summer],
        traits: FloralTraits(
            corollaDepthMillimetres: 1, nectarSugarConcentration: 0.3,
            nectarVolume: 1.0, pollenProteinFraction: 0.24,
            pollenAminoAcidCompleteness: 0.9, pollenAbundance: 1.8
        )
    )

    /// Flowers in the dry winter, when nothing else on the veld does.
    /// Dilute nectar in quantity and some of the richest pollen there is;
    /// beekeepers move hives to the aloe fields to build colonies on it.
    static let aloe = FlowerSpecies(
        id: "aloe", commonName: "Aloe",
        taxon: Taxon(family: BotanicalFamily("asphodelaceae"), genus: "Aloe", specificEpithet: "greatheadii"),
        rarity: .uncommon,
        bloomSeasons: [.winter], isKeystone: true,
        traits: FloralTraits(
            corollaDepthMillimetres: 8, nectarSugarConcentration: 0.2,
            nectarVolume: 2.4, pollenProteinFraction: 0.3,
            pollenAminoAcidCompleteness: 0.95, pollenAbundance: 1.8
        )
    )

    /// First onto burnt ground, in stands that colour a hillside. A few
    /// weeks in high summer that make the northern forest's whole crop.
    static let fireweed = FlowerSpecies(
        id: "fireweed", commonName: "Fireweed",
        taxon: Taxon(family: BotanicalFamily("onagraceae"), genus: "Chamaenerion", specificEpithet: "angustifolium"),
        rarity: .common,
        bloomSeasons: [.summer], isKeystone: true,
        traits: FloralTraits(
            corollaDepthMillimetres: 2, nectarSugarConcentration: 0.35,
            nectarVolume: 2.2, pollenProteinFraction: 0.2,
            pollenAminoAcidCompleteness: 0.85, pollenAbundance: 1.0
        )
    )

    /// The desert's honey tree, flowering along the washes on water nobody
    /// can see.
    static let mesquite = FlowerSpecies(
        id: "mesquite", commonName: "Mesquite",
        taxon: Taxon(family: .fabaceae, genus: "Prosopis", specificEpithet: "glandulosa"),
        rarity: .common,
        bloomSeasons: [.spring, .summer], isKeystone: true,
        traits: FloralTraits(
            corollaDepthMillimetres: 2, nectarSugarConcentration: 0.4,
            nectarVolume: 1.6, pollenProteinFraction: 0.26,
            pollenAminoAcidCompleteness: 0.9, pollenAbundance: 1.3
        )
    )

    /// An open bowl of stamens that close on a bee when she touches them.
    /// Pollen in quantity, and not very good pollen.
    static let pricklyPear = FlowerSpecies(
        id: "prickly_pear", commonName: "Prickly Pear",
        taxon: Taxon(family: BotanicalFamily("cactaceae"), genus: "Opuntia", specificEpithet: "engelmannii"),
        rarity: .common,
        bloomSeasons: [.spring, .summer],
        traits: FloralTraits(
            corollaDepthMillimetres: 3, nectarSugarConcentration: 0.28,
            nectarVolume: 1.2, pollenProteinFraction: 0.16,
            pollenAminoAcidCompleteness: 0.75, pollenAbundance: 2.0
        )
    )

    /// Open cups of nectar by the canopy-load, when the trees flower at all.
    /// The pollen is short of one amino acid, and a colony reared on gum
    /// alone runs down however much honey it has.
    static let eucalyptus = FlowerSpecies(
        id: "eucalyptus", commonName: "Gum Blossom",
        taxon: Taxon(family: BotanicalFamily("myrtaceae"), genus: "Eucalyptus", specificEpithet: "camaldulensis"),
        rarity: .common,
        bloomSeasons: [.summer, .winter],
        traits: FloralTraits(
            corollaDepthMillimetres: 1, nectarSugarConcentration: 0.3,
            nectarVolume: 2.4, pollenProteinFraction: 0.22,
            pollenAminoAcidCompleteness: 0.75, pollenAbundance: 1.4
        )
    )

    /// Cones of hundreds of flowers through the cool months, dripping dilute
    /// nectar, with pollen as good as the gum's is poor.
    static let banksia = FlowerSpecies(
        id: "banksia", commonName: "Banksia",
        taxon: Taxon(family: BotanicalFamily("proteaceae"), genus: "Banksia", specificEpithet: "integrifolia"),
        rarity: .uncommon,
        bloomSeasons: [.autumn, .winter], isKeystone: true,
        traits: FloralTraits(
            corollaDepthMillimetres: 6, nectarSugarConcentration: 0.25,
            nectarVolume: 2.2, pollenProteinFraction: 0.3,
            pollenAminoAcidCompleteness: 0.9, pollenAbundance: 1.2
        )
    )

    /// The whole hillside white for three days after rain, and then nothing.
    static let coffee = FlowerSpecies(
        id: "coffee", commonName: "Coffee Blossom",
        taxon: Taxon(family: BotanicalFamily("rubiaceae"), genus: "Coffea", specificEpithet: "arabica"),
        rarity: .uncommon,
        bloomSeasons: [.spring],
        traits: FloralTraits(
            corollaDepthMillimetres: 8, nectarSugarConcentration: 0.35,
            nectarVolume: 1.4, pollenProteinFraction: 0.2,
            pollenAminoAcidCompleteness: 0.85, pollenAbundance: 0.9
        )
    )

    /// In flower every month of the year, a little at a time: the reason a
    /// colony in the tropics never quite starves and never quite booms.
    static let coconutPalm = FlowerSpecies(
        id: "coconut_palm", commonName: "Coconut Palm",
        taxon: Taxon(family: BotanicalFamily("arecaceae"), genus: "Cocos", specificEpithet: "nucifera"),
        rarity: .common,
        bloomSeasons: [.spring, .summer, .autumn, .winter], isKeystone: true,
        traits: FloralTraits(
            corollaDepthMillimetres: 0.5, nectarSugarConcentration: 0.3,
            nectarVolume: 0.8, pollenProteinFraction: 0.2,
            pollenAminoAcidCompleteness: 0.85, pollenAbundance: 1.8
        )
    )

    /// Wild only: resolved by `species(withID:)`, in no list a player sees.
    static let farFlora: [FlowerSpecies] = [
        thyme, acacia, aloe, fireweed, mesquite, pricklyPear,
        eucalyptus, banksia, coffee, coconutPalm
    ]
}
