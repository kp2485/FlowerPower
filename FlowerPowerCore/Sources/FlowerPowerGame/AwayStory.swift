//
//  AwayStory.swift
//  FlowerPowerGame
//
//  The time away, told.
//
//  The report that greets a player back was a ledger: four totals, four
//  headings with counts, a list of raiders. Every figure was true and none
//  of it said what had *happened* — that the colony lost its queen and
//  raised another, that it is three hundred bees stronger, that a swarm
//  left in the summer. A person back from a week away asks "are they all
//  right?" before "how many eggs?", and the ledger made them work it out.
//
//  So there is a paragraph first. Three or four plain sentences, gravest
//  thing first, built from the same report the ledger is and from nothing
//  else — and after it, what the colony is still waiting to be told.
//

import Foundation
import FlowerPowerCore

public enum AwayStory {

    /// The paragraph. Empty when nothing worth a sentence happened, which is
    /// most short absences, and then the report says only how long it was.
    public static func paragraph(for report: CatchUpReport) -> String {
        sentences(for: report).joined(separator: " ")
    }

    /// At most four, in the order a person would tell it.
    public static func sentences(for report: CatchUpReport) -> [String] {
        var told: [String] = []

        // The end, if it was one. Nothing after it matters as much, so
        // nothing after it is said.
        if report.collapsed {
            told.append(report.starved
                ? "The colony starved, and did not come through."
                : "The colony did not come through it.")
            return told
        }
        if report.absconded {
            told.append("The colony gave the nest up and left.")
            return told
        }

        // The queen: the one event that changes who the colony is.
        if report.queenLost {
            told.append(report.queenMated
                ? "They lost their queen, raised another, and she is mated."
                : "They lost their queen.")
        } else if report.superseded {
            told.append("They replaced their queen with a daughter of hers.")
        }
        if report.layingWorkers {
            told.append("With no queen, workers have begun to lay.")
        }

        if report.swarmed {
            told.append("A swarm left with the old queen.")
        }

        // Whether there are more of them or fewer: the question behind all
        // the others.
        let born = report.emerged.values.reduce(0, +)
        let dead = report.died.values.reduce(0, +)
        let net = born - dead
        if born + dead > 0 {
            // As the colony the model stands for, sixty to each bee followed.
            if net > 0 {
                told.append("There are \(net.asBees) more of them than when you left.")
            } else if net < 0 {
                told.append("There are \((-net).asBees) fewer of them than when you left.")
            } else {
                told.append("There are as many of them as when you left.")
            }
        }

        if report.starved {
            told.append("They went hungry.")
        }

        if !report.attacks.isEmpty {
            let raids = report.attacks.count == 1
                ? "They were raided once"
                : "They were raided \(report.attacks.count) times"
            told.append(report.storesRaided.rounded() > 0
                ? "\(raids), and lost \(report.storesRaided.asWeight) of stores."
                : "\(raids), and lost nothing by it.")
        }

        if report.groundedDays >= 3 {
            told.append("The weather kept them in for \(report.groundedDays) days.")
        }

        if !report.milestones.isEmpty {
            told.append(report.milestones.count == 1
                ? "And there was a first."
                : "And there were \(report.milestones.count) firsts.")
        }

        return Array(told.prefix(4))
    }

    /// How long it was, in both clocks: the hive's days, and the player's.
    ///
    /// - Parameter realSecondsPerDay: how long a hive day lasts out here, at
    ///   the ordinary rate.
    public static func elapsed(for report: CatchUpReport, realSecondsPerDay: Double) -> String {
        let days = report.daysSimulated
        guard days >= 1 else { return "A few hours passed in the hive" }
        let hive = days == 1 ? "A day passed in the hive" : "\(days) days passed in the hive"
        // Under two hive days the two clocks say nearly the same thing, and
        // saying both is noise.
        guard days >= 2, realSecondsPerDay > 0 else { return hive }
        return "\(hive), \(GardenClock.span(Double(days) * realSecondsPerDay)) of yours"
    }

    // MARK: - Still waiting

    /// What the colony is asking that has not been answered, most pressing
    /// first. The standing offer to send scouts is not one of them: it is
    /// always there, and a list that always has something in it is no list.
    public static func waiting(in snapshot: ColonySnapshot) -> [String] {
        var asking: [String] = []
        if let threat = snapshot.activeThreat {
            asking.append("\(threat.predator.displayName) at the nest")
        }
        if snapshot.pendingSwarm != nil { asking.append("Whether to swarm") }
        if snapshot.departedSwarm != nil { asking.append("A swarm that has left, and where it goes") }
        if let swarm = snapshot.terrain?.wildSwarm {
            asking.append("A swarm from \(swarm.placeName) you could go with")
        }
        if snapshot.entranceDecisionOpen { asking.append("Whether to seal the entrance for winter") }
        if snapshot.feedDecisionOpen { asking.append("What to do about a short winter") }
        return asking
    }
}
