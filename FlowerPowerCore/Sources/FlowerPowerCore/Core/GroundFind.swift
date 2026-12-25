//
//  GroundFind.swift
//  FlowerPowerCore
//
//  Ground a photograph put on the map.
//
//  Every plant is from somewhere (`Biome.homeGround(of:)`). The first time
//  the player photographs something whose home ground is nowhere on the map
//  the colony knows, the scouts find a stretch of it: the nearest parish the
//  dancers have only pointed at becomes that ground, with what grows wild on
//  it and what hunts there. A coneflower brings a prairie, and the prairie
//  has skunks in it.
//
//  Where the country already has that ground just out of sight — a heath
//  two parishes off that no forager has reached — the photograph finds *that*
//  rather than making another: `transplanted` is false and the generator is
//  not overruled. Otherwise the parish is transplanted, and
//  `WorldGenerator.biome(at:)` answers with the find before it asks the
//  fields.
//
//  This is the game, not biology, and it should be said plainly: a prairie
//  does not appear in Kent because somebody photographed a coneflower in a
//  border. What is true is the part it is built on — that the coneflower is a
//  prairie plant, that bees work it there, and that what eats bees on a
//  prairie is not what eats them in Kent.
//

import Foundation

public struct GroundFind: Codable, Equatable, Sendable {

    /// Where it is, in the country's own coordinates rather than the nest's,
    /// so that it stays where it is when the colony moves.
    public let place: ChunkCoordinate

    public let biome: Biome

    /// What was photographed, as the player knows it: "Coneflower".
    public let flower: String

    /// The colony's day it was found on.
    public let day: Int

    /// Whether the parish was made into this ground, or was it already and
    /// only needed finding.
    public let transplanted: Bool

    public init(
        place: ChunkCoordinate, biome: Biome, flower: String, day: Int, transplanted: Bool
    ) {
        self.place = place
        self.biome = biome
        self.flower = flower
        self.day = day
        self.transplanted = transplanted
    }
}

/// Something in a list that the list can do without.
struct Readable<Value: Decodable>: Decodable {
    let value: Value?
    init(from decoder: Decoder) throws { value = try? Value(from: decoder) }
}

public extension Terrain {

    /// Whether ground of this kind is on the map the colony knows, near
    /// enough to fly to.
    func knows(_ biome: Biome) -> Bool {
        let generator = self.generator
        return discovered.contains { Self.isWithinFlight($0) && generator.biome(at: $0) == biome }
    }

    /// The find that put a parish on the map, if a photograph did.
    func find(at chunk: ChunkCoordinate) -> GroundFind? {
        let place = generator.absolute(chunk)
        return finds.last { $0.place == place }
    }

    /// Finds ground of a kind the map does not have, for a photograph.
    ///
    /// The parish is chosen from the ones the dancers have pointed at —
    /// `rumoured`, which is undiscovered ground touching known ground and
    /// within flight — and never one a colony is living in or a swarm is
    /// hanging in, because that cavity is in the fields' own ground and its
    /// record says so. Nearest first, since a find nobody can fly to is no
    /// find; among parishes equally near, by a hash of the seed and the
    /// ground, so that it is not always the one to the east.
    ///
    /// Records the find and nothing else. The caller discovers the parish,
    /// which is what plants its flowers: see `Simulation.findHomeGround`.
    ///
    /// - Returns: the parish, measured from the nest, or nil if the map has
    ///   this ground already or there is nowhere to put it.
    mutating func find(_ biome: Biome, from flower: String, on day: Int) -> ChunkCoordinate? {
        guard !knows(biome) else { return nil }

        let generator = self.generator
        let taken = Set(wildColonies.map(\.chunk) + (swarmOnOffer.map { [$0.chunk] } ?? []))
        let open = rumoured.filter { !taken.contains($0) }
        guard !open.isEmpty else { return nil }

        // Already there, just out of sight? Then that is what the scouts find.
        let standing = open.filter { generator.biome(at: $0) == biome }
        let candidates = standing.isEmpty ? open : standing

        let salt = 41 + UInt64(Biome.allCases.firstIndex(of: biome) ?? 0)
        func rank(_ chunk: ChunkCoordinate) -> (Int, UInt64) {
            let place = generator.absolute(chunk)
            return (
                Int(chunk.centre.metresFromOrigin.rounded()),
                WorldGenerator.hash(seed: seed, salt: salt, q: place.q, r: place.r)
            )
        }
        guard let chosen = candidates.min(by: { rank($0) < rank($1) }) else { return nil }

        finds.append(GroundFind(
            place: generator.absolute(chosen), biome: biome, flower: flower,
            day: day, transplanted: standing.isEmpty
        ))
        return chosen
    }
}
