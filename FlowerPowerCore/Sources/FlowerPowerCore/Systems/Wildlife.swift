//
//  Wildlife.swift
//  FlowerPowerCore
//
//  Who is about, today, and why.
//
//  Until 2026-12-24 the answer was the ground the nest stood on and nothing
//  else. Two things were wrong with that once ground had its own animals.
//
//  **A bee is not eaten at the nest by something that hunts at flowers.** A
//  crab spider sits in a flower head, a bee-eater works a hillside of
//  lavender, a dragonfly hawks over water. What decides how many foragers
//  they take is where the foragers are, so for the `field` predators the
//  ground is weighed by the bees working it today: a colony in a wood whose
//  foragers are all on the garrigue two kilometres off is losing them to
//  bee-eaters, and one that stays home is not.
//
//  **An animal walks.** A nest in a meadow beside a wood is in reach of the
//  wood's hornets. So an animal with a range comes to the nest from any
//  ground the colony knows within `Predator.rangeMetres`, at half the rate it
//  would on its own ground. Half is a judgement, not a measurement: the nest
//  is at the edge of its range rather than in the middle of it.
//
//  Ground the colony has not found is not counted. On the map as the fields
//  draw it that loses nothing — the seven grounds at home share their
//  animals, and the six parishes round the nest are known from the first day
//  — and for far country it cannot arise, because far country only ever
//  arrives discovered.
//

import Foundation

public struct Wildlife: Equatable, Sendable {

    /// The ground the nest is on.
    public let home: Biome

    /// The nearest known parish of every other kind of ground, nearest first.
    public let nearby: [Neighbour]

    /// Where today's foragers are, as shares that sum to one. Empty when
    /// nobody is out, and then the field predators are judged by `home`.
    public let foraging: [Share]

    public struct Neighbour: Equatable, Sendable {
        public let biome: Biome
        public let chunk: ChunkCoordinate
        public let metres: Double
    }

    public struct Share: Equatable, Sendable {
        public let biome: Biome
        public let share: Double
    }

    /// How much of its own ground's rate an animal keeps at a nest it has
    /// had to walk or fly to.
    public static let rangingShare = 0.5

    /// Nil for a world with no map: there is no ground to ask.
    public init?(_ world: World) {
        guard let terrain = world.terrain else { return nil }
        let generator = terrain.generator
        let home = generator.biome(at: terrain.home)
        self.home = home

        // Nearest parish of each kind. Biome order, then distance, so the
        // result is the same whatever order the ground was found in.
        var nearest: [Neighbour] = []
        for chunk in terrain.discovered where chunk != terrain.home {
            let metres = chunk.centre.metresFromOrigin
            guard metres <= FlowerPatch.maximumForagingRange else { continue }
            let biome = generator.biome(at: chunk)
            guard biome != home else { continue }
            if let index = nearest.firstIndex(where: { $0.biome == biome }) {
                if metres < nearest[index].metres {
                    nearest[index] = Neighbour(biome: biome, chunk: chunk, metres: metres)
                }
            } else {
                nearest.append(Neighbour(biome: biome, chunk: chunk, metres: metres))
            }
        }
        self.nearby = nearest.sorted {
            $0.metres != $1.metres ? $0.metres < $1.metres : $0.biome < $1.biome
        }

        // Where the foragers are. A patch with no cell is from before the
        // map, and is beside the nest.
        var counts: [(biome: Biome, bees: Int)] = []
        var total = 0
        for patch in world.patches where patch.recruitedForagers > 0 {
            let biome = patch.cell.map { generator.biome(at: ChunkCoordinate.containing($0)) } ?? home
            total += patch.recruitedForagers
            if let index = counts.firstIndex(where: { $0.biome == biome }) {
                counts[index].bees += patch.recruitedForagers
            } else {
                counts.append((biome, patch.recruitedForagers))
            }
        }
        self.foraging = total > 0
            ? counts.sorted { $0.biome < $1.biome }
                .map { Share(biome: $0.biome, share: Double($0.bees) / Double(total)) }
            : []
    }

    /// What a predator's daily chance is multiplied by today.
    public func multiplier(for predator: Predator) -> Double {
        let atHome = home.predatorMultiplier(for: predator)

        if predator.attackStyle == .field {
            guard !foraging.isEmpty else { return atHome }
            return foraging.reduce(0) { $0 + $1.share * $1.biome.predatorMultiplier(for: predator) }
        }

        return max(atHome, ranging(predator)?.multiplier ?? 0)
    }

    /// The ground an animal is coming to the nest from, when it is not the
    /// nest's own: the strongest source within its range.
    public func ranging(_ predator: Predator) -> (from: Neighbour, multiplier: Double)? {
        let range = predator.rangeMetres
        guard range > 0 else { return nil }
        var best: (from: Neighbour, multiplier: Double)?
        for neighbour in nearby where neighbour.metres <= range {
            let multiplier = neighbour.biome.predatorMultiplier(for: predator) * Self.rangingShare
            if multiplier > (best?.multiplier ?? 0) { best = (neighbour, multiplier) }
        }
        return best
    }

    /// Where a predator comes from, for telling the player: the nest's own
    /// ground, ground within its range, or the ground the foragers are on.
    /// Nil when it is not about at all.
    public func source(of predator: Predator) -> Biome? {
        if predator.attackStyle == .field, !foraging.isEmpty {
            var best: Biome?
            var bestWeight = 0.0
            for share in foraging {
                let weight: Double = share.share * share.biome.predatorMultiplier(for: predator)
                if weight > bestWeight {
                    best = share.biome
                    bestWeight = weight
                }
            }
            return best
        }
        let atHome = home.predatorMultiplier(for: predator)
        if let ranging = ranging(predator), ranging.multiplier > atHome { return ranging.from.biome }
        return atHome > 0 ? home : nil
    }
}
