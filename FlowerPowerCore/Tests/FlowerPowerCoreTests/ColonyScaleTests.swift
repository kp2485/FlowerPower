//
//  ColonyScaleTests.swift
//  FlowerPowerCoreTests
//
//  What one simulated bee stands for, and what a unit of stores weighs.
//

import Testing
@testable import FlowerPowerCore

@Suite("The colony the model stands for")
struct ColonyScaleTests {

    @Test("A count is sixty to each, to the nearest hundred from a thousand up")
    func bees() {
        #expect(ColonyScale.beesPerBee == 60)
        #expect(ColonyScale.bees(0) == 0)
        #expect(ColonyScale.bees(1) == 60)
        // 780: under a thousand the hundreds are most of the number.
        #expect(ColonyScale.bees(13) == 780)
        // 960 is left alone; 1,020 is the first to be rounded.
        #expect(ColonyScale.bees(16) == 960)
        #expect(ColonyScale.bees(17) == 1_000)
        // 3,540 and 11,040.
        #expect(ColonyScale.bees(59) == 3_500)
        #expect(ColonyScale.bees(184) == 11_000)
        // The queen's 26 eggs a day: 1,560, said as 1,600.
        #expect(ColonyScale.bees(26) == 1_600)
        // A change can be a loss.
        #expect(ColonyScale.bees(-59) == -3_500)
    }

    @Test("Figures are grouped in threes")
    func grouped() {
        #expect(0.grouped == "0")
        #expect(7.grouped == "7")
        #expect(999.grouped == "999")
        #expect(1_000.grouped == "1,000")
        #expect(13_800.grouped == "13,800")
        #expect(102_500.grouped == "102,500")
        #expect(1_234_567.grouped == "1,234,567")
        #expect((-4_200).grouped == "-4,200")
    }

    @Test("A count is said scaled, and never in the singular")
    func said() {
        #expect(184.asBees == "11,000")
        #expect(13.asBees == "780")
        #expect(1.scaled("bees") == "60 bees")
        #expect(84.scaled("bees") == "5,000 bees")
        #expect(700.scaled("cells") == "42,000 cells")
    }

    @Test("Stores are a weight: grams under a kilogram, three figures at most")
    func weight() {
        #expect(0.0.asWeight == "0 kg")
        #expect((-3.0).asWeight == "0 kg")
        // Four grams is there, and is not ten.
        #expect(0.1.asWeight == "under 10 g")
        // Eight grams, to the nearest ten.
        #expect(0.2.asWeight == "10 g")
        #expect(1.0.asWeight == "40 g")
        #expect(23.0.asWeight == "920 g")
        // A kilogram is 25 units.
        #expect(25.0.asWeight == "1 kg")
        #expect(105.0.asWeight == "4.2 kg")
        #expect(250.0.asWeight == "10 kg")
        #expect(1054.0.asWeight == "42 kg")
        #expect(30_000.0.asWeight == "1,200 kg")
    }

    @Test("Kilograms for a chart's axis are the same weight, unrounded")
    func kilograms() {
        #expect(ColonyScale.kilograms(0) == 0)
        #expect(abs(ColonyScale.kilograms(25) - 1) < 1e-9)
        #expect(abs(ColonyScale.kilograms(1054) - 42.16) < 1e-9)
    }

    @Test("Forty grams a unit is what a bee's appetite makes it, within a tenth")
    func derived() {
        let derived = ColonyScale.derivedGramsPerUnit()
        #expect(derived > 0)
        #expect(abs(ColonyScale.gramsPerUnit - derived) / derived < 0.10)
        // Twice the appetite is twice the weight of a unit.
        let hungrier = ColonyScale.derivedGramsPerUnit(milligramsPerBeePerDay: 20)
        #expect(abs(hungrier - derived * 2) < 1e-9)
    }

    @Test("The explanation says the scale and not the engine's word for it")
    func explanation() {
        #expect(ColonyScale.explanation.contains("sixty"))
        #expect(!ColonyScale.explanation.lowercased().contains("unit"))
        #expect(ColonyScale.beesExplanation.contains("one bee for every sixty"))
    }
}
