import Testing
import Foundation
@testable import FlowerPowerCore
@testable import FlowerPowerGame

/// Phase 3 as the app reaches it: through the store.
///
/// The engine's own tests say what settling on a site does to a colony. These
/// say that the store hands over to the new colony cleanly, saves it, shows
/// the map it left on, and refuses a move it cannot make without changing
/// anything.
@Suite("Colonising, through the store")
@MainActor
struct ColonisingStoreTests {

    private let epoch = Date(timeIntervalSince1970: 1_700_000_000)

    private func makeStore(
        _ arrange: (inout Simulation) -> Void = { _ in }
    ) -> (GameStore, InMemoryPersistence) {
        var simulation = Simulation.newGame(
            at: HiveLocation(type: .livingTreeCavity), startingAt: epoch, seed: 21
        )
        for index in 0..<3 {
            simulation.registerPhotograph(
                photoLocalIdentifier: "photo-\(index)", species: FlowerCatalogue.whiteClover,
                confidence: 0.9, takenAt: epoch
            )
        }
        arrange(&simulation)
        let persistence = InMemoryPersistence()
        let store = GameStore(simulation: simulation, persistence: persistence, clock: { self.epoch })
        return (store, persistence)
    }

    private func swarm(_ simulation: inout Simulation) {
        guard let queen = simulation.world.hive.queen else { return }
        let workers = (0..<30).map { index in
            Bee(id: EntityID(rawValue: UInt64(80_000 + index)), kind: .worker,
                stage: .adult, daysInStage: 20)
        }
        simulation.world.lastSwarm = DepartedSwarm(
            day: simulation.clock.day, queen: queen, workers: workers,
            genetics: simulation.world.hive.genetics, honeyCarried: 4,
            queenNumber: simulation.world.lineage.reigning?.number
        )
    }

    @Test("Following a swarm to a site puts the player in the new colony, on the same map")
    func followToSite() throws {
        let (store, _) = makeStore { self.swarm(&$0) }
        let before = store.simulationForTransfer
        let changes = store.colonyChanges
        let site = try #require(store.siteOptions().first)
        #expect(store.snapshot.departedSwarm != nil)

        #expect(store.followSwarm(toSiteAt: site.chunk))

        let terrain = try #require(store.snapshot.terrain)
        #expect(store.colonyChanges == changes + 1)
        #expect(store.snapshot.departedSwarm == nil)
        #expect(store.snapshot.nest.siteType == site.siteType)
        #expect(terrain.homeName == site.placeName)
        #expect(terrain.nestFeature == site.feature)
        #expect(store.snapshot.status.isAlive)

        // The colony that stayed is on the map the player now sees.
        let left = try #require(terrain.colonies.first)
        #expect(left.colony?.origin == .stayedBehind)
        #expect(left.placeName == before.world.terrain?.homeChunk.name)
        #expect(abs(left.distanceMetres - site.distanceMetres) < 0.001)

        // And the flowers are back there with it.
        #expect(store.snapshot.patches.count == 3)
        #expect(terrain.garden.allSatisfy { $0.patchID == nil })
        for patch in store.snapshot.patches {
            #expect(patch.distanceMetres > 1_000)
        }
    }

    @Test("A move that cannot be made changes nothing")
    func refusedMovesChangeNothing() {
        let (store, _) = makeStore { self.swarm(&$0) }
        let before = store.simulationForTransfer
        let changes = store.colonyChanges
        let nowhere = ChunkCoordinate(q: 40, r: 0)

        #expect(!store.followSwarm(toSiteAt: nowhere))
        #expect(!store.followSwarm(toSiteAt: .origin))
        #expect(!store.relocateHive(toSiteAt: nowhere))
        #expect(!store.beginAgain(atSiteAt: nowhere))
        #expect(!store.beginAgain(atSiteAt: .origin), "the colony in it is alive")

        #expect(store.simulationForTransfer == before)
        #expect(store.colonyChanges == changes)
    }

    @Test("Staying lets the swarm settle on the map; giving it away does not")
    func stayingAndGiving() throws {
        let (stayed, _) = makeStore { self.swarm(&$0) }
        stayed.letSwarmGo()
        #expect(stayed.snapshot.departedSwarm == nil)
        let settled = try #require(stayed.snapshot.terrain?.colonies.first)
        #expect(settled.colony?.origin == .swarm)
        #expect(settled.colony?.state == .quiet)

        let (gave, _) = makeStore { self.swarm(&$0) }
        gave.giveSwarmAway()
        #expect(gave.snapshot.departedSwarm == nil)
        #expect(gave.snapshot.terrain?.colonies.isEmpty == true)
    }

    @Test("A dead colony is offered its own cavity, and beginning again there keeps the map")
    func beginAgainOnTheSameGround() throws {
        let (store, _) = makeStore { simulation in
            simulation.world.hive.comb = Comb(workerCells: 300, droneCells: 40, capacity: 4_000)
            simulation.world.hive.bees.removeAll()
        }
        #expect(!store.snapshot.status.isAlive)
        let seed = store.simulationForTransfer.world.terrain?.seed
        let options = store.siteOptions()
        let own = try #require(options.first)
        #expect(own.isPresentNest)
        #expect(own.combLeft == 340)
        #expect(options.count > 1, "and somewhere else to go as well")

        #expect(store.beginAgain(atSiteAt: .origin))

        #expect(store.snapshot.status.isAlive)
        #expect(store.snapshot.day == 0)
        #expect(store.snapshot.nest.builtCells >= 300)
        #expect(store.simulationForTransfer.world.terrain?.seed == seed)
        #expect(store.snapshot.patches.count == 3, "the garden is still beside the nest")
        #expect(store.snapshot.terrain?.garden.filter { $0.patchID != nil }.count == 3)
        #expect(store.siteOptions().first?.isPresentNest == false, "alive again")
    }

    @Test("Absconding to a site moves the colony the player has")
    func abscondToSite() throws {
        let (store, _) = makeStore()
        let changes = store.colonyChanges
        let queen = store.simulationForTransfer.world.lineage.reigning?.number
        let site = try #require(store.siteOptions().first)

        #expect(store.relocateHive(toSiteAt: site.chunk))

        #expect(store.colonyChanges == changes, "the same colony, so nothing is reset")
        #expect(store.simulationForTransfer.world.lineage.reigning?.number == queen)
        #expect(store.snapshot.nest.siteType == site.siteType)
        #expect(store.snapshot.terrain?.homeName == site.placeName)
        let left = try #require(store.snapshot.terrain?.sites.first { $0.past == .abandoned })
        #expect(left.isFree)
    }

    @Test("A swarm somebody sent settles on the player's own map")
    func adoptOnTheMap() throws {
        let (store, _) = makeStore { self.swarm(&$0) }
        let share = try #require(store.shareSwarm(from: "Ada"))
        store.giveSwarmAway()
        let site = try #require(store.siteOptions().first)

        #expect(store.adoptSwarm(share, atSiteAt: site.chunk))

        #expect(store.snapshot.terrain?.homeName == site.placeName)
        #expect(store.snapshot.terrain?.colonies.contains { $0.colony?.origin == .stayedBehind } == true)
        #expect(store.snapshot.status.isAlive)
    }
}
