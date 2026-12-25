//
//  WaggleDanceTests.swift
//  FlowerPowerGameTests
//
//  The dances on the comb point where the flowers are.
//

import Foundation
import Testing
@testable import FlowerPowerCore
@testable import FlowerPowerGame

@Suite("The waggle dance")
struct WaggleDanceTests {

    private let epoch = Date(timeIntervalSince1970: 1_700_000_000)

    private func dance(
        bearing: Double, metres: Double = 200, sun: Double = 180, foragers: Int = 5
    ) -> WaggleDance {
        WaggleDance(
            id: EntityID(rawValue: 1), flowerName: "Bramble", isWild: false,
            bearing: bearing, distanceMetres: metres, foragers: foragers, sunAzimuth: sun
        )
    }

    // MARK: - The sun

    @Test("The sun is east at six, south at noon and west at six in the north")
    func northernSun() {
        #expect(DanceFloor.sunAzimuth(hourOfDay: 6, hemisphere: .northern) == 90)
        #expect(DanceFloor.sunAzimuth(hourOfDay: 12, hemisphere: .northern) == 180)
        #expect(DanceFloor.sunAzimuth(hourOfDay: 18, hemisphere: .northern) == 270)
    }

    @Test("In the south it crosses the north instead")
    func southernSun() {
        #expect(DanceFloor.sunAzimuth(hourOfDay: 6, hemisphere: .southern) == 90)
        #expect(DanceFloor.sunAzimuth(hourOfDay: 12, hemisphere: .southern) == 0)
        #expect(DanceFloor.sunAzimuth(hourOfDay: 18, hemisphere: .southern) == 270)
    }

    // MARK: - The map

    @Test("Each of the six neighbours lies where its name says")
    func bearings() throws {
        // `HexCoordinate.directions`: east, south-east, south-west, west,
        // north-west, north-east.
        let expected: [Double] = [90, 150, 210, 270, 330, 30]
        for (step, bearing) in zip(HexCoordinate.directions, expected) {
            let found = try #require(DanceFloor.bearing(to: step))
            #expect(abs(found - bearing) < 0.001, "\(step) lies at \(found), not \(bearing)")
            // And the word the rest of the game uses agrees with the number.
            let word = try #require(HexCoordinate.origin.direction(to: step))
            if bearing == 90 || bearing == 270 {
                #expect(DanceFloor.compass(found) == word)
            }
        }
        #expect(DanceFloor.bearing(to: .origin) == nil)
    }

    @Test("Further along the same line is the same bearing")
    func bearingIgnoresDistance() throws {
        let near = try #require(DanceFloor.bearing(to: HexCoordinate(q: 1, r: -1)))
        let far = try #require(DanceFloor.bearing(to: HexCoordinate(q: 7, r: -7)))
        #expect(abs(near - far) < 0.001)
    }

    // MARK: - The two measurements

    @Test("Waggle time follows the published calibration, and reads back")
    func calibration() {
        #expect(abs(DanceFloor.waggleSeconds(metres: 200) - 0.47191) < 0.0001)
        #expect(abs(DanceFloor.waggleSeconds(metres: 1400) - 2.72791) < 0.0001)
        for metres in [200.0, 600, 1400, 2800] {
            let back = DanceFloor.metres(waggleSeconds: DanceFloor.waggleSeconds(metres: metres))
            #expect(abs(back - metres) < 0.001)
        }
    }

    @Test("The dance's angle is the flowers' angle from the sun")
    func angle() {
        // Flowers due south at noon: fly at the sun, dance straight up.
        #expect(dance(bearing: 180, sun: 180).angleFromVertical == 0)
        // Due west at noon: the sun on your left, the run to the right.
        #expect(dance(bearing: 270, sun: 180).angleFromVertical == 90)
        // Due east at noon: to the left.
        #expect(dance(bearing: 90, sun: 180).angleFromVertical == -90)
        // Across north: 350 from a sun at 10 is 20 to the left, not 340 right.
        #expect(dance(bearing: 350, sun: 10).angleFromVertical == -20)
    }

    @Test("The same flowers are danced at a different angle as the day goes on")
    func turnsWithTheSun() {
        let morning = dance(bearing: 180, sun: DanceFloor.sunAzimuth(hourOfDay: 9, hemisphere: .northern))
        let afternoon = dance(bearing: 180, sun: DanceFloor.sunAzimuth(hourOfDay: 15, hemisphere: .northern))
        #expect(morning.angleFromVertical == 45)
        #expect(afternoon.angleFromVertical == -45)
    }

    // MARK: - Said

    @Test("A dance reads in three steps")
    func reading() {
        let lines = DanceFloor.reading(of: dance(bearing: 220, metres: 1400, sun: 180))
        #expect(lines == [
            "She runs 40° to the right of straight up. On the comb, up stands for the sun.",
            "So the flowers are 40° to the right of the sun: to the south-west.",
            "She waggles for 2.7 seconds each run. That is about 1.4 km.",
        ])
        #expect(DanceFloor.angleOnComb(dance(bearing: 180, sun: 180)) == "straight up")
        #expect(DanceFloor.angleInTheField(dance(bearing: 0, sun: 180)) == "straight away from the sun")
        #expect(DanceFloor.waggleTime(dance(bearing: 0, metres: 200)) == "0.5 seconds")
    }

    @Test("One line for the Nest tab, and how many there are")
    func headline() {
        let one = dance(bearing: 330, metres: 400)
        #expect(DanceFloor.headline(for: one) == "Bramble, 400 m to the north-west")
        #expect(DanceFloor.tally([one]) == "The only dance on the comb. Tap to read it.")
        #expect(DanceFloor.tally([one, one, one]) == "The best followed of 3 dances. Tap to read them.")
    }

    @Test("The compass has eight points and comes round to north again")
    func compass() {
        #expect(DanceFloor.compass(0) == "north")
        #expect(DanceFloor.compass(350) == "north")
        #expect(DanceFloor.compass(22) == "north")
        #expect(DanceFloor.compass(23) == "north-east")
        #expect(DanceFloor.compass(180) == "south")
        #expect(DanceFloor.compass(-90) == "west")
    }

    // MARK: - From the engine

    private func colony() -> Simulation {
        var simulation = Simulation.newGame(
            at: HiveLocation(type: .livingTreeCavity), startingAt: epoch, seed: 42
        )
        simulation.registerPhotograph(
            photoLocalIdentifier: "photo", species: FlowerCatalogue.whiteClover,
            confidence: 0.9, takenAt: epoch
        )
        return simulation
    }

    @Test("A patch the foragers are working is danced for, where it stands")
    func fromTheEngine() throws {
        var simulation = colony()
        var seen: (ColonySnapshot, [WaggleDance])?
        // Thirty days is far more than a colony needs to find a flower two
        // hundred metres from its door.
        for _ in 0..<(30 * SimClock.ticksPerDay) {
            simulation.step()
            let snapshot = simulation.snapshot()
            let dances = DanceFloor.dances(in: snapshot, hemisphere: .northern)
            if !dances.isEmpty {
                seen = (snapshot, dances)
                break
            }
        }
        let (snapshot, dances) = try #require(seen, "nobody danced in thirty days")
        #expect(DanceFloor.quiet(in: snapshot) == nil)

        let every = snapshot.patches + snapshot.wildPatches
        for dance in dances {
            let patch = try #require(every.first { $0.id == dance.id })
            let cell = try #require(patch.cell)
            #expect(dance.bearing == DanceFloor.bearing(to: cell))
            #expect(dance.distanceMetres == patch.distanceMetres)
            #expect(dance.foragers == patch.foragersWorkingIt)
            #expect(dance.foragers > 0)
            #expect(dance.sunAzimuth == DanceFloor.sunAzimuth(hourOfDay: snapshot.hourOfDay, hemisphere: .northern))
        }
        // Best-followed first, and no patch twice.
        #expect(dances.map(\.foragers) == dances.map(\.foragers).sorted(by: >))
        #expect(Set(dances.map(\.id)).count == dances.count)
    }

    @Test("Nobody dances at night, and the floor says why")
    func night() {
        var simulation = colony()
        // To the small hours of some night with foragers committed behind it.
        for _ in 0..<(5 * SimClock.ticksPerDay) { simulation.step() }
        while simulation.clock.hourOfDay != 2 { simulation.step() }
        let snapshot = simulation.snapshot()
        #expect(DanceFloor.dances(in: snapshot, hemisphere: .northern).isEmpty)
        #expect(DanceFloor.quiet(in: snapshot) == "It is night. Nobody dances for flowers nobody can fly to.")
    }
}
