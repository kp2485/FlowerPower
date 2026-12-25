//
//  WildlifeReading.swift
//  FlowerPowerCore
//
//  Who hunts where, in a line.
//

import Foundation

public extension Predator {

    /// The animal as it is read in the middle of a sentence: "hornet",
    /// "wax moths", and "people" where the roster says "Human".
    var nameInASentence: String {
        self == .human ? "people" : displayName.lowercased()
    }
}

public extension Biome {

    /// "skunk, raccoon, opossum and praying mantis": the animals this
    /// ground is known for, most characteristic first; at most `limit`. In
    /// lower case, since it is read after "Hunting here:".
    func huntersList(limit: Int = 5) -> String {
        Wording.list(hunters.prefix(limit).map(\.nameInASentence))
    }

    /// The same as a sentence, or nil for ground with nothing of its own.
    var huntersLine: String? {
        let list = huntersList()
        return list.isEmpty ? nil : "Hunting here: \(list)."
    }
}

public extension TerrainSummary {

    /// Who the ground is sending today: "About today: hornet, woodpecker
    /// from Long Covert and bee eater on the garrigue." Nil when it is
    /// nobody.
    func roamersLine(limit: Int = 4) -> String? {
        let lines = roamers.prefix(limit).map(\.line)
        guard !lines.isEmpty else { return nil }
        return "About today: \(Wording.list(lines))."
    }
}

public extension MapFind {

    /// "Coneflower is a prairie plant. The scouts went looking and found
    /// some, 2.4 km to the north-east."
    var announcement: String {
        let where_ = MapDistance.text(
            metres: chunk.centre.metresFromOrigin,
            direction: HexCoordinate.origin.direction(to: chunk.centre)
        )
        return "\(flower) is a plant of the \(biome.displayName.lowercased()). "
            + "The scouts went looking and found some, \(where_)."
    }

    /// "Found from your photograph of a coneflower."
    var line: String {
        "On the map because you photographed \(flower.lowercased())."
    }
}
