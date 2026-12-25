//
//  TwoClocks.swift
//  FlowerPowerGame
//
//  The hive's time and the player's, said side by side.
//
//  The game has two calendars and every screen uses one of them without
//  saying which. The colony's header says "Autumn", the Garden says "worth
//  finding in winter", a threat has "3 days to decide", a photograph lasts
//  "5 days". All of them are right. The hive's year is a month long, so its
//  autumn comes round twelve times while there is one outside; flowers are
//  out there and follow that one; questions are asked in there and follow
//  the other. Nothing explained it, and a player comparing the header with
//  the Garden would fairly conclude one of them was wrong.
//
//  This is the explanation, in one place, in the terms of the two seasons
//  it is at this moment — because "summer in there, winter out here" is a
//  thing a person remembers and a conversion table is not.
//

import Foundation
import FlowerPowerCore

public enum TwoClocks {

    /// What a hive day and a hive year come to out here, at this clock.
    public static func rates(realSecondsPerTick: Double) -> (day: String, year: String) {
        let day = realSecondsPerTick * Double(SimClock.ticksPerDay)
        return (
            day: GardenClock.span(day),
            year: GardenClock.span(day * Double(Season.daysPerYear))
        )
    }

    /// One line: both seasons.
    public static func headline(hive: Season, outside: Season) -> String {
        hive == outside
            ? "\(hive.displayName) in the hive, and \(outside.displayName.lowercased()) where you are"
            : "\(hive.displayName) in the hive, \(outside.displayName.lowercased()) where you are"
    }

    /// The paragraph under it.
    public static func explanation(
        hive: Season, outside: Season, realSecondsPerTick: Double
    ) -> String {
        let rate = rates(realSecondsPerTick: realSecondsPerTick)
        let same = hive == outside
            ? "They happen to agree today, and will not for long. "
            : ""
        return same
            + "The hive keeps its own time. A day in there is \(rate.day) of yours, "
            + "and its whole year goes round in about \(rate.year). "
            + "What the bees ask you, and how long they give you, is counted in their days. "
            + "What is in flower is counted in yours: a real flower has to be out to be photographed."
    }
}
