//
//  WaggleDance.swift
//  FlowerPowerGame
//
//  The dances on the comb, worked out from where the bees are flying.
//
//  A forager back from a good patch dances on the vertical comb, in the dark,
//  and the dance is a map. She runs a short straight line waggling her
//  abdomen, loops back, runs it again, loops back the other way. The angle of
//  the straight run from straight up is the angle of the flowers from the
//  sun; how long she waggles is how far they are. Karl von Frisch read it and
//  got a Nobel Prize for it in 1973.
//
//  The engine already has everything a dance says. `ForagingSystem` commits
//  foragers to patches through what `SimulationConfig` calls the dance —
//  `danceRecruitmentExponent`, `danceDistanceExponent`, `danceFloorPatches` —
//  and every patch stands in a cell of the hex map, so it has a bearing and a
//  distance from the nest. Nothing here is invented or simulated again: a
//  dance is drawn for each patch the foragers are working, pointing where
//  that patch really is on the World tab, waggling for as long as a bee would
//  for that distance. A player who learns to read one can find the flowers
//  on the map from the dance alone, which is the whole of what the bees do.
//
//  What is approximate, and says so:
//
//  - **The sun.** It is put where a sundial's would be: due east at six,
//    due south at noon (due north in the southern hemisphere), fifteen
//    degrees an hour. The real azimuth depends on latitude and the date, and
//    the game has neither — on purpose; see PLAN.md, "location removed". The
//    part that matters is kept: the angle of the dance for the same flowers
//    turns through the day as the sun does, as it does on a real comb.
//  - **The calibration.** Waggle time against distance differs between
//    populations of bees and no single figure is right for all of them
//    (Kohl & Rutschmann, PeerJ 2021). The one used is Srinivasan et al.,
//    Science 2000, as given in arXiv:2408.11520: 95.91 ms + 1.88 ms a metre.
//

import Foundation
import FlowerPowerCore

/// One dance: one patch, as a bee would report it.
public struct WaggleDance: Identifiable, Equatable, Sendable {

    /// The patch danced for.
    public let id: EntityID
    public let flowerName: String
    /// A stand the bees found for themselves, not a photograph.
    public let isWild: Bool

    /// Which way the flowers lie from the nest: degrees clockwise from north.
    public let bearing: Double
    public let distanceMetres: Double

    /// Bees flying to it, as the engine counts them.
    public let foragers: Int

    /// Where the sun stands: degrees clockwise from north.
    public let sunAzimuth: Double

    /// The dance's angle on the comb: degrees clockwise from straight up.
    /// Zero is "fly at the sun"; 90 is "keep the sun on your left".
    /// In −180..<180, so that a small angle to the left is −20 and not 340.
    public var angleFromVertical: Double {
        DanceFloor.signed(bearing - sunAzimuth)
    }

    /// How long each straight run lasts, in seconds.
    public var waggleSeconds: Double {
        DanceFloor.waggleSeconds(metres: distanceMetres)
    }

    public init(
        id: EntityID, flowerName: String, isWild: Bool,
        bearing: Double, distanceMetres: Double, foragers: Int, sunAzimuth: Double
    ) {
        self.id = id
        self.flowerName = flowerName
        self.isWild = isWild
        self.bearing = bearing
        self.distanceMetres = distanceMetres
        self.foragers = foragers
        self.sunAzimuth = sunAzimuth
    }
}

public enum DanceFloor {

    // MARK: - The two measurements

    /// Seconds of waggling for a distance. Srinivasan et al. 2000; see the
    /// header for why it is one calibration among several.
    public static func waggleSeconds(metres: Double) -> Double {
        (95.91 + 1.88 * max(0, metres)) / 1000
    }

    /// And back again: what a waggle of that length says.
    public static func metres(waggleSeconds: Double) -> Double {
        max(0, (waggleSeconds * 1000 - 95.91) / 1.88)
    }

    /// Where the sun is at an hour of the hive's day, degrees clockwise from
    /// north. Hours run 0..<24 and the bees fly from 6 to 20.
    public static func sunAzimuth(hourOfDay: Int, hemisphere: Hemisphere) -> Double {
        let hour = Double(((hourOfDay % 24) + 24) % 24)
        switch hemisphere {
        case .northern: return normalised(15 * hour)
        case .southern: return normalised(540 - 15 * hour)
        }
    }

    /// Which way a cell lies from the nest, degrees clockwise from north.
    /// Nil for the nest's own cell, which is no direction at all.
    ///
    /// In the plane the hexagons sit in, as `HexCoordinate.direction(to:)`
    /// measures it: pointy-top, a step in `r` going south and half a cell
    /// east.
    public static func bearing(to cell: HexCoordinate) -> Double? {
        guard cell != .origin else { return nil }
        let east = Double(cell.q) + Double(cell.r) * 0.5
        let south = Double(cell.r) * 0.866_025_403_784_438_6
        return normalised(atan2(east, -south) * 180 / .pi)
    }

    // MARK: - The floor

    /// Why nobody is dancing, when nobody is. Nil when they are.
    public static func quiet(in snapshot: ColonySnapshot) -> String? {
        if !snapshot.isForaging {
            return "It is night. Nobody dances for flowers nobody can fly to."
        }
        if !snapshot.weather.isFlyingWeather {
            return "No flying in this weather, so nothing to dance about."
        }
        if dancing(in: snapshot).isEmpty {
            return "Nobody is dancing. There is nothing in reach worth telling the others about."
        }
        return nil
    }

    /// Every dance on the comb, the best-followed first.
    ///
    /// By foragers, then by name, then by id: three patches of clover with
    /// the same following would otherwise come out in an order nothing
    /// decides.
    public static func dances(in snapshot: ColonySnapshot, hemisphere: Hemisphere) -> [WaggleDance] {
        guard snapshot.isForaging, snapshot.weather.isFlyingWeather else { return [] }
        let sun = sunAzimuth(hourOfDay: snapshot.hourOfDay, hemisphere: hemisphere)
        return dancing(in: snapshot)
            .compactMap { patch, wild -> WaggleDance? in
                guard let cell = patch.cell, let bearing = bearing(to: cell) else { return nil }
                return WaggleDance(
                    id: patch.id,
                    flowerName: patch.speciesName,
                    isWild: wild,
                    bearing: bearing,
                    distanceMetres: patch.distanceMetres,
                    foragers: patch.foragersWorkingIt,
                    sunAzimuth: sun
                )
            }
            .sorted {
                if $0.foragers != $1.foragers { return $0.foragers > $1.foragers }
                if $0.flowerName != $1.flowerName { return $0.flowerName < $1.flowerName }
                return $0.id < $1.id
            }
    }

    private static func dancing(in snapshot: ColonySnapshot) -> [(PatchSummary, Bool)] {
        (snapshot.patches.map { ($0, false) } + snapshot.wildPatches.map { ($0, true) })
            .filter { $0.0.foragersWorkingIt > 0 && $0.0.cell != nil }
    }

    // MARK: - Reading one

    /// The angle, as the bee shows it: "40° to the right of straight up".
    public static func angleOnComb(_ dance: WaggleDance) -> String {
        turn(dance.angleFromVertical, of: "straight up")
    }

    /// The same angle, as it is flown: "40° to the right of the sun".
    public static func angleInTheField(_ dance: WaggleDance) -> String {
        turn(dance.angleFromVertical, of: "the sun")
    }

    private static func turn(_ signedAngle: Double, of reference: String) -> String {
        let degrees = Int(abs(signedAngle).rounded())
        if degrees < 3 { return reference == "the sun" ? "straight at the sun" : "straight up" }
        if degrees > 177 { return reference == "the sun" ? "straight away from the sun" : "straight down" }
        return "\(degrees)° to the \(signedAngle > 0 ? "right" : "left") of \(reference)"
    }

    /// "0.5 seconds", "2.7 seconds".
    public static func waggleTime(_ dance: WaggleDance) -> String {
        let tenths = max(1, Int((dance.waggleSeconds * 10).rounded()))
        return tenths == 10 ? "1 second" : "\(tenths / 10).\(tenths % 10) seconds"
    }

    /// The compass word for a bearing, to sixteen points' worth of eight.
    public static func compass(_ bearing: Double) -> String {
        let names = ["north", "north-east", "east", "south-east",
                     "south", "south-west", "west", "north-west"]
        let index = Int((normalised(bearing) / 45).rounded()) % 8
        return names[index]
    }

    /// The whole reading, in the three steps a person decodes it in.
    public static func reading(of dance: WaggleDance) -> [String] {
        [
            "She runs \(angleOnComb(dance)). On the comb, up stands for the sun.",
            "So the flowers are \(angleInTheField(dance)): to the \(compass(dance.bearing)).",
            "She waggles for \(waggleTime(dance)) each run. That is about "
                + "\(MapDistance.text(metres: dance.distanceMetres)).",
        ]
    }

    /// One dance in a line, for where there is only a line.
    public static func headline(for dance: WaggleDance) -> String {
        "\(dance.flowerName), \(MapDistance.text(metres: dance.distanceMetres)) to the \(compass(dance.bearing))"
    }

    /// "The only dance on the comb", "One of 3 dances on the comb".
    public static func tally(_ dances: [WaggleDance]) -> String {
        dances.count == 1
            ? "The only dance on the comb. Tap to read it."
            : "The best followed of \(dances.count) dances. Tap to read them."
    }

    /// Where this comes from, and where the game has rounded it off.
    public static let howWeKnow: [String] = [
        "Karl von Frisch worked the dance out over decades of watching marked bees, "
            + "and shared a Nobel Prize for it in 1973. The angle of the straight run from "
            + "straight up is the angle of the food from the sun. The length of the waggle is the distance.",
        "The timing here is a measured one: about a tenth of a second, and then 1.9 milliseconds "
            + "for every metre flown (Srinivasan and others, 2000). Bees from different places waggle a "
            + "little longer or shorter for the same distance, so no single figure is right for all of them.",
        "The sun is put where a sundial has it: east at six in the morning, due south at noon "
            + "(due north below the equator), west at six in the evening. "
            + "Its true place depends on where on Earth the hive is and on the date. This game does not "
            + "know where you are and does not ask. The dance still turns through the day as a real one does.",
    ]

    // MARK: - Angles

    static func normalised(_ degrees: Double) -> Double {
        let turned = degrees.truncatingRemainder(dividingBy: 360)
        return turned < 0 ? turned + 360 : turned
    }

    static func signed(_ degrees: Double) -> Double {
        let turned = normalised(degrees)
        return turned >= 180 ? turned - 360 : turned
    }
}
