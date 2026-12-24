import Foundation
import Testing
@testable import FlowerPowerCore

/// The way back to a colony that was left: it throws a swarm, and the swarm
/// can be gone with.
///
/// Three promises.
///
/// **A wild colony swarms when the engine's own colonies do.** On a day in
/// the part of spring or summer they were measured swarming in, with the
/// chance they were measured swarming at, and by a draw that comes out the
/// same on every device.
///
/// **Going with it is following a swarm.** The colony being played stays on
/// the map, the new one keeps the calendar, and it lives.
///
/// **Not going with it changes nothing about the colony being played.** The
/// swarm takes a cavity on ground already known and lifts no fog.
@Suite("Wild swarms")
struct WildSwarmTests {

    // MARK: - Fixtures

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

    /// Puts a colony on the map next door and has it throw a swarm today.
    private func withWildSwarm(
        _ simulation: Simulation,
        at chunk: ChunkCoordinate = ChunkCoordinate.origin.neighbours[2]
    ) throws -> Simulation {
        var simulation = simulation
        let day = simulation.clock.day
        simulation.mutateWorld { world in
            guard let parent = world.terrain?.record(
                at: chunk, siteType: .livingTreeCavity, feature: nil,
                state: .thriving, origin: .stayedBehind, queenTitle: "Queen II", generation: 2
            ) else { return }
            world.offerSwarm(from: parent, on: day)
        }
        try #require(simulation.wildSwarm != nil)
        return simulation
    }

    private func isSettled(_ event: SimEvent) -> Bool {
        if case .swarmSettled = event { return true } else { return false }
    }

    // MARK: - When they swarm

    @Test("The chances are chances, and nothing swarms that is dead or in winter")
    func chancesAreProbabilities() {
        for biome in Biome.allCases {
            for established in [false, true] {
                #expect(WildColonyFates.swarmTable(for: biome, established: established).count == 8)
                for season in Season.allCases {
                    for state in [WildColonyState.thriving, .quiet, .gone] {
                        let chance = WildColonyFates.swarmChance(
                            from: state, through: season, on: biome, established: established
                        )
                        #expect((0...1).contains(chance))
                        if state == .gone { #expect(chance == 0) }
                        if WildColonyFates.swarmWindow(in: season) == nil {
                            #expect(chance == 0, "\(biome) \(season): a chance and no days to take it on")
                        }
                    }
                }
            }
        }
        #expect(WildColonyFates.swarmWindow(in: .winter) == nil)
        #expect(WildColonyFates.swarmWindow(in: .summer) != nil)
        for season in Season.allCases {
            if let window = WildColonyFates.swarmWindow(in: season) {
                #expect(window.lowerBound >= 0)
                #expect(window.upperBound < Season.daysPerSeason)
            }
        }
        #expect(WildColonyFates.swarmWorkers > 20)
    }

    @Test("A colony has one day a season to swarm on, inside the days they swarm, the same every time")
    func swarmDaysAreDrawnOnce() {
        var terrain = Terrain(seed: 2026)
        for index in 1...40 {
            let colony = terrain.record(
                at: ChunkCoordinate(q: index, r: -index / 2),
                siteType: .livingTreeCavity, feature: nil,
                state: .thriving, origin: .swarm, queenTitle: nil, generation: 2
            )
            _ = colony
        }
        // Established, so the chance is the one for a colony that has
        // wintered.
        for index in terrain.wildColonies.indices { terrain.wildColonies[index].seasons = 5 }

        var swarmed = 0
        for (round, season) in Season.allCases.enumerated() {
            terrain.fateSeasons = round
            let window = WildColonyFates.swarmWindow(in: season)
            for colony in terrain.wildColonies {
                let days = (0..<Season.daysPerSeason).filter { day in
                    WildColonySystem.swarms(colony, on: round * Season.daysPerSeason + day, of: terrain)
                }
                #expect(days.count <= 1, "\(season): colony \(colony.id) swarmed on \(days)")
                if let day = days.first {
                    #expect(window?.contains(day) == true, "\(season) day \(day)")
                    swarmed += 1
                    // Asked again, the same answer.
                    #expect(WildColonySystem.swarms(
                        colony, on: round * Season.daysPerSeason + day, of: terrain
                    ))
                }
            }
        }
        // Forty established, thriving colonies do not all sit a year out,
        // and do not all go.
        #expect(swarmed > 0)
        #expect(swarmed < 40 * 2)
    }

    @Test("A colony does not swarm in the season it went on the map, or once it is gone")
    func newAndDeadColoniesDoNotSwarm() {
        var terrain = Terrain(seed: 7)
        let fresh = terrain.record(
            at: ChunkCoordinate(q: 1, r: 0), siteType: .livingTreeCavity, feature: nil,
            state: .thriving, origin: .stayedBehind
        )
        var dead = terrain.record(
            at: ChunkCoordinate(q: 2, r: 0), siteType: .livingTreeCavity, feature: nil,
            state: .gone, origin: .died
        )
        dead.seasons = 6
        for round in 0..<8 {
            terrain.fateSeasons = round
            for day in 0..<Season.daysPerYear {
                #expect(!WildColonySystem.swarms(fresh, on: day, of: terrain))
                #expect(!WildColonySystem.swarms(dead, on: day, of: terrain))
            }
        }
    }

    @Test("A colony on the map throws a swarm in the end, and it is put on offer")
    func aWildColonySwarms() throws {
        var simulation = colony(seed: 11)
        simulation.mutateWorld { world in
            for index in 0..<6 {
                world.terrain?.record(
                    at: ChunkCoordinate.origin.neighbours[index],
                    siteType: .livingTreeCavity, feature: nil,
                    state: .thriving, origin: .swarm, queenTitle: nil, generation: 2
                )
            }
            for index in (world.terrain?.wildColonies ?? []).indices {
                world.terrain?.wildColonies[index].seasons = 5
            }
        }

        var thrown: [(day: Int, place: String)] = []
        var days = 0
        while thrown.isEmpty, days < 2 * Season.daysPerYear {
            for event in simulation.stepDay() {
                if case .wildColonySwarmed(let place) = event {
                    thrown.append((simulation.clock.day, place))
                }
            }
            days += 1
        }
        let first = try #require(thrown.first, "six thriving colonies and no swarm in two years")
        let offer = try #require(simulation.wildSwarm)
        let terrain = try #require(simulation.world.terrain)

        #expect(terrain.generator.chunk(at: offer.chunk).name == first.place)
        #expect(offer.workers == WildColonyFates.swarmWorkers)
        #expect(offer.generation == 3)
        // The colony it left is still there, as it was: the fates already
        // count the swarming.
        let parent = try #require(terrain.wildColonies.first { $0.id == offer.colonyID })
        #expect(parent.isAlive)
        #expect(parent.chunk == offer.chunk)
        // And it left in the days they leave in.
        let season = Season(day: offer.day)
        let window = try #require(WildColonyFates.swarmWindow(in: season))
        #expect(window.contains(offer.day % Season.daysPerSeason))

        // The snapshot says so.
        let shown = try #require(simulation.snapshot().terrain?.wildSwarm)
        #expect(shown.placeName == first.place)
        #expect(shown.chunk == offer.chunk)
        #expect(shown.daysLeft <= simulation.config.swarmLingerDays)
    }

    // MARK: - Nobody goes with it

    @Test("A swarm nobody goes with takes a cavity near its colony, on ground already known")
    func anUnfollowedSwarmSettles() throws {
        var simulation = try withWildSwarm(colony())
        let offer = try #require(simulation.wildSwarm)
        let known = try #require(simulation.world.terrain?.discovered)

        let released = simulation.releaseWildSwarm()
        let event = try #require(released)
        #expect(isSettled(event))

        let terrain = try #require(simulation.world.terrain)
        #expect(terrain.swarmOnOffer == nil)
        #expect(terrain.discovered == known, "it lifted fog")
        let settled = try #require(terrain.wildColonies.last)
        #expect(settled.origin == .wildSwarm)
        #expect(settled.state == .quiet)
        #expect(settled.generation == 3)
        #expect(settled.queenTitle == "Queen II")
        #expect(known.contains(settled.chunk))
        #expect(settled.chunk != .origin)
        #expect(settled.chunk != offer.chunk)
        #expect((settled.chunk.centre - offer.chunk.centre).metresFromOrigin <= World.swarmRange)

        // Nothing left to let go.
        let again = simulation.releaseWildSwarm()
        #expect(again == nil)
    }

    @Test("It does not hang for ever, and it does not touch the colony being played")
    func aLingeringSwarmSettlesAndChangesNothing() throws {
        var plain = colony(seed: 11)
        var offered = try withWildSwarm(colony(seed: 11))
        let linger = offered.config.swarmLingerDays

        plain.runDays(linger - 1)
        offered.runDays(linger - 1)
        #expect(offered.wildSwarm != nil, "still there to go with")

        plain.runDays(3)
        offered.runDays(3)
        #expect(offered.world.terrain?.wildColonies.contains { $0.origin == .wildSwarm } == true)

        #expect(offered.hive == plain.hive)
        #expect(offered.patches == plain.patches)
        #expect(offered.wildPatches == plain.wildPatches)
        #expect(offered.world.terrain?.discovered == plain.world.terrain?.discovered)
    }

    @Test("One swarm is on offer at a time")
    func aSecondSwarmSettlesTheFirst() throws {
        var simulation = try withWildSwarm(colony())
        let first = try #require(simulation.wildSwarm)
        let day = simulation.clock.day

        simulation.mutateWorld { world in
            guard let other = world.terrain?.record(
                at: ChunkCoordinate.origin.neighbours[5], siteType: .livingTreeCavity,
                feature: nil, state: .thriving, origin: .swarm
            ) else { return }
            world.offerSwarm(from: other, on: day)
        }

        let second = try #require(simulation.wildSwarm)
        #expect(second.colonyID != first.colonyID)
        #expect(second.chunk == ChunkCoordinate.origin.neighbours[5])
        #expect(simulation.world.terrain?.wildColonies.contains { $0.origin == .wildSwarm } == true)
    }

    // MARK: - Going with it

    @Test("Going with it founds the next colony on the same map, on the same day")
    func followingAWildSwarm() throws {
        var present = colony()
        present.runDays(100)
        present = try withWildSwarm(present)
        let offer = try #require(present.wildSwarm)
        let oldHome = try #require(present.world.terrain?.homeChunk)
        let parentPlace = try #require(present.world.terrain?.generator.chunk(at: offer.chunk).name)

        let options = present.wildSwarmSiteOptions()
        let site = try #require(options.first)
        let followed = try #require(present.followingWildSwarm(
            toSiteAt: site.chunk, startingAt: epoch, seed: 5
        ))
        let terrain = try #require(followed.world.terrain)

        // The same country and the same day.
        #expect(terrain.homeChunk.name == site.placeName)
        #expect(followed.hive.location.type == site.siteType)
        #expect(followed.clock.day == present.clock.day % Season.daysPerYear)
        #expect(followed.season == present.season)

        // The swarm's bees, set up as a founding colony is, and the next in
        // the player's line.
        #expect(followed.hive.adultCount == offer.workers + 1)
        #expect(followed.hive.queenIsMated)
        // With as long left as the bees in a swarm have, and not all the
        // same: a swarm whose bees all die in one week dies with them.
        let span = Double(WorkerPhysiology.summer.lifespanDays)
        let daysLeft = followed.hive.bees.filter { $0.kind == .worker }
            .map { Int($0.effectiveLifespanDays) - $0.daysInStage }
        let most = try #require(WildColonyFates.swarmDaysLeft.last)
        #expect(daysLeft.allSatisfy { $0 >= 1 && Double($0) <= span })
        #expect(daysLeft.max() == min(Int(span), most))
        #expect(Set(daysLeft).count > 10)
        #expect(WildColonyFates.swarmDaysLeft == WildColonyFates.swarmDaysLeft.sorted())
        #expect(WildColonyFates.swarmDaysLeft.count == 20)
        #expect(followed.hive.comb.builtCells
                == Hive.foundingComb(capacity: followed.hive.comb.capacity).builtCells)
        #expect(followed.world.lineage.generation == present.world.lineage.generation + 1)
        #expect(followed.wildSwarm == nil)

        // The colony that was being played is on the map, and so is the one
        // the swarm came from.
        let left = try #require(terrain.wildColonies.last { $0.origin == .stayedBehind })
        #expect(terrain.generator.chunk(at: left.chunk).name == oldHome.name)
        #expect(left.isAlive)
        let parent = try #require(terrain.wildColonies.first { $0.id == offer.colonyID })
        #expect(terrain.generator.chunk(at: parent.chunk).name == parentPlace)
        #expect(parent.isAlive)

        // The same swarm to the same place is the same colony.
        let again = try #require(present.followingWildSwarm(
            toSiteAt: site.chunk, startingAt: epoch, seed: 5
        ))
        #expect(again.hive == followed.hive)
        #expect(again.world.terrain == followed.world.terrain)
    }

    @Test("Where it can settle is measured from the colony it left")
    func sitesAreInReachOfTheParent() throws {
        // Six parishes east, which is where a colony left two moves ago
        // might be: past what a swarm of this nest's own could reach, so
        // most of what is in its reach is out of the nest's.
        let far = ChunkCoordinate(q: 6, r: 0)
        var present = colony()
        present.mutateWorld { world in
            world.terrain?.discover(far)
            for neighbour in far.neighbours { world.terrain?.discover(neighbour) }
        }
        present = try withWildSwarm(present, at: far)

        let options = present.wildSwarmSiteOptions()
        #expect(options.count >= Simulation.fewestSiteOptions)
        for option in options {
            #expect(option.chunk != .origin)
            #expect(option.chunk != far)
            #expect((option.chunk.centre - far.centre).metresFromOrigin <= World.swarmRange)
            // Said from where the player is.
            #expect(abs(option.distanceMetres - option.chunk.centre.metresFromOrigin) < 0.001)
        }
        #expect(options.map(\.distanceMetres) == options.map(\.distanceMetres).sorted())
        let beyond = try #require(
            options.first { $0.distanceMetres > World.swarmRange },
            "nothing on offer that only the far colony could reach"
        )

        // A swarm of this nest's own could not go there. This one can.
        #expect(present.settling(
            nil, at: beyond.chunk, startingAt: epoch, seed: 1, keepingCalendar: true
        ) == nil)
        let followed = try #require(present.followingWildSwarm(
            toSiteAt: beyond.chunk, startingAt: epoch, seed: 1
        ))
        #expect(followed.world.terrain?.homeChunk.name == beyond.placeName)

        // And nothing out of its reach.
        #expect(present.followingWildSwarm(
            toSiteAt: ChunkCoordinate.origin.neighbours[3], startingAt: epoch, seed: 1
        ) == nil, "the nest's own doorstep, seven parishes from the swarm")
        #expect(present.followingWildSwarm(toSiteAt: far, startingAt: epoch, seed: 1) == nil)
        #expect(present.followingWildSwarm(toSiteAt: .origin, startingAt: epoch, seed: 1) == nil)
    }

    @Test("There is nothing to go with when no colony has swarmed")
    func nothingToFollow() throws {
        let present = colony()
        let site = try #require(present.siteOptions().first)
        #expect(present.wildSwarm == nil)
        #expect(present.wildSwarmSiteOptions().isEmpty)
        #expect(present.followingWildSwarm(toSiteAt: site.chunk, startingAt: epoch, seed: 1) == nil)
    }

    @Test("A swarm of the colony's own that was waiting is let go first")
    func ownSwarmIsReleasedFirst() throws {
        var present = try withWildSwarm(colony())
        let queen = try #require(present.hive.queen)
        let day = present.clock.day
        present.mutateWorld { world in
            world.lastSwarm = DepartedSwarm(
                day: day, queen: queen,
                workers: (0..<30).map { index in
                    Bee(id: EntityID(rawValue: UInt64(60_000 + index)), kind: .worker,
                        stage: .adult, daysInStage: 25)
                },
                genetics: world.hive.genetics, honeyCarried: 4,
                queenNumber: world.lineage.reigning?.number
            )
        }
        // Somewhere the waiting swarm cannot have taken: it settles on
        // ground nobody knew.
        let site = try #require(present.wildSwarmSiteOptions().first { $0.isKnownGround })
        let followed = try #require(present.followingWildSwarm(
            toSiteAt: site.chunk, startingAt: epoch, seed: 3
        ))
        #expect(followed.world.lastSwarm == nil)
        #expect(followed.world.terrain?.wildColonies.contains { $0.origin == .swarm } == true)
        #expect(followed.world.terrain?.wildColonies.contains { $0.origin == .stayedBehind } == true)
    }

    @Test("A swarm that is let go on the way never takes the cavity the player chose")
    func theChosenCavityIsKept() throws {
        var present = try withWildSwarm(colony())
        let queen = try #require(present.hive.queen)
        let day = present.clock.day
        present.mutateWorld { world in
            world.lastSwarm = DepartedSwarm(
                day: day, queen: queen,
                workers: (0..<30).map { index in
                    Bee(id: EntityID(rawValue: UInt64(60_000 + index)), kind: .worker,
                        stage: .adult, daysInStage: 25)
                },
                genetics: world.hive.genetics, honeyCarried: 4,
                queenNumber: world.lineage.reigning?.number
            )
        }

        // Going with the wild swarm, wherever: the colony's own goes
        // somewhere else.
        let wild = present.wildSwarmSiteOptions()
        #expect(!wild.isEmpty)
        for site in wild {
            let followed = present.followingWildSwarm(
                toSiteAt: site.chunk, startingAt: epoch, seed: 3
            )
            #expect(followed != nil, "\(site.placeName) was taken on the way")
            #expect(followed?.world.terrain?.homeChunk.name == site.placeName)
        }

        // Going with the colony's own, wherever: the wild one goes
        // somewhere else.
        let own = present.siteOptions()
        #expect(!own.isEmpty)
        for site in own {
            let followed = present.followingSwarm(
                toSiteAt: site.chunk, startingAt: epoch, seed: 3
            )
            #expect(followed != nil, "\(site.placeName) was taken on the way")
            #expect(followed?.wildSwarm == nil)
        }
    }

    @Test("Going anywhere else settles a swarm that was on offer")
    func leavingSettlesTheOffer() throws {
        var present = try withWildSwarm(colony())
        present.mutateWorld { world in world.hive.bees.removeAll() }
        let site = try #require(present.siteOptions(includingPresentNest: true).last)

        let begun = try #require(present.settling(
            nil, at: site.chunk, startingAt: epoch, seed: 9, keepingCalendar: false
        ))
        #expect(begun.wildSwarm == nil)
        // It went on the map before the year turned, so it has been through
        // the seasons since: there or gone, but recorded.
        #expect(begun.world.terrain?.wildColonies.contains { $0.origin == .wildSwarm } == true)
    }

    @Test("A swarm that is gone with lives", arguments: [42, 1001] as [UInt64])
    func aFollowedWildSwarmLives(seed: UInt64) throws {
        var present = colony(seed: seed, patches: 9)
        present.runDays(100)
        present = try withWildSwarm(present)

        // The roomiest cavity on offer, as a player reading the bars would.
        let site = try #require(present.wildSwarmSiteOptions().max {
            $0.siteType.maximumCells < $1.siteType.maximumCells
        })
        var followed = try #require(present.followingWildSwarm(
            toSiteAt: site.chunk, startingAt: epoch, seed: seed &+ 99
        ))
        // Never, on any day of two months: a made swarm used to pass
        // through a week with nobody in it but the queen, and come out the
        // other side looking well.
        var fewest = followed.hive.adultCount
        for day in 1...60 {
            followed.runDays(1)
            fewest = min(fewest, followed.hive.adultCount)
            #expect(!followed.hive.isCollapsed, "collapsed \(day) days after settling")
            if followed.hive.isCollapsed { break }
        }
        #expect(fewest >= 5, "down to \(fewest) adults")
        #expect(followed.hive.isQueenright)
        #expect(followed.hive.broodCount > 0)
    }

    // MARK: - The map

    @Test("A swarm on offer survives a save and moves with the map")
    func theOfferIsSavedAndMoves() throws {
        let simulation = try withWildSwarm(colony())
        var terrain = try #require(simulation.world.terrain)
        let offer = try #require(terrain.swarmOnOffer)

        let data = try JSONEncoder().encode(terrain)
        #expect(try JSONDecoder().decode(Terrain.self, from: data) == terrain)

        // A map written before there were such swarms has none.
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "swarmOnOffer")
        let older = try JSONDecoder().decode(
            Terrain.self, from: JSONSerialization.data(withJSONObject: object)
        )
        #expect(older.swarmOnOffer == nil)
        #expect(older.wildColonies == terrain.wildColonies)

        let move = ChunkCoordinate(q: 1, r: 1)
        terrain.recentre(on: move)
        #expect(terrain.swarmOnOffer?.chunk
                == ChunkCoordinate(q: offer.chunk.q - move.q, r: offer.chunk.r - move.r))
        #expect(terrain.swarmOnOffer?.chunk
                == terrain.wildColonies.first { $0.id == offer.colonyID }?.chunk)
    }
}
