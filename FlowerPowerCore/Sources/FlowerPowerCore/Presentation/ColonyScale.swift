//
//  ColonyScale.swift
//  FlowerPowerCore
//
//  What one simulated bee stands for.
//
//  The engine follows every bee, which is why a colony in it is a few
//  hundred and not the tens of thousands a real one is. That was never said.
//  The Colony tab read "Population 184", and to anybody who has opened a
//  hive that is not a small colony, it is a mistake: a nest that could be
//  held in two hands, with a queen laying 26 eggs a day.
//
//  It is a model at a scale, and this is the scale. A well-fed queen lays
//  about 1,500 eggs a day at her peak (Oliver, "Understanding Colony Buildup
//  and Decline", scientificbeekeeping.com); the engine's lays 26. That is one
//  for every sixty, near enough, and everything else then falls where it
//  should without being pushed: the engine's best colonies, 600 to 750
//  strong, are 36,000 to 45,000 — a real colony peaks at up to 60,000 — a
//  nest of 700 cells is 42,000, and a swarm of 84 is 5,000.
//
//  So nothing the engine counts has changed. What the player is *told* is
//  the colony the model stands for: bees, brood, eggs and cells times sixty,
//  and stores by weight. A queen is still one queen, a queen cell one queen
//  cell, a raid one raid.
//
//  `beesim` prints the engine's own figures, unscaled. It is the instrument
//  the engine is measured with, and its tables are compared with old ones.
//

import Foundation

public enum ColonyScale {

    /// Real bees to each simulated one. Also cells of comb, eggs, larvae.
    public static let beesPerBee = 60

    /// Grams of honey in one of the engine's units of stores.
    ///
    /// Worked from what a bee eats. A simulated adult burns `honeyPerAdult`
    /// units an hour, 0.0144 a day at the standard figure, and is sixty
    /// bees. At about ten milligrams of honey a bee a day — the middle of
    /// the range for a colony through its year; a tight winter cluster gets
    /// by on a third of that — sixty bees eat 0.6 g, which makes a unit
    /// 41.7 g. Forty, for a figure that can be held in the head: twenty-five
    /// units to the kilogram.
    ///
    /// It lands the winter where a winter is. A colony of 380 adults needs
    /// about 1,050 units to see spring, and that is 42 kg for 22,800 bees;
    /// beekeepers reckon 18 to 45 kg (Bee Culture, "Honey: It's What's for
    /// Breakfast, Lunch and Dinner").
    public static let gramsPerUnit = 40.0

    /// What the scale would be if it were worked out afresh from a config:
    /// grams a unit, at `milligramsPerBeePerDay`. A test holds
    /// `gramsPerUnit` near this, so that changing what a bee eats in the
    /// engine does not quietly leave the kilograms behind.
    public static func derivedGramsPerUnit(
        config: SimulationConfig = .standard, milligramsPerBeePerDay: Double = 10
    ) -> Double {
        let unitsPerBeeDay = config.honeyPerAdult * Double(SimClock.ticksPerDay)
        guard unitsPerBeeDay > 0 else { return gramsPerUnit }
        return Double(beesPerBee) * milligramsPerBeePerDay / 1000 / unitsPerBeeDay
    }

    /// The bees a simulated count stands for.
    ///
    /// To the nearest hundred from a thousand up. Sixty times anything is a
    /// figure ending in a nought that nobody counted; "13,800" claims what
    /// a beekeeper's estimate claims and "13,740" claims more than is known.
    /// Below a thousand it is left alone, because there the hundreds are
    /// most of the number.
    public static func bees(_ simulated: Int) -> Int {
        let real = simulated * beesPerBee
        guard abs(real) >= 1000 else { return real }
        return Int((Double(real) / 100).rounded()) * 100
    }

    /// Kilograms of honey, or of nectar, in so many units.
    public static func kilograms(_ units: Double) -> Double {
        units * gramsPerUnit / 1000
    }

    /// The scale in a sentence, for wherever a figure needs explaining.
    /// The same admission, for a page that is only about bees.
    public static let beesExplanation = "These are the colony's own numbers. Underneath, the game "
        + "follows one bee for every sixty and lets her stand for the sixty like her, "
        + "which is why the counts move sixty at a time."

    public static let explanation =
        "The colony is modelled one bee for every sixty, so each bee, egg and cell "
        + "counted here is sixty in the nest. Stores are weighed the way a bee eats "
        + "them: about ten milligrams of honey a day each."
}

// MARK: - Saying it

extension Int {

    /// With commas: "13,800". Written out because the engine's suite also
    /// runs where Foundation's number formatting is not the same one.
    public var grouped: String {
        let digits = String(abs(self))
        var out = ""
        for (index, digit) in digits.enumerated() {
            if index > 0, (digits.count - index) % 3 == 0 { out.append(",") }
            out.append(digit)
        }
        return self < 0 ? "-" + out : out
    }

    /// A simulated count of bees, brood, eggs or cells as the number it
    /// stands for: 184 is "11,000".
    public var asBees: String { ColonyScale.bees(self).grouped }

    /// "5,000 bees", "60 bees". Never singular: one simulated bee is sixty.
    public func scaled(_ plural: String) -> String { "\(asBees) \(plural)" }
}

extension Double {

    /// Units of stores as a weight: "42 kg", "4.2 kg", "920 g".
    ///
    /// Three figures at most. Under a kilogram it is grams to the nearest
    /// ten, because "0.9 kg" of honey is a jar and reads as nothing.
    public var asWeight: String {
        let kilograms = ColonyScale.kilograms(self)
        if kilograms <= 0 { return "0 kg" }
        if kilograms < 0.995 {
            let grams = Int((kilograms * 100).rounded()) * 10
            return grams == 0 ? "under 10 g" : "\(grams) g"
        }
        if kilograms < 9.95 {
            let tenths = Int((kilograms * 10).rounded())
            return tenths % 10 == 0 ? "\(tenths / 10) kg" : "\(tenths / 10).\(tenths % 10) kg"
        }
        return "\(Int(kilograms.rounded()).grouped) kg"
    }
}
