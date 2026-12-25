import Foundation
import Testing
@testable import FlowerPowerCore

/// Phase 3 of `docs/WORLD.md`: colonies come and go, and the map stays.
///
/// Four promises run through these.
///
/// **A move does not change the country.** The nest is always at the origin,
/// so moving it re-centres the map — and every parish, hedge and cavity must
/// be exactly what it was, at its new coordinate.
///
/// **The flowers stay where they were planted.** The garden used to follow
/// the colony. Now a swarm that flies two kilometres has a two-kilometre
/// flight back to it.
///
/// **The nest that is left is still there.** As a colony if there were bees
/// to leave in it, and as comb if there were not.
///
/// **None of it touches the colony's own dice.** A colony with six wild
/// colonies on its map lives the life it would have lived with none.
@Suite("Colonising")
struct ColonisingTests {

    // MARK: - Fixtures

    /// A colony on the pinned map, with a garden.
    private func colony(seed: UInt64 = 42, patches: Int = 6) -> Simulation {
        var simulation = Simulation.newGame(
            at: HiveLocation(type: .livingTreeCavity), startingAt: epoch, seed: seed
        )
        for index in 0..<patches {
            simulation.registerPhotograph(
                photoLocalIdentifier: "photo-\(index)",
                species: Fixture.palette[index % Fixture.palette.count],
                confidence: 0.9,
                takenAt: epoch
            )
        }
        return simulation
    }

    /// Puts a swarm in the tree outside, as `SwarmSystem` would have.
    private func withSwarm(_ simulation: Simulation, workers count: Int = 40) throws -> Simulation {
        var simulation = simulation
        let workers = (0..<count).map { index in
            Bee(id: EntityID(rawValue: UInt64(50_000 + index)), kind: .worker,
                stage: .adult, daysInStage: 25)
        }
        let queen = try #require(simulation.hive.queen)
        let day = simulation.clock.day
        simulation.mutateWorld { world in
            world.lastSwarm = DepartedSwarm(
                day: day, queen: queen, workers: workers,
                genetics: world.hive.genetics, honeyCarried: 5,
                queenNumber: world.lineage.reigning?.number
            )
        }
        return simulation
    }

    /// The nearest free cavity on the map.
    private func nearestSite(_ simulation: Simulation) throws -> SiteOption {
        try #require(simulation.siteOptions().first)
    }

    private func kill(_ simulation: inout Simulation) {
        simulation.mutateWorld { world in
            world.hive.bees.removeAll()
        }
    }

    // MARK: - Sites

    @Test("A parish has the same cavity every time it is asked")
    func sitesAreStable() {
        let generator = WorldGenerator(seed: 2026)
        let coordinates = (-5...5).flatMap { q in (-5...5).map { ChunkCoordinate(q: q, r: $0) } }

        let forwards = coordinates.map(generator.site(in:))
        let backwards = Array(coordinates.reversed().map(generator.site(in:)).reversed())
        #expect(forwards == backwards)
        #expect(coordinates.map(WorldGenerator(seed: 2026).site(in:)) == forwards)
    }

    @Test("A cavity suits the ground it is in")
    func sitesSuitTheirGround() {
        let generator = WorldGenerator(seed: 7)
        var found = 0
        var total = 0
        for q in -12...12 {
            for r in -12...12 {
                let chunk = ChunkCoordinate(q: q, r: r)
                total += 1
                guard let site = generator.site(in: chunk) else { continue }
                found += 1
                let biome = generator.biome(at: chunk)
                #expect(biome.siteFeatures.contains(site.feature),
                        "\(site.feature) on \(biome)")
                #expect(site.cell == chunk.centre)
                #expect(site.type == site.feature.siteType)
            }
        }
        // Between the sparsest ground and the densest. A generator that put a
        // cavity everywhere, or nowhere, has stopped reading the biome.
        let share = Double(found) / Double(total)
        #expect(share > 0.40 && share < 0.85, "\(share)")
    }

    @Test("Every kind of cavity turns up somewhere")
    func everyFeatureExists() {
        var seen = Set<SiteFeature>()
        for seed in [1, 2, 3, 2026] as [UInt64] {
            let generator = WorldGenerator(seed: seed)
            for q in -15...15 {
                for r in -15...15 {
                    if let site = generator.site(in: ChunkCoordinate(q: q, r: r)) {
                        seen.insert(site.feature)
                    }
                }
            }
        }
        // Every kind the ground at home has. The far country's two — a
        // hollow trunk and a fallen one, where the tree is no oak — are in
        // no generated parish.
        let atHome = Set(Biome.native.flatMap(\.siteFeatures))
        #expect(seen == atHome)
        #expect(Set(Biome.allCases.flatMap(\.siteFeatures)) == Set(SiteFeature.allCases))
    }

    // MARK: - The country does not move

    @Test("A generator with an origin describes the same country from somewhere else")
    func originIsATranslation() {
        let seed: UInt64 = 2026
        let shift = ChunkCoordinate(q: 2, r: -1)
        let fixed = WorldGenerator(seed: seed)
        let moved = WorldGenerator(seed: seed, origin: shift)

        for q in -4...4 {
            for r in -4...4 {
                let here = ChunkCoordinate(q: q, r: r)
                let there = ChunkCoordinate(q: q + shift.q, r: r + shift.r)
                #expect(moved.biome(at: here) == fixed.biome(at: there))
                #expect(moved.chunk(at: here).name == fixed.chunk(at: there).name)
                #expect(moved.site(in: here)?.feature == fixed.site(in: there)?.feature)

                // And the hedges, cell for cell.
                let hedges = moved.wildPatches(in: here)
                let same = fixed.wildPatches(in: there)
                #expect(hedges.count == same.count)
                for (one, other) in zip(hedges, same) {
                    #expect(one.speciesID == other.speciesID)
                    #expect(one.cell + shift.centre == other.cell)
                }
            }
        }
    }

    @Test("Re-centring the map keeps every parish it knew")
    func recentringKeepsTheMap() {
        var terrain = Terrain(seed: 2026)
        terrain.discover(ChunkCoordinate(q: 2, r: 0))
        terrain.discover(ChunkCoordinate(q: 2, r: 1))
        let before = terrain.discovered.map { terrain.generator.chunk(at: $0).name }
        let target = ChunkCoordinate(q: 1, r: 0)

        terrain.recentre(on: target)

        #expect(terrain.home == .origin)
        #expect(terrain.gardenRings == 1)
        let after = Set(terrain.discovered.map { terrain.generator.chunk(at: $0).name })
        for name in before {
            #expect(after.contains(name), "\(name) fell off the map")
        }
        // The new doorstep is known, as a founding colony's is.
        for neighbour in [ChunkCoordinate.origin] + ChunkCoordinate.origin.neighbours {
            #expect(terrain.hasDiscovered(neighbour))
        }
        #expect(Set(terrain.discovered).count == terrain.discovered.count, "no parish twice")
    }

    // MARK: - Old saves

    @Test("A map saved before colonising opens with nothing on it")
    func oldTerrainDecodes() throws {
        let old = #"{"seed":2026,"home":{"q":0,"r":0},"discovered":[{"q":0,"r":0},{"q":1,"r":0}],"gardenRings":2}"#
        let terrain = try JSONDecoder().decode(Terrain.self, from: Data(old.utf8))

        #expect(terrain.origin == .origin)
        #expect(terrain.wildColonies.isEmpty)
        #expect(terrain.nestFeature == nil)
        #expect(terrain.fatesSettledThrough == nil)
        #expect(terrain.gardenRings == 2)
        // And describes the country it always did.
        #expect(terrain.generator.chunk(at: .origin) == WorldGenerator(seed: 2026).chunk(at: .origin))
    }

    @Test("A map with colonies on it survives a save")
    func terrainRoundTrips() throws {
        var simulation = try withSwarm(colony())
        simulation.releaseLastSwarm()
        let data = try JSONEncoder().encode(simulation)
        let restored = try JSONDecoder().decode(Simulation.self, from: data)
        #expect(restored == simulation)
        #expect(restored.world.terrain?.wildColonies.count == 1)
    }

    // MARK: - Choosing a site

    @Test("A swarm is always offered somewhere to go, nearest first")
    func siteOptionsAreOffered() {
        for seed in [1, 2, 3, 42, 2026] as [UInt64] {
            let simulation = colony(seed: seed)
            let options = simulation.siteOptions()

            #expect(options.count >= Simulation.fewestSiteOptions, "seed \(seed)")
            #expect(options.count <= Simulation.mostSiteOptions)
            #expect(!options.contains { $0.isPresentNest })
            #expect(!options.contains { $0.chunk == .origin })
            #expect(Set(options.map(\.chunk)).count == options.count)

            #expect(options.map(\.distanceMetres) == options.map(\.distanceMetres).sorted(),
                    "nearest first")
            // More than one kind of ground, wherever the map has more than
            // one in range: that is the choice.
            let country = Set((simulation.world.terrain?.generator).map { generator in
                options.map { generator.biome(at: $0.chunk) }
            } ?? [])
            #expect(country.count >= 2, "seed \(seed): \(country)")
            for option in options {
                #expect(option.distanceMetres <= World.swarmRange)
                #expect(option.direction != nil)
                #expect(!option.placeName.isEmpty)
            }
            #expect(simulation.siteOptions() == options, "asked twice")
        }
    }

    @Test("Only a dead colony is offered its own cavity back")
    func presentNestIsForTheDead() {
        var simulation = colony()
        let offered = simulation.siteOptions(includingPresentNest: true)
        #expect(offered.first?.isPresentNest == true)
        #expect(offered.first?.distanceMetres == 0)

        // Alive, it cannot be settled in.
        #expect(simulation.settling(
            nil, at: .origin, startingAt: epoch, seed: 9, keepingCalendar: false
        ) == nil)

        kill(&simulation)
        #expect(simulation.settling(
            nil, at: .origin, startingAt: epoch, seed: 9, keepingCalendar: false
        ) != nil)
    }

    // MARK: - Following a swarm

    @Test("Following a swarm settles it on the same map, on the same day")
    func followingKeepsTheMapAndTheCalendar() throws {
        var parent = colony()
        parent.runDays(100)
        parent = try withSwarm(parent)
        let site = try nearestSite(parent)
        let oldTerrain = try #require(parent.world.terrain)
        let oldHome = oldTerrain.homeChunk

        let followed = try #require(parent.followingSwarm(
            toSiteAt: site.chunk, startingAt: epoch, seed: 5
        ))
        let terrain = try #require(followed.world.terrain)

        // The same country, seen from the new nest.
        #expect(terrain.seed == oldTerrain.seed)
        #expect(terrain.homeChunk.name == site.placeName)
        #expect(terrain.homeBiome == site.biome)
        #expect(followed.hive.location.type == site.siteType)
        #expect(terrain.nestFeature == site.feature)

        // The same day of the same year.
        #expect(followed.clock.day == parent.clock.day % Season.daysPerYear)
        #expect(followed.season == parent.season)
        #expect(followed.clock.hourOfDay == parent.clock.hourOfDay)

        // The swarm's bees, set up as a founding colony is.
        #expect(followed.hive.adultCount == 41)
        #expect(followed.hive.queenIsMated)
        #expect(followed.hive.broodCount == 0)
        #expect(followed.hive.comb.builtCells
                == Hive.foundingComb(capacity: followed.hive.comb.capacity).builtCells)
        #expect(followed.world.lineage.generation == parent.world.lineage.generation + 1)
        #expect(followed.world.lineage.reigning?.number == parent.world.lineage.reigning?.number)
        #expect(followed.world.lastSwarm == nil)

        // The colony that stayed is on the map, where the nest was.
        let left = try #require(terrain.wildColonies.first { $0.origin == .stayedBehind })
        #expect(left.chunk == ChunkCoordinate(q: -site.chunk.q, r: -site.chunk.r))
        #expect(left.isAlive)
        #expect(left.siteType == .livingTreeCavity)
        #expect(terrain.generator.chunk(at: left.chunk).name == oldHome.name)
        #expect(terrain.cavity(at: left.chunk)?.isFree == false)
    }

    @Test("The garden stays where it was planted")
    func theGardenIsLeftBehind() throws {
        let parent = try withSwarm(colony(patches: 6))
        let site = try nearestSite(parent)
        let planted = parent.patches.filter { !$0.isWild }
        #expect(planted.count == 6)

        let followed = try #require(parent.followingSwarm(
            toSiteAt: site.chunk, startingAt: epoch, seed: 5
        ))
        let carried = followed.patches.filter { !$0.isWild }
        #expect(carried.count == planted.count)

        for (old, new) in zip(planted, carried) {
            let oldCell = try #require(old.cell)
            let newCell = try #require(new.cell)
            #expect(newCell + site.chunk.centre == oldCell)
            #expect(new.photoLocalIdentifier == old.photoLocalIdentifier)
            #expect(abs(new.distanceMetres - newCell.metresFromOrigin) < 0.001)
            // A swarm's flight away, give or take the garden's own width.
            #expect(abs(new.distanceMetres - site.distanceMetres) <= 3 * HexCoordinate.cellMetres)
        }

        // And the new garden is empty ground beside the new nest.
        #expect(followed.world.terrain?.gardenRings == 1)
        for cell in followed.world.terrain?.gardenCells ?? [] {
            #expect(!followed.isCellOccupied(cell))
        }
        // No hedge is standing in a planted flower's cell.
        let plantedCells = Set(carried.compactMap(\.cell))
        #expect(!followed.wildPatches.contains { $0.cell.map(plantedCells.contains) == true })
    }

    @Test("The hedges are the same hedges at new distances")
    func wildFlowersMoveWithTheMap() throws {
        let parent = try withSwarm(colony())
        let site = try nearestSite(parent)
        let followed = try #require(parent.followingSwarm(
            toSiteAt: site.chunk, startingAt: epoch, seed: 5
        ))

        let shift = site.chunk.centre
        let before = Dictionary(
            parent.wildPatches.compactMap { patch in
                patch.cell.map { ($0, patch.species?.id) }
            },
            uniquingKeysWith: { first, _ in first }
        )
        var matched = 0
        #expect(!followed.wildPatches.isEmpty)
        for patch in followed.wildPatches {
            let cell = try #require(patch.cell)
            #expect(patch.isWithinRange)
            #expect(abs(patch.distanceMetres - cell.metresFromOrigin) < 0.001)
            if let was = before[cell + shift] {
                #expect(was == patch.species?.id)
                matched += 1
            }
        }
        #expect(matched > 0, "none of the old hedges is on the new map")
    }

    @Test("A swarm cannot settle where there is no free cavity")
    func settlingNeedsAFreeCavity() throws {
        var parent = try withSwarm(colony())
        let site = try nearestSite(parent)

        // Not the nest it has just left.
        #expect(parent.followingSwarm(toSiteAt: .origin, startingAt: epoch, seed: 5) == nil)
        // Not off the edge of the map.
        #expect(parent.followingSwarm(
            toSiteAt: ChunkCoordinate(q: 30, r: 0), startingAt: epoch, seed: 5
        ) == nil)
        // Not a cavity with a colony in it.
        parent.mutateWorld { world in
            world.terrain?.record(
                at: site.chunk, siteType: site.siteType, feature: site.feature,
                state: .thriving, origin: .swarm, queenTitle: nil, generation: 2
            )
        }
        #expect(parent.followingSwarm(toSiteAt: site.chunk, startingAt: epoch, seed: 5) == nil)
        #expect(!parent.siteOptions().contains { $0.chunk == site.chunk })

        // And not without a swarm.
        var alone = colony()
        alone.mutateWorld { $0.lastSwarm = nil }
        #expect(alone.followingSwarm(toSiteAt: site.chunk, startingAt: epoch, seed: 5) == nil)
    }

    @Test("Following the same swarm to the same place gives the same colony")
    func settlingIsDeterministic() throws {
        var parent = colony()
        parent.runDays(40)
        parent = try withSwarm(parent)
        let site = try nearestSite(parent)

        var one = try #require(parent.followingSwarm(toSiteAt: site.chunk, startingAt: epoch, seed: 5))
        var two = try #require(parent.followingSwarm(toSiteAt: site.chunk, startingAt: epoch, seed: 5))
        #expect(one == two)
        one.runDays(30)
        two.runDays(30)
        #expect(one == two)
    }

    // MARK: - A swarm nobody followed

    @Test("A swarm let go finds a cavity and goes on the map")
    func releasedSwarmSettles() throws {
        var simulation = try withSwarm(colony())
        let known = simulation.world.terrain?.discovered.count ?? 0

        simulation.releaseLastSwarm()

        #expect(simulation.world.lastSwarm == nil)
        let terrain = try #require(simulation.world.terrain)
        let settled = try #require(terrain.wildColonies.first)
        #expect(settled.origin == .swarm)
        #expect(settled.state == .quiet)
        #expect(settled.chunk != .origin)
        #expect(settled.generation == simulation.world.lineage.generation + 1)
        // Somewhere new, and the ground is known by it.
        #expect(terrain.discovered.count == known + 1)
        #expect(terrain.hasDiscovered(settled.chunk))
        let hedges = Set(terrain.generator.wildPatches(in: settled.chunk).map(\.cell))
        #expect(hedges.isEmpty || simulation.wildPatches.contains { patch in
            patch.cell.map(hedges.contains) == true
        })
    }

    @Test("A swarm given to somebody else does not go on this map")
    func givenSwarmLeaves() throws {
        var simulation = try withSwarm(colony())
        simulation.forgetLastSwarm(settling: false)
        #expect(simulation.world.lastSwarm == nil)
        #expect(simulation.world.terrain?.wildColonies.isEmpty == true)
    }

    @Test("A swarm left in the tree settles itself in the end")
    func lingeringSwarmSettles() throws {
        var simulation = try withSwarm(colony())
        let linger = simulation.config.swarmLingerDays

        simulation.runDays(linger - 2)
        #expect(simulation.world.lastSwarm != nil, "still the player's to follow")

        var events: [SimEvent] = []
        for _ in 0..<(4 * SimClock.ticksPerDay) {
            events += simulation.step()
        }
        // Either this one settled, or the colony threw another in the
        // meantime and that one is waiting now; this one is on the map
        // regardless.
        #expect(simulation.world.terrain?.wildColonies.contains { $0.origin == .swarm } == true)
        #expect(events.contains { if case .swarmSettled = $0 { return true } else { return false } })
    }

    // MARK: - Whether it lives

    /// The test this phase should have started with. A followed swarm used
    /// to arrive in a bare cavity with the honey in its crops, and on the
    /// commit before this one eleven of eleven were dead inside thirty days;
    /// every test of following asked what the new colony *had* and none
    /// asked whether it lived. See `Simulation.newGame(fromSwarm:)`.
    ///
    /// Seeds whose colony swarms inside two hundred days. 1000 was one until
    /// 2026-12-24, when its nine photographs began bringing their ground
    /// with them and its year went differently; 1001 to 1008 all still
    /// swarm, and all eight followed swarms live.
    @Test("A followed swarm is still alive a month later", arguments: [1001, 1002, 1003] as [UInt64])
    func followedSwarmLives(seed: UInt64) throws {
        var parent = Simulation.newGame(
            at: HiveLocation(type: .livingTreeCavity), startingAt: epoch, seed: seed
        )
        for index in 0..<9 {
            parent.registerPhotograph(
                photoLocalIdentifier: "garden-\(index)",
                species: FlowerCatalogue.all[index % FlowerCatalogue.all.count],
                confidence: 0.9, takenAt: epoch
            )
        }
        var days = 0
        while parent.world.lastSwarm == nil, days < 200, !parent.hive.isCollapsed {
            _ = parent.stepDay()
            days += 1
        }
        try #require(parent.world.lastSwarm != nil, "no swarm in 200 days, so this proves nothing")

        // The roomiest cavity on offer, as a player reading the bars would.
        let options = parent.siteOptions()
        let site = try #require(options.max {
            $0.siteType.maximumCells < $1.siteType.maximumCells
        })
        var followed = try #require(parent.followingSwarm(
            toSiteAt: site.chunk, startingAt: epoch, seed: seed &+ 99
        ))
        let arrived = followed.hive.adultCount

        followed.runDays(30)

        #expect(!followed.hive.isCollapsed, "dead \(followed.clock.day - parent.clock.day % Season.daysPerYear) days after settling")
        #expect(followed.hive.isQueenright)
        #expect(followed.hive.broodCount > 0, "and rearing: \(arrived) arrived, \(followed.hive.adultCount) adults now")
    }

    // MARK: - Absconding

    @Test("Absconding moves the colony and leaves the comb")
    func abscondingMovesHouse() throws {
        var simulation = Fixture.thrivingSimulation(patches: 0)
        for index in 0..<4 {
            simulation.registerPhotograph(
                photoLocalIdentifier: "garden-\(index)", species: Fixture.clover,
                confidence: 0.9, takenAt: epoch
            )
        }
        simulation.runDays(20)
        let site = try nearestSite(simulation)
        let queen = simulation.world.lineage.reigning?.number
        let adults = simulation.hive.adultCount
        let comb = simulation.hive.comb.builtCells
        let day = simulation.clock.day
        let planted = simulation.patches.filter { !$0.isWild }.compactMap(\.cell)
        let provision = Fixture.movingProvision(simulation)
        #expect(comb > 0)

        let moved = simulation.abscond(to: site.chunk)
        #expect(moved)
        let terrain = try #require(simulation.world.terrain)

        // The same colony, somewhere else.
        #expect(simulation.clock.day == day)
        #expect(simulation.hive.adultCount == adults)
        #expect(simulation.hive.broodCount == 0)
        #expect(simulation.hive.comb.builtCells
                == Hive.foundingComb(
                    capacity: simulation.hive.comb.capacity, provisionedFor: provision
                ).builtCells)
        #expect(simulation.world.lineage.reigning?.number == queen)
        #expect(simulation.hive.location.type == site.siteType)
        #expect(terrain.homeChunk.name == site.placeName)
        #expect(terrain.nestFeature == site.feature)

        // The old cavity, with its comb, and nobody in it.
        let left = try #require(terrain.wildColonies.first)
        #expect(left.origin == .abandoned)
        #expect(left.state == .gone)
        #expect(left.combLeft == comb)
        #expect(terrain.cavity(at: left.chunk)?.isFree == true)
        #expect(terrain.cavity(at: left.chunk)?.combLeft == comb)

        // The garden where it was.
        let now = simulation.patches.filter { !$0.isWild }
        #expect(now.compactMap(\.cell).map { $0 + site.chunk.centre } == planted)
        for patch in now {
            #expect(abs(patch.distanceMetres - (patch.cell?.metresFromOrigin ?? -1)) < 0.001)
        }
        #expect(!simulation.wildPatches.isEmpty)
        for patch in simulation.wildPatches {
            #expect(abs(patch.distanceMetres - (patch.cell?.metresFromOrigin ?? -1)) < 0.001)
            #expect(patch.isWithinRange)
        }

        // And it still runs.
        simulation.runDays(5)
        #expect(simulation.hive.adultCount > 0)
    }

    @Test("Absconding needs somewhere to go")
    func abscondingNeedsACavity() {
        var simulation = colony()
        let before = simulation
        let stayed = simulation.abscond(to: .origin)
        let offTheMap = simulation.abscond(to: ChunkCoordinate(q: 30, r: 0))
        #expect(!stayed)
        #expect(!offTheMap)
        #expect(simulation == before, "a refused move changes nothing")
    }

    // MARK: - Beginning again

    @Test("A new colony the spring after takes the old cavity, comb and all")
    func beginningAgainOnOldComb() throws {
        var simulation = Fixture.thrivingSimulation()
        simulation.runDays(120)
        let comb = simulation.hive.comb.builtCells
        kill(&simulation)
        #expect(simulation.hive.isCollapsed)

        let founded = try #require(simulation.settling(
            nil, at: .origin, startingAt: epoch, seed: 77, keepingCalendar: false
        ))

        #expect(founded.clock.day == 0, "next spring")
        #expect(founded.season == .spring)
        #expect(founded.hive.location.type == simulation.hive.location.type)
        #expect(founded.hive.comb.builtCells >= min(comb, founded.hive.comb.capacity) - 1)
        var scratch = IDGenerator()
        #expect(founded.hive.comb.builtCells
                > Hive.newColony(at: founded.hive.location, ids: &scratch).comb.builtCells)
        #expect(founded.world.terrain?.seed == simulation.world.terrain?.seed)
        #expect(founded.world.terrain?.origin == simulation.world.terrain?.origin)
        #expect(founded.world.lineage.generation == simulation.world.lineage.generation + 1)
        #expect(founded.patches.filter { !$0.isWild }.count
                == simulation.patches.filter { !$0.isWild }.count)
        // The garden is still beside the nest, because the nest did not move.
        #expect(founded.patches.filter { !$0.isWild }.compactMap(\.cell)
                == simulation.patches.filter { !$0.isWild }.compactMap(\.cell))
    }

    @Test("A new colony somewhere else leaves the dead one's comb on the map")
    func beginningAgainElsewhere() throws {
        var simulation = Fixture.thrivingSimulation()
        simulation.runDays(120)
        let comb = simulation.hive.comb.builtCells
        kill(&simulation)
        let site = try nearestSite(simulation)

        let founded = try #require(simulation.settling(
            nil, at: site.chunk, startingAt: epoch, seed: 77, keepingCalendar: false
        ))
        let terrain = try #require(founded.world.terrain)
        let left = try #require(terrain.wildColonies.first { $0.origin == .died })

        #expect(left.state == .gone)
        // Summer, autumn and winter went by before the spring it starts in,
        // and an empty cavity loses half its comb each time.
        #expect(left.combLeft < comb)
        #expect(left.combLeft == comb / 2 / 2 / 2 || left.combLeft == 0)
        #expect(terrain.fatesSettledThrough == 0)
        #expect(founded.hive.adultCount > 0)
        #expect(terrain.homeChunk.name == site.placeName)
    }

    // MARK: - Fates

    @Test("The odds are odds")
    func oddsAreProbabilities() {
        for biome in Biome.allCases {
            for season in Season.allCases {
                for site in HiveLocationType.allCases {
                    for established in [false, true] {
                        for state in [WildColonyState.thriving, .quiet] {
                            let odds = WildColonyFates.odds(
                                from: state, through: season, on: biome, in: site,
                                established: established
                            )
                            #expect(odds.thriving >= 0 && odds.quiet >= 0 && odds.gone >= 0)
                            #expect(abs(odds.thriving + odds.quiet + odds.gone - 1) < 1e-9)
                            #expect(odds.state(for: 0) != .gone || odds.gone == 1)
                        }
                        // Gone is gone.
                        let dead = WildColonyFates.odds(
                            from: .gone, through: season, on: biome, in: site,
                            established: established
                        )
                        #expect(dead.gone == 1)
                    }
                }
            }
        }
    }

    @Test("A harder site loses more colonies, and never fewer than none")
    func hazardScalesLoss() {
        let odds = WildColonyOdds(thriving: 0.6, quiet: 0.3)
        let harder = odds.adjusted(byHazard: 2)
        let easier = odds.adjusted(byHazard: 0.5)
        #expect(harder.gone > odds.gone)
        #expect(easier.gone < odds.gone)
        #expect(abs(odds.adjusted(byHazard: 1).gone - odds.gone) < 1e-9)
        // The living keep their proportions.
        #expect(abs(harder.thriving / harder.quiet - 2) < 1e-9)
        #expect(abs((1 - harder.gone) - pow(0.9, 2)) < 1e-9)
    }

    @Test("A season's fates are the same every time they are drawn")
    func fatesAreDeterministic() {
        func map() -> Terrain {
            var terrain = Terrain(seed: 2026)
            for index in 1...12 {
                terrain.record(
                    at: ChunkCoordinate(q: index, r: -index / 2),
                    siteType: .livingTreeCavity, feature: nil,
                    state: index.isMultiple(of: 2) ? .thriving : .quiet,
                    origin: .swarm, queenTitle: nil, generation: 2
                )
            }
            return terrain
        }
        var one = map()
        var two = map()
        var lost = 0
        for year in 0..<6 {
            for season in Season.allCases {
                let first = WildColonySystem.settle(&one, through: season)
                let second = WildColonySystem.settle(&two, through: season)
                #expect(first == second, "year \(year) \(season)")
                lost += first.filter { if case .wildColonyLost = $0 { return true } else { return false } }.count
            }
        }
        #expect(one == two)
        #expect(one.fateSeasons == 24)
        // Six years is a long time for a wild colony. Some are gone, and none
        // came back.
        #expect(lost > 0)
        #expect(lost == one.wildColonies.filter { !$0.isAlive }.count)
    }

    @Test("A dead colony's comb does not last")
    func combDecays() {
        var terrain = Terrain(seed: 1)
        terrain.record(
            at: ChunkCoordinate(q: 1, r: 0), siteType: .livingTreeCavity, feature: nil,
            state: .gone, origin: .died, queenTitle: nil, generation: 1, combLeft: 400
        )
        var comb: [Int] = []
        for _ in 0..<6 {
            WildColonySystem.settle(&terrain, through: .summer)
            comb.append(terrain.wildColonies[0].combLeft)
        }
        #expect(comb == [200, 100, 50, 25, 0, 0])
        // The cavity is still a cavity.
        #expect(terrain.cavity(at: ChunkCoordinate(q: 1, r: 0))?.isFree == true)
    }

    @Test("Colonies on the map do not change the life of the one being played")
    func wildColoniesDoNotTouchTheDice() throws {
        var plain = colony(seed: 11)
        var crowded = colony(seed: 11)
        crowded.mutateWorld { world in
            for index in 1...5 {
                // On ground already known, so nothing is discovered by it.
                world.terrain?.record(
                    at: ChunkCoordinate.origin.neighbours[index],
                    siteType: .livingTreeCavity, feature: nil,
                    state: .thriving, origin: .swarm, queenTitle: nil, generation: 2
                )
            }
        }
        plain.runDays(200)
        crowded.runDays(200)

        #expect(crowded.hive == plain.hive)
        #expect(crowded.patches == plain.patches)
        #expect(crowded.wildPatches == plain.wildPatches)
        #expect(crowded.world.terrain?.discovered == plain.world.terrain?.discovered)
        // And the map did turn over while it ran. The five put there, that
        // is: a swarm the colony threw on the way is a newer arrival.
        #expect((crowded.world.terrain?.fateSeasons ?? 0) >= 2)
        let placed = crowded.world.terrain?.wildColonies.filter { $0.id <= 5 } ?? []
        #expect(placed.count == 5)
        #expect(placed.allSatisfy { $0.seasons >= 2 || !$0.isAlive })
    }
}
