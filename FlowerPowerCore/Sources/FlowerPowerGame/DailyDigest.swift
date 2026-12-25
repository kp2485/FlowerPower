//
//  DailyDigest.swift
//  FlowerPowerGame
//
//  One "morning at the hive" a day, instead of a drip.
//
//  Twelve simulated days pass between a player's daily visits. Told about each
//  as it happens, they get a dozen notifications about a colony they have not
//  looked at; told once, at a time they chose, they get the news. Immediate
//  notifications are kept for the events that carry a decision — a siege, a
//  swarm — and everything else waits for the digest.
//

import Foundation
import FlowerPowerCore

public struct DailyDigest: Equatable, Sendable {

    public let title: String
    public let body: String

    /// Builds the day's summary from what happened since the last one.
    ///
    /// Returns `nil` when there is genuinely nothing to say. A quiet day in a
    /// steady colony is not news, and a notification that says "nothing
    /// happened" is the fastest way to have notifications turned off.
    public static func make(
        from report: CatchUpReport,
        snapshot: ColonySnapshot
    ) -> DailyDigest? {
        guard !report.isEmpty else { return nil }

        var lines: [String] = []

        // The headline is the colony's own sentence about itself — unless
        // the only thing it has to say is that the flowers have gone over or
        // are out of season, which is the calendar and not news. A report
        // that opened with that every morning was the first thing the first
        // player asked to have taken out.
        lines.append(snapshot.headlineIsAboutForage
                     ? "The colony is \(snapshot.status.displayName.lowercased())."
                     : snapshot.headline)

        if report.swarmed {
            lines.append("A swarm left.")
        }
        if report.queenMated {
            lines.append("The new queen is back and mated.")
        }
        if report.queenLost {
            lines.append("The queen is lost.")
        }
        if report.superseded {
            lines.append("The bees have replaced their queen.")
        }
        if !report.attacks.isEmpty {
            let names = Set(report.attacks.map { $0.displayName.lowercased() }).sorted()
            lines.append("Attacked by \(names.spokenList).")
        }
        if report.storesRaided > 1 {
            lines.append("\(report.storesRaided.asWeight) of stores was taken.")
        }
        if !report.newInfections.isEmpty {
            lines.append("\(report.newInfections.map(\.displayName).spokenList) found.")
        }
        if report.starved {
            lines.append("The colony went hungry.")
        }
        // A first is the one line in the digest that is unambiguously good
        // news, and the one the player would be sorriest to have missed.
        if let first = report.milestones.first {
            lines.append(report.milestones.count == 1
                         ? "A first: \(first.title.lowercased())."
                         : "\(report.milestones.count) firsts, "
                            + "including \(first.title.lowercased()).")
        }
        if report.netPopulationChange != 0, abs(report.netPopulationChange) >= 10 {
            let change = report.netPopulationChange
            lines.append(change > 0
                         ? "Up \(change.scaled("bees")) to \(snapshot.population.total.asBees)."
                         : "Down \((-change).scaled("bees")) to \(snapshot.population.total.asBees).")
        }

        // Only the headline, and a headline that says everything is fine, is
        // not worth a notification.
        // "Nothing to forage" is the same non-news as an alert, so it does
        // not count as a reason either.
        let alertsWorthSaying = snapshot.alerts.filter { $0.kind != .noForage }
        if lines.count == 1, snapshot.status >= .steady, alertsWorthSaying.isEmpty {
            return nil
        }

        let title: String
        switch snapshot.status {
        case .collapsed: title = "The colony is gone"
        case .critical: title = "The colony needs you"
        case .struggling: title = "A hard day at the hive"
        case .steady, .thriving: title = "Morning at the hive"
        }

        return DailyDigest(title: title, body: lines.joined(separator: " "))
    }

    /// When the digest should arrive, as an hour of the day the player picks.
    public struct Schedule: Codable, Equatable, Sendable {
        public var hour: Int
        public var minute: Int

        public init(hour: Int = 8, minute: Int = 0) {
            self.hour = min(23, max(0, hour))
            self.minute = min(59, max(0, minute))
        }

        public static let `default` = Schedule()
    }
}

extension Array where Element == String {

    /// "a", "a and b", "a, b and c". Foundation's list formatting is not
    /// present on every platform the package builds on, and this is all that
    /// was wanted from it.
    public var spokenList: String {
        switch count {
        case 0: return ""
        case 1: return self[0]
        case 2: return "\(self[0]) and \(self[1])"
        default: return dropLast().joined(separator: ", ") + " and " + (last ?? "")
        }
    }
}
