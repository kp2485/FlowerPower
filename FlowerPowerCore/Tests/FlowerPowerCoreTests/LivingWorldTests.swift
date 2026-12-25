import Foundation
import Testing
@testable import FlowerPowerCore

/// Ground with its own animals, ground a photograph brings, and a swarm that
/// chooses its own home.
///
/// **Every plant is from somewhere, and its first photograph puts that
/// somewhere on the map.** Once: a second coneflower brings no second
/// prairie. The find is in the save, stays where it is when the colony
/// moves, and a save from before there were finds still opens.
///
/// **An animal lives where it lives.** No bear on an English moor. What the
/// nest meets is what is on its own ground, what can walk in from next door,
/// and for what hunts at flowers, what is where the foragers are.
///
/// **A swarm's scouts decide, the same way every time for the same swarm,**
/// and usually well.
@Suite("Living world")
struct LivingWorldTests {

    private func colony(seed: UInt64 = 42) -> Simulation {
        Simulation.newGame(
            at: HiveLocation(type: .livingTreeCavity), startingAt: epoch, seed: seed
        )
    }

    @discardableResult
    private func photograph(
        _ species: FlowerSpecies, in simulation: inout Simulation, id: String = "photo"
    ) -> FlowerPatch {
        simulation.registerPhotograph(
            photoLocalIdentifier: id, species: species, confidence: 0.9, takenAt: epoch
        )
    }

    // MARK: - Where plants are from

    @Test("Plants have the homes their field notes say")
    func homes() {
        #expect(Biome.homeGround(of: FlowerCatalogue.echinacea) == .prairie)
        #expect(Biome.homeGround(of: FlowerCatalogue.sunflower) == .prairie)
        #expect(Biome.homeGround(of: FlowerCatalogue.lavender) == .garrigue)
        #expect(Biome.homeGround(of: FlowerCatalogue.heather) == .heath)
        #expect(Biome.homeGround(of: FlowerCatalogue.willow) == .riverbank)
        #expect(Biome.homeGround(of: FlowerCatalogue.aloe) == .savanna)
        #expect(Biome.homeGround(of: FlowerCatalogue.eucalyptus) == .bush)
    }

    @Test("A plant outside the catalogue is placed by its genus, then its family")
    func homesByTaxon() {
        let opuntia = Taxon(family: BotanicalFamily("cactaceae"), genus: "Opuntia", specificEpithet: "ficus-indica")
        #expect(Biome.homeGround(of: opuntia) == .desert)

        let saguaroKin = Taxon(family: BotanicalFamily("cactaceae"), genus: "Pachycereus", specificEpithet: nil)
        #expect(Biome.homeGround(of: saguaroKin) == .desert)

        let grevillea = Taxon(family: BotanicalFamily("proteaceae"), genus: "Grevillea", specificEpithet: nil)
        #expect(Biome.homeGround(of: grevillea) == .bush)
        // The same family from the other side of the Indian Ocean.
        let protea = Taxon(family: BotanicalFamily("proteaceae"), genus: "Protea", specificEpithet: nil)
        #expect(Biome.homeGround(of: protea) == .savanna)

        // A daisy is not from anywhere.
        // The first thing the simulator's own photo library offered, and
        // on 2026-12-24 it brought nothing: an ice plant, named to its genus.
        let icePlant = Taxon(family: BotanicalFamily("aizoaceae"), genus: "Lampranthus", specificEpithet: nil)
        #expect(Biome.homeGround(of: icePlant) == .savanna)
        let itsKin = Taxon(family: BotanicalFamily("aizoaceae"), genus: "Conophytum", specificEpithet: nil)
        #expect(Biome.homeGround(of: itsKin) == .savanna)

        let daisy = Taxon(family: .asteraceae, genus: "Bellis", specificEpithet: "perennis")
        #expect(Biome.homeGround(of: daisy) == nil)
    }

    @Test("Every species in the catalogue has a home")
    func everyCatalogueSpeciesHasAHome() {
        for species in FlowerCatalogue.all + FlowerCatalogue.farFlora {
            #expect(Biome.homeGround(of: species) != nil, "\(species.id) is from nowhere")
        }
    }

    @Test("What a ground lists grows, and the far flora stays out of the collection")
    func floraResolves() {
        for biome in Biome.allCases {
            #expect(!biome.species.isEmpty)
            for id in biome.species {
                #expect(FlowerCatalogue.species(withID: id) != nil, "\(biome) lists \(id)")
            }
        }
        let collected = Set(FlowerCatalogue.all.map(\.id))
        for species in FlowerCatalogue.farFlora {
            #expect(!collected.contains(species.id))
            #expect(FlowerCatalogue.species(withID: species.id) == species)
            // Wild only, and on the ground it is said to be from.
            let home = Biome.homeGround(of: species)
            #expect(home?.species.contains(species.id) == true, "\(species.id)")
        }
    }

    @Test("Far country is never generated, only found")
    func farCountryIsNotGenerated() {
        #expect(Biome.native.count == 7)
        #expect(Biome.allCases.filter(\.isFarCountry).count == 7)
        for seed: UInt64 in [1, 7, 42, 9_001] {
            let generator = WorldGenerator(seed: seed)
            for q in -8...8 {
                for r in -8...8 {
                    #expect(!generator.biome(at: ChunkCoordinate(q: q, r: r)).isFarCountry)
                }
            }
        }
    }

    // MARK: - A photograph brings its ground

    @Test("A coneflower brings a prairie, once")
    func coneflowerBringsPrairie() throws {
        var simulation = colony()
        let before = try #require(simulation.world.terrain)
        #expect(!before.knows(.prairie))
        let knownBefore = before.discovered.count
        let wildBefore = simulation.wildPatches.count

        photograph(FlowerCatalogue.echinacea, in: &simulation)

        let terrain = try #require(simulation.world.terrain)
        #expect(terrain.knows(.prairie))
        #expect(terrain.discovered.count == knownBefore + 1)
        let find = try #require(terrain.finds.last)
        #expect(find.biome == .prairie)
        #expect(find.flower == "Coneflower")
        #expect(find.transplanted)

        // It is where the dancers were pointing: not ground already known.
        let chunk = try #require(terrain.discovered.last)
        #expect(!before.hasDiscovered(chunk))
        #expect(before.rumoured.contains(chunk))
        #expect(terrain.generator.biome(at: chunk) == .prairie)
        #expect(terrain.find(at: chunk) == find)

        // And it has prairie growing on it.
        let planted = simulation.wildPatches.dropFirst(wildBefore)
        // Thicker than ground the foragers stumble on: three stands, not one.
        let density = SimulationConfig.standard.foundGroundDensity
        #expect(planted.count == Int((Double(Biome.prairie.wildPatchCount) * density).rounded()))
        #expect(planted.count >= 2)
        for patch in planted {
            let id = try #require(patch.species?.id)
            #expect(Biome.prairie.species.contains(id))
        }

        // The almanac says so.
        #expect(simulation.world.almanac.entries.contains { $0.text.contains("prairie") })

        // A second coneflower, and a sunflower, bring nothing more.
        photograph(FlowerCatalogue.echinacea, in: &simulation, id: "second")
        photograph(FlowerCatalogue.sunflower, in: &simulation, id: "third")
        #expect(simulation.world.terrain?.finds.count == 1)
        #expect(simulation.world.terrain?.discovered.count == knownBefore + 1)
    }

    @Test("Ground the country already has nearby is found, not made")
    func nativeGroundIsFoundWhereItStands() throws {
        // Look for a seed whose rumoured ring has a heath the colony does
        // not know yet: the photograph should find that one.
        for seed in UInt64(1)...60 {
            var simulation = colony(seed: seed)
            let terrain = try #require(simulation.world.terrain)
            guard !terrain.knows(.heath) else { continue }
            let standing = terrain.rumoured.filter { terrain.generator.biome(at: $0) == .heath }
            guard !standing.isEmpty else { continue }

            photograph(FlowerCatalogue.heather, in: &simulation)

            let after = try #require(simulation.world.terrain)
            let find = try #require(after.finds.last)
            #expect(!find.transplanted)
            let chunk = try #require(after.discovered.last)
            #expect(standing.contains(chunk))
            // Nothing was overruled: the fields say heath on their own.
            #expect(WorldGenerator(seed: after.seed).biome(at: chunk) == .heath)
            return
        }
        Issue.record("no seed in sixty had an undiscovered heath in reach")
    }

    @Test("The switch turns it off, and a flower with no place on the map brings nothing")
    func switchedOff() {
        var config = SimulationConfig.standard
        config.photographsFindGround = false
        var simulation = Simulation.newGame(
            at: HiveLocation(type: .livingTreeCavity), startingAt: epoch, config: config, seed: 42
        )
        photograph(FlowerCatalogue.echinacea, in: &simulation)
        #expect(simulation.world.terrain?.finds.isEmpty == true)

        // A caller that names a distance is not planting on the map.
        var other = colony()
        other.registerPhotograph(
            photoLocalIdentifier: "measured", species: FlowerCatalogue.echinacea,
            confidence: 0.9, takenAt: epoch, distanceMetres: 400
        )
        #expect(other.world.terrain?.finds.isEmpty == true)
    }

    @Test("A flower nobody could name brings nothing, and neither does one at home")
    func nothingForTheUnknown() throws {
        var simulation = colony()
        simulation.registerPhotograph(
            photoLocalIdentifier: "blur", species: nil, confidence: 0, takenAt: epoch
        )
        #expect(simulation.world.terrain?.finds.isEmpty == true)

        // Whatever the nest is on, a plant of that ground changes nothing.
        let home = try #require(simulation.world.terrain?.homeBiome)
        let id = try #require(home.species.first)
        let species = try #require(FlowerCatalogue.species(withID: id))
        if Biome.homeGround(of: species) == home {
            photograph(species, in: &simulation)
            #expect(simulation.world.terrain?.finds.isEmpty == true)
        }
    }

    @Test("Naming a flower afterwards brings its ground then")
    func namingBringsGround() throws {
        var simulation = colony()
        let patch = simulation.registerPhotograph(
            photoLocalIdentifier: "later", species: nil, confidence: 0, takenAt: epoch
        )
        #expect(simulation.world.terrain?.finds.isEmpty == true)
        simulation.identifyPatch(patch.id, as: FlowerCatalogue.lavender, confidence: 0.75)
        #expect(simulation.world.terrain?.finds.last?.biome == .garrigue)
    }

    @Test("A find is saved, and a save without any still opens")
    func findsAreSaved() throws {
        var simulation = colony()
        photograph(FlowerCatalogue.echinacea, in: &simulation)
        let terrain = try #require(simulation.world.terrain)

        let data = try JSONEncoder().encode(terrain)
        let decoded = try JSONDecoder().decode(Terrain.self, from: data)
        #expect(decoded == terrain)
        #expect(decoded.finds == terrain.finds)

        // Strip the key, as a save from before 2026-12-24 has it.
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(object.removeValue(forKey: "finds") != nil)
        let old = try JSONDecoder().decode(
            Terrain.self, from: JSONSerialization.data(withJSONObject: object)
        )
        #expect(old.finds.isEmpty)
        // And without the find the parish is what the fields say again.
        let chunk = try #require(terrain.discovered.last)
        #expect(!old.generator.biome(at: chunk).isFarCountry)
    }

    @Test("The prairie stays where it is when the colony moves")
    func findsDoNotMoveWithTheNest() throws {
        var simulation = colony()
        photograph(FlowerCatalogue.echinacea, in: &simulation)
        var terrain = try #require(simulation.world.terrain)
        let chunk = try #require(terrain.discovered.last)
        let name = terrain.generator.chunk(at: chunk).name

        let move = ChunkCoordinate.origin.neighbours[0]
        terrain.recentre(on: move)
        let moved = ChunkCoordinate(q: chunk.q - move.q, r: chunk.r - move.r)
        #expect(terrain.generator.biome(at: moved) == .prairie)
        #expect(terrain.generator.chunk(at: moved).name == name)
        #expect(terrain.find(at: moved)?.biome == .prairie)
    }

    @Test("A map with no finds is the map it always was")
    func noFindsNoDifference() {
        let plain = WorldGenerator(seed: 42)
        let withNone = WorldGenerator(seed: 42, finds: [])
        for q in -4...4 {
            for r in -4...4 {
                let chunk = ChunkCoordinate(q: q, r: r)
                #expect(plain.chunk(at: chunk) == withNone.chunk(at: chunk))
            }
        }
    }

    @Test("A find renames nobody else's parish")
    func findsRenameNothingElse() throws {
        var simulation = colony()
        let before = try #require(simulation.world.terrain)
        let names = before.discovered.map { before.generator.chunk(at: $0).name }
        photograph(FlowerCatalogue.echinacea, in: &simulation)
        photograph(FlowerCatalogue.lavender, in: &simulation, id: "lavender")
        let after = try #require(simulation.world.terrain)
        #expect(before.discovered.map { after.generator.chunk(at: $0).name } == names)
    }

    // MARK: - Who lives where

    @Test("No animal is on ground it does not live on")
    func nativeGroundHasNativeAnimals() {
        let notBritish: [Predator] = [.bear, .badger, .skunk, .raccoon, .opossum, .beeEater, .prayingMantis, .hiveBeetle]
        for biome in Biome.native {
            for predator in notBritish {
                #expect(biome.predatorMultiplier(for: predator) == 0, "\(predator) on \(biome)")
            }
            // The ones that are everywhere are still everywhere.
            for predator in Predator.allCases where predator.isCosmopolitan {
                #expect(biome.predatorMultiplier(for: predator) > 0)
            }
        }
        #expect(Biome.prairie.predatorMultiplier(for: .skunk) == 2.0)
        #expect(Biome.savanna.predatorMultiplier(for: .badger) == 2.0)
        #expect(Biome.taiga.predatorMultiplier(for: .bear) == 2.0)
        #expect(Biome.garrigue.predatorMultiplier(for: .beeEater) == 2.0)
    }

    @Test("Every animal lives somewhere, and every ground has hunters")
    func everyAnimalHasGround() {
        for predator in Predator.allCases {
            #expect(
                Biome.allCases.contains { $0.predatorMultiplier(for: predator) >= 1 },
                "\(predator) is at home nowhere"
            )
        }
        for biome in Biome.allCases {
            #expect(!biome.hunters.isEmpty)
            #expect(biome.huntersLine != nil)
            // Most characteristic first.
            let multipliers = biome.hunters.map { biome.predatorMultiplier(for: $0) }
            #expect(multipliers == multipliers.sorted(by: >))
        }
    }

    @Test("A skunk walks in from the prairie next door, at half strength")
    func animalsRangeIn() throws {
        var simulation = colony()
        let home = try #require(simulation.world.terrain?.homeBiome)
        #expect(home.predatorMultiplier(for: .skunk) == 0)
        #expect(Wildlife(simulation.world)?.multiplier(for: .skunk) == 0)

        photograph(FlowerCatalogue.echinacea, in: &simulation)
        let wildlife = try #require(Wildlife(simulation.world))
        let prairie = try #require(wildlife.nearby.first { $0.biome == .prairie })

        if prairie.metres <= Predator.skunk.rangeMetres {
            #expect(wildlife.multiplier(for: .skunk) == 2.0 * Wildlife.rangingShare)
            #expect(wildlife.source(of: .skunk) == .prairie)
        } else {
            #expect(wildlife.multiplier(for: .skunk) == 0)
        }
        // A bear covers the whole map.
        #expect(wildlife.multiplier(for: .bear) == 1.0 * Wildlife.rangingShare)
        // A toad does not walk anywhere.
        #expect(Predator.toad.rangeMetres == 0)
    }

    @Test("What hunts at flowers is judged where the foragers are")
    func fieldPredatorsFollowTheForagers() throws {
        var simulation = colony()
        photograph(FlowerCatalogue.lavender, in: &simulation)
        let terrain = try #require(simulation.world.terrain)
        let home = terrain.homeBiome
        #expect(home.predatorMultiplier(for: .beeEater) == 0)

        // Nobody out: judged by the ground the nest is on.
        simulation.mutateWorld { world in
            for index in world.patches.indices { world.patches[index].recruitedForagers = 0 }
        }
        #expect(Wildlife(simulation.world)?.multiplier(for: .beeEater) == 0)

        // Everybody on the garrigue: judged by the garrigue.
        simulation.mutateWorld { world in
            let generator = terrain.generator
            for index in world.patches.indices {
                guard let cell = world.patches[index].cell else { continue }
                let onGarrigue = generator.biome(at: ChunkCoordinate.containing(cell)) == .garrigue
                world.patches[index].recruitedForagers = onGarrigue ? 5 : 0
            }
        }
        let wildlife = try #require(Wildlife(simulation.world))
        #expect(wildlife.foraging == [Wildlife.Share(biome: .garrigue, share: 1)])
        #expect(wildlife.multiplier(for: .beeEater) == 2.0)
        #expect(wildlife.source(of: .beeEater) == .garrigue)
    }

    // MARK: - The scouts' debate

    private func sites() -> [SwarmDebate.Site] {
        [
            SwarmDebate.Site(chunk: ChunkCoordinate(q: 1, r: 0), siteType: .livingTreeCavity, feature: .hollowOak, placeName: "Long Wood", distanceMetres: 1_300, combLeft: 0),
            SwarmDebate.Site(chunk: ChunkCoordinate(q: 0, r: 1), siteType: .underTreeBranch, feature: .willowBough, placeName: "Mill Reach", distanceMetres: 1_300, combLeft: 0),
            SwarmDebate.Site(chunk: ChunkCoordinate(q: -1, r: 0), siteType: .animalBurrow, feature: .oldSett, placeName: "Fox Leas", distanceMetres: 1_300, combLeft: 0),
            SwarmDebate.Site(chunk: ChunkCoordinate(q: 2, r: -1), siteType: .insideWalls, feature: .churchWall, placeName: "the Churchyard at Oakley", distanceMetres: 2_300, combLeft: 200),
            SwarmDebate.Site(chunk: ChunkCoordinate(q: -2, r: 1), siteType: .cliff, feature: .outcrop, placeName: "Stony Tops", distanceMetres: 2_300, combLeft: 0)
        ]
    }

    @Test("Scouts want what Seeley found they want")
    func quality() {
        let tree = SwarmDebate.quality(of: .livingTreeCavity, combLeft: 0)
        let branch = SwarmDebate.quality(of: .underTreeBranch, combLeft: 0)
        let wall = SwarmDebate.quality(of: .insideWalls, combLeft: 0)
        #expect(tree > branch)
        #expect(wall > branch)
        // Old comb is worth something, and only so much.
        #expect(SwarmDebate.quality(of: .livingTreeCavity, combLeft: 300) > tree)
        #expect(SwarmDebate.quality(of: .underTreeBranch, combLeft: 300) < tree)
        for type in HiveLocationType.allCases {
            let quality = SwarmDebate.quality(of: type, combLeft: 1_000)
            #expect(quality > 0 && quality <= 1)
        }
    }

    @Test("The same swarm holds the same debate")
    func debateIsRepeatable() {
        let one = SwarmDebate(sites: sites(), swarmBees: 90, seed: 7)
        let two = SwarmDebate(sites: sites(), swarmBees: 90, seed: 7)
        #expect(one == two)
        #expect(SwarmDebate(sites: sites(), swarmBees: 90, seed: 8) != one)
    }

    @Test("A debate adds up")
    func debateAddsUp() {
        for seed in UInt64(0)..<200 {
            let debate = SwarmDebate(sites: sites(), swarmBees: 60 + Int(seed % 120), seed: seed)
            #expect(debate.scouts >= 60)
            #expect(debate.quorum >= 15 && debate.quorum < debate.scouts)
            #expect(debate.candidates.count == sites().count)
            #expect(debate.roundsDanced <= SwarmDebate.mostRounds)

            // Never more dancing than there are scouts.
            for round in 1...max(1, debate.roundsDanced) {
                let dancing = debate.candidates.map { $0.dancers(after: round) }.reduce(0, +)
                #expect(dancing <= debate.scouts + debate.candidates.count)
            }

            if let round = debate.decidedInRound {
                let winner = debate.winner
                #expect(winner != nil)
                #expect((winner?.dancers(after: round) ?? 0) >= debate.quorum)
                #expect(debate.isDecided(after: round))
                #expect(!debate.isDecided(after: round - 1))
                #expect(debate.rows(after: round).first { $0.isChosen }?.chunk == debate.chosen)
            } else {
                #expect(debate.chosen == nil)
                #expect(debate.hasFailed(after: SwarmDebate.mostRounds))
            }
        }
    }

    @Test("The best cavity usually wins, and a bad one almost never does")
    func debateIsUsuallyRight() {
        var decided = 0
        var best = 0
        var branch = 0
        var rounds: [Int] = []
        for seed in UInt64(0)..<400 {
            let debate = SwarmDebate(sites: sites(), swarmBees: 100, seed: seed)
            guard let round = debate.decidedInRound, let winner = debate.winner else { continue }
            decided += 1
            rounds.append(round)
            if winner.chunk == debate.best?.chunk { best += 1 }
            if winner.siteType == .underTreeBranch { branch += 1 }
        }
        #expect(decided >= 340, "only \(decided) of 400 agreed")
        #expect(Double(best) / Double(decided) >= 0.55, "best won \(best) of \(decided)")
        #expect(Double(branch) / Double(decided) <= 0.05, "an open branch won \(branch) of \(decided)")
        // A debate is a matter of days, not of minutes or weeks.
        let median = rounds.sorted()[rounds.count / 2]
        #expect((6...30).contains(median), "median \(median) rounds")
    }

    @Test("Rounds are flying hours")
    func rounds() {
        #expect(SwarmDebate.rounds(since: 10, day: 10, hour: 0) == 0)
        #expect(SwarmDebate.rounds(since: 10, day: 10, hour: 8) == 0)
        #expect(SwarmDebate.rounds(since: 10, day: 10, hour: 11) == 3)
        #expect(SwarmDebate.rounds(since: 10, day: 10, hour: 23) == 10)
        #expect(SwarmDebate.rounds(since: 10, day: 12, hour: 9) == 21)
        #expect(SwarmDebate.duration(rounds: 1) == "An hour")
        #expect(SwarmDebate.duration(rounds: 10) == "A day")
        #expect(SwarmDebate.duration(rounds: 23) == "2 days and 3 hours")
    }

    @Test("The reading follows the debate")
    func reading() throws {
        let debate = try #require((UInt64(0)..<50).lazy
            .map { SwarmDebate(sites: sites(), swarmBees: 100, seed: $0) }
            .first { ($0.decidedInRound ?? 0) > 4 })
        let decided = try #require(debate.decidedInRound)

        #expect(debate.headline(after: 0) == "The scouts go out at first light")
        #expect(debate.rows(after: 0).isEmpty)
        #expect(debate.headline(after: decided).hasPrefix("The scouts have agreed on the "))
        #expect(debate.detail(after: decided).contains("That settles it."))
        // After the decision the tally is frozen as it stood.
        #expect(debate.rows(after: decided) == debate.rows(after: decided + 20))

        let midway = debate.rows(after: decided - 1)
        #expect(!midway.isEmpty)
        #expect(midway.filter(\.isLeading).count == 1)
        #expect(midway.allSatisfy { !$0.isChosen })
        #expect(midway.map(\.dancers) == midway.map(\.dancers).sorted(by: >))
    }

    @Test("A swarm that leaves has held its debate, and an old save has none")
    func swarmsDebate() throws {
        var simulation = Fixture.thrivingSimulation()
        var days = 0
        while simulation.world.lastSwarm == nil, days < 400 {
            _ = simulation.stepDay()
            days += 1
        }
        let swarm = try #require(simulation.world.lastSwarm)
        let debate = try #require(swarm.debate)
        let offered = Set(simulation.siteOptions().map(\.chunk))
        #expect(!debate.candidates.isEmpty)
        #expect(debate.candidates.allSatisfy { offered.contains($0.chunk) })
        #expect(debate.scouts == max(60, Int((Double(swarm.beeCount * 60) * 0.04).rounded())))

        // Before 2026-12-24 a swarm was saved without one.
        let data = try JSONEncoder().encode(swarm)
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(object.removeValue(forKey: "debate") != nil)
        let old = try JSONDecoder().decode(
            DepartedSwarm.self, from: JSONSerialization.data(withJSONObject: object)
        )
        #expect(old.debate == nil)
        #expect(old.workers.count == swarm.workers.count)
    }

    @Test("A swarm let go settles where its scouts chose")
    func letGoSwarmGoesWhereItChose() throws {
        for seed in UInt64(40)...60 {
            var simulation = Fixture.thrivingSimulation(seed: seed)
            var days = 0
            while simulation.world.lastSwarm == nil, days < 400 {
                _ = simulation.stepDay()
                days += 1
            }
            guard let chosen = simulation.world.lastSwarm?.debate?.chosen else { continue }
            #expect(simulation.world.terrain?.colony(at: chosen) == nil)
            simulation.releaseLastSwarm()
            let settled = try #require(simulation.world.terrain?.colony(at: chosen))
            #expect(settled.origin == .swarm)
            return
        }
        Issue.record("no colony in twenty swarmed and agreed")
    }

    // MARK: - The founding swarm

    @Test("A colony is founded from an ordinary swarm, ten thousand bees")
    func foundingSize() {
        #expect(FoundingSwarm.standard == .ordinary)
        #expect(SimulationConfig.standard.foundingWorkers == FoundingSwarm.ordinary.workers)
        let usual = colony()
        #expect(usual.hive.adultWorkerCount == 164)
        #expect(usual.hive.resources[.honey] == 410)
        #expect(usual.hive.adultCount.asBees == "10,000")
        #expect(FoundingSwarm.ordinary.bees == usual.hive.adultCount)

        // The 24 the game began with is still what the stores are scaled from.
        var config = SimulationConfig.standard
        config.foundingWorkers = Hive.foundingWorkerCount
        let cast = Simulation.newGame(
            at: HiveLocation(type: .livingTreeCavity), startingAt: epoch, config: config, seed: 42
        )
        #expect(cast.hive.adultWorkerCount == 24)
        #expect(cast.hive.resources[.honey] == 60)
        #expect(cast.hive.comb.builtCells == Hive.foundingComb(capacity: cast.hive.comb.capacity).builtCells)
        #expect(usual.hive.comb.builtCells > cast.hive.comb.builtCells)
    }

    @Test("Swarms come in three real sizes, and each fits every cavity")
    func foundingSwarmSizes() {
        #expect(FoundingSwarm.allCases.map(\.size) == ["4,000 bees", "10,000 bees", "16,000 bees"])
        #expect(FoundingSwarm(workers: 164) == .ordinary)
        #expect(FoundingSwarm(workers: 24) == nil)

        for swarm in FoundingSwarm.allCases {
            var config = SimulationConfig.standard
            config.foundingWorkers = swarm.workers
            for site in HiveLocationType.allCases {
                let founded = Simulation.newGame(
                    at: HiveLocation(type: site), startingAt: epoch, config: config, seed: 42
                )
                #expect(founded.hive.adultWorkerCount == swarm.workers)
                #expect(founded.hive.comb.builtCells <= site.maximumCells, "\(swarm) at \(site)")
                #expect(founded.hive.comb.builtCells > 0)
            }
        }
        // Bigger swarms carry more.
        let honey = FoundingSwarm.allCases.map { swarm -> Double in
            var config = SimulationConfig.standard
            config.foundingWorkers = swarm.workers
            return Simulation.newGame(
                at: HiveLocation(type: .cave), startingAt: epoch, config: config, seed: 42
            ).hive.resources[.honey]
        }
        #expect(honey == honey.sorted() && Set(honey).count == 3)
    }

    @Test("A followed swarm arrives to the start it always had, and a big one to more")
    func followedSwarmProvision() throws {
        var simulation = colony()
        simulation.mutateWorld { world in
            world.hive.bees.append(contentsOf: (0..<300).map { index in
                Bee(id: EntityID(rawValue: UInt64(880_000 + index)), kind: .worker,
                    stage: .adult, daysInStage: 5 + index % 20)
            })
        }
        let adults = simulation.hive.bees.filter { $0.kind == .worker && $0.stage == .adult }
        let queen = try #require(simulation.hive.bees.first { $0.kind == .queen })
        func follow(_ workers: Int) -> Simulation {
            Simulation.newGame(
                fromSwarm: DepartedSwarm(
                    day: simulation.clock.day, queen: queen, workers: Array(adults.prefix(workers)),
                    genetics: simulation.hive.genetics, honeyCarried: 5, queenNumber: nil
                ),
                at: HiveLocation(type: .livingTreeCavity), startingAt: epoch, seed: 7
            )
        }
        let per = SimulationConfig.standard.swarmProvisionWorkers
        #expect(per == 96)

        // Up to that many, exactly what every followed swarm has had since
        // 2026-12-24, whatever size colonies are founded at.
        let usual = follow(80)
        #expect(usual.hive.adultWorkerCount == 80)
        #expect(usual.hive.resources[.honey] == Hive.foundingStores[.honey]! + 5)
        #expect(usual.hive.comb.builtCells == Hive.foundingComb(capacity: usual.hive.comb.capacity).builtCells)
        #expect(follow(per).hive.resources[.honey] == usual.hive.resources[.honey])

        // Twice that many, twice the start.
        let big = follow(2 * per)
        #expect(big.hive.adultWorkerCount == 2 * per)
        #expect(big.hive.resources[.honey] == 2 * Hive.foundingStores[.honey]! + 5)
        #expect(big.hive.comb.builtCells == 2 * usual.hive.comb.builtCells)

        // And the settings themselves are untouched for whatever comes next.
        #expect(big.config.foundingWorkers == FoundingSwarm.standard.workers)
        #expect(big.config.foundingProvisionWorkers == SimulationConfig.standard.foundingProvisionWorkers)
    }

    @Test("A colony that moves house takes a start in proportion, and never more than it had")
    func movingProvision() {
        let per = SimulationConfig.standard.moveProvisionWorkers
        #expect(per == 64)
        func moved(workers: Int, honey: Double) -> Simulation {
            var simulation = colony()
            simulation.mutateWorld { world in
                world.hive.bees.removeAll { $0.kind == .worker }
                world.hive.bees.append(contentsOf: (0..<workers).map { index in
                    Bee(id: EntityID(rawValue: UInt64(890_000 + index)), kind: .worker,
                        stage: .adult, daysInStage: 5 + index % 20)
                })
                world.hive.resources = ResourcePool([.honey: honey, .pollen: 500])
            }
            simulation.relocate(to: HiveLocation(type: .livingTreeCavity))
            return simulation
        }
        let founding = Hive.foundingStores[.honey]!
        #expect(moved(workers: 40, honey: 1_000).hive.resources[.honey] == founding)
        #expect(moved(workers: per, honey: 1_000).hive.resources[.honey] == founding)
        #expect(moved(workers: 2 * per, honey: 1_000).hive.resources[.honey] == 2 * founding)
        #expect(moved(workers: 2 * per, honey: 30).hive.resources[.honey] == 30)
        #expect(moved(workers: 2 * per, honey: 1_000).hive.comb.builtCells
            == 2 * Hive.foundingComb(capacity: 700).builtCells)
    }
}
