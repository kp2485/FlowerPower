import Foundation
@testable import FlowerPowerCore

/// Fixed epoch so every test starts from the same instant.
let epoch = Date(timeIntervalSince1970: 1_700_000_000)

extension Date {
    /// Real time equivalent of `days` simulated days at the default tick rate.
    static func afterSimulated(days: Double, from start: Date = epoch) -> Date {
        start.addingTimeInterval(days * Double(SimClock.ticksPerDay) * 300)
    }

    static func afterSimulated(hours: Double, from start: Date = epoch) -> Date {
        start.addingTimeInterval(hours * 300)
    }
}

enum Fixture {

    /// The standard settings with the 24-bee founding colony the game began
    /// with until 2026-12-25.
    ///
    /// For scenarios that are *about* a small colony: a seed that reproduces
    /// sixty bees coming through winter, a colony too small to divide. They
    /// say so by asking for this, where they used to get it by default.
    static var smallSwarm: SimulationConfig {
        var config = SimulationConfig.standard
        config.foundingWorkers = Hive.foundingWorkerCount
        return config
    }

    // The real catalogue entries. Fixtures used to be stand-ins with
    // hand-picked richness numbers, which meant the tests were exercising a
    // forage model no player would ever meet — and could not see anything the
    // taxonomy or the corolla depths did.
    static let clover = FlowerCatalogue.whiteClover
    static let heather = FlowerCatalogue.heather
    static let crocus = FlowerCatalogue.crocus

    /// A plausible British year rather than a convenient handful.
    ///
    /// Willow for the spring pollen, hawthorn and clover for the spring and
    /// summer nectar, bramble through high summer, heather on the moor, ivy
    /// last of all. The long-run tests used to draw from clover, heather and
    /// crocus, which looks like a spread and is not: crocus has a 12 mm
    /// perianth tube and yields a honey bee no nectar at all, so spring came
    /// down to clover alone and the colony was measured through a famine it
    /// would never meet in the game.
    static let palette: [FlowerSpecies] = [
        FlowerCatalogue.willow,
        FlowerCatalogue.hawthorn,
        FlowerCatalogue.whiteClover,
        FlowerCatalogue.bramble,
        FlowerCatalogue.heather,
        FlowerCatalogue.ivy
    ]

    /// A colony with plentiful forage close to hand, so tests that are not
    /// about scarcity are not accidentally about scarcity.
    /// How many workers' worth of a founding colony's start `simulation`
    /// would arrive with if it moved house now.
    static func movingProvision(_ simulation: Simulation) -> Int {
        SimulationConfig.provision(
            forSwarmOf: simulation.hive.adultWorkerCount,
            per: simulation.config.moveProvisionWorkers
        )
    }

    static func thrivingSimulation(
        patches: Int = 14,
        distance: Double = 300,
        config: SimulationConfig = .standard,
        seed: UInt64 = 42,
        locationType: HiveLocationType = .livingTreeCavity,
        drawnComb: Int = 260
    ) -> Simulation {
        var simulation = Simulation.newGame(
            at: HiveLocation(type: locationType),
            startingAt: epoch,
            config: config,
            seed: seed
        )

        // Give it comb an established colony would have drawn. A founding
        // colony has only 66 cells, and a test that then adds a few hundred
        // units of honey fills every one — leaving the queen nowhere to lay and
        // the foragers nowhere to put nectar. That is real behaviour (a
        // honey-bound colony), but it is not what most of these tests are for.
        //
        // Never more than the cavity holds. An open branch holds 200 cells
        // and this used to put 297 in it; the tests that noticed only passed
        // because a 24-bee colony lost comb it could not keep.
        //
        // And never less than the colony was founded with. A swarm of ten
        // thousand arrives to 451 cells, and cutting that to 297 left it
        // honey-bound: with seed 4,040 it brought nothing in from the ninth
        // day on, which is not a thriving colony and made a test about
        // foraging pass or fail on nothing.
        let capacity = locationType.maximumCells
        let founded = simulation.hive.comb
        let workerCells = max(min(drawnComb, capacity * 7 / 8), founded.cells[.worker, default: 0])
        let droneCells = min(max(drawnComb / 7, founded.cells[.drone, default: 0]), capacity - workerCells)
        simulation.mutateWorld { world in
            world.hive.comb = Comb(
                workerCells: workerCells,
                droneCells: droneCells,
                capacity: capacity
            )
        }

        // A garden and nothing more. Since 2026-12-24 a photograph of clover
        // puts a meadow on the map if there is none, with its own stands on
        // it, and these tests are about the fourteen flowers planted here.
        // `LivingWorldTests` is where that is tested.
        simulation.config.photographsFindGround = false
        for index in 0..<patches {
            simulation.registerPhotograph(
                photoLocalIdentifier: "photo-\(index)",
                species: clover,
                confidence: 0.9,
                takenAt: epoch
            )
            simulation.setDistance(distance, forPatchAt: index)
        }
        simulation.config.photographsFindGround = config.photographsFindGround

        return simulation
    }

    /// A colony with no forage at all.
    /// A colony with nothing at all to work.
    ///
    /// The country has to be taken away by hand since Phase 2: a founding
    /// colony now knows seven parishes and the wild stands in them are real
    /// patches. Every test built on this one is about the handful of flowers
    /// it plants itself — which patch the dance picks, what a distance is
    /// worth — and a hedge two parishes over competing for the same foragers
    /// would make each of them a measurement of something else.
    static func barrenSimulation(seed: UInt64 = 7) -> Simulation {
        var simulation = Simulation.newGame(
            at: HiveLocation(type: .livingTreeCavity), startingAt: epoch, seed: seed
        )
        simulation.mutateWorld { $0.removeWildPatches() }
        // And no country arriving with a photograph either: see above.
        simulation.config.photographsFindGround = false
        return simulation
    }
}

extension Simulation {

    /// Test hook: a registered patch stands at the nominal distance, and
    /// several tests need to control it precisely.
    mutating func setDistance(_ metres: Double, forPatchAt index: Int) {
        guard world.patches.indices.contains(index) else { return }
        world.patches[index].distanceMetres = metres
    }

    var totalRemainingNectar: Double {
        patches.reduce(0) { $0 + $1.remainingNectar }
    }

    var totalRemainingPollen: Double {
        patches.reduce(0) { $0 + $1.remainingPollen }
    }

    /// Runs `days` simulated days by stepping, so tests do not have to reason
    /// about the real-time mapping.
    @discardableResult
    mutating func runDays(_ days: Int) -> CatchUpReport {
        var report = CatchUpReport()
        for _ in 0..<(days * SimClock.ticksPerDay) {
            for event in step() { report.record(event) }
            report.ticksSimulated += 1
        }
        return report
    }

    /// Steps until the simulated clock reaches the given hour of day.
    mutating func runUntilHour(_ hour: Int) {
        var guardrail = 0
        while clock.hourOfDay != hour && guardrail < 1000 {
            _ = step()
            guardrail += 1
        }
    }

    /// Forces settled, benign conditions so a test can isolate one mechanism
    /// from the weather.
    mutating func forceWeather(
        sky: Sky = .clear,
        temperature: Double = 22,
        humidity: Double = 0.5,
        wind: Double = 1
    ) {
        world.weather = Weather(
            sky: sky,
            temperatureCelsius: temperature,
            humidity: humidity,
            windSpeed: wind
        )
    }

    /// Direct world access for arranging test preconditions.
    /// Places the colony on a given simulated day without living through it.
    ///
    /// Only the clock moves — no systems run — so this is for tests about how
    /// a given day *reads* rather than about how a colony gets there.
    mutating func setDay(_ day: Int) {
        while clock.day < day { clock.commitTick() }
    }

    mutating func mutateWorld(_ body: (inout World) -> Void) {
        body(&world)
    }

    /// Pretends the colony has been taking in nectar hard for a week, so
    /// flow-gated behaviour — comb building especially — can be tested without
    /// having to simulate a whole spring first.
    mutating func simulateNectarFlow() {
        let perDay = Double(world.hive.adultCount) * config.flowThresholdPerBee * 3
        world.recentNectarIntake = Array(repeating: perDay, count: World.intakeWindow)
        world.todayNectarIntake = perDay
    }
}
