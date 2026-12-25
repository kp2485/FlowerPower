//
//  SwarmDebateReading.swift
//  FlowerPowerCore
//
//  A swarm's debate, in words and rows.
//
//  In the package rather than in a view for the reason every other reading
//  is: the phone, the watch and VoiceOver say the same sentence, and the
//  sentence can be tested on a machine with no screen.
//

import Foundation

public extension SwarmDebate {

    /// One cavity as the tally shows it.
    struct Row: Equatable, Sendable, Identifiable {
        public let chunk: ChunkCoordinate
        public let title: String
        public let placeName: String
        public let distanceMetres: Double
        /// Scouts dancing for it now, in real bees.
        public let dancers: Int
        /// Dancers as a share of the quorum, nought to one.
        public let share: Double
        public let isLeading: Bool
        public let isChosen: Bool

        public var id: ChunkCoordinate { chunk }

        /// "84 scouts", "1 scout", or what became of it.
        public var tally: String {
            if isChosen { return "Chosen" }
            if dancers == 0 { return "Dropped" }
            return dancers == 1 ? "1 scout" : "\(dancers.formatted()) scouts"
        }
    }

    /// The cavities the scouts have found, the best supported first.
    func rows(after rounds: Int) -> [Row] {
        let decided = isDecided(after: rounds)
        let standing = self.standing(after: rounds)
        let most = standing.first?.dancers ?? 0
        return standing.map { entry in
            Row(
                chunk: entry.candidate.chunk,
                title: entry.candidate.title,
                placeName: entry.candidate.placeName,
                distanceMetres: entry.candidate.distanceMetres,
                dancers: entry.dancers,
                share: quorum > 0 ? min(1, Double(entry.dancers) / Double(quorum)) : 0,
                isLeading: !decided && most > 0 && entry.dancers == most
                    && entry.candidate.chunk == standing.first?.candidate.chunk,
                isChosen: decided && entry.candidate.chunk == chosen
            )
        }
    }

    /// The state of it in a line.
    func headline(after rounds: Int) -> String {
        if isDecided(after: rounds), let winner {
            return "The scouts have agreed on the \(winner.title)"
        }
        if hasFailed(after: rounds) { return "The scouts could not agree" }
        if rounds <= 0 { return "The scouts go out at first light" }
        let rows = self.rows(after: rounds)
        if rows.isEmpty { return "The scouts are out looking" }
        return rows.count == 1 ? "The scouts have found a cavity" : "The scouts are arguing"
    }

    /// And in a sentence or two.
    func detail(after rounds: Int) -> String {
        let scoutCount = "\(scouts.formatted()) scouts"

        if isDecided(after: rounds), let winner, let decidedInRound {
            var text = "\(Self.duration(rounds: decidedInRound)) of dancing, and "
                + "\(quorum.formatted()) of them were at \(winner.placeName) at once. That settles it."
            if let best, best.chunk != winner.chunk, best.quality - winner.quality > 0.02 {
                text += " By their own measure the \(best.title) at \(best.placeName) was better. "
                    + "It was found late, or lost the argument; about one debate in four goes that way."
            } else {
                text += " It was the best cavity in reach."
            }
            return text
        }

        if hasFailed(after: rounds) {
            return "Six days of dancing and no cavity has \(quorum.formatted()) scouts at it. "
                + "It happens: a swarm that cannot agree hangs where it is. You can still lead it."
        }

        if rounds <= 0 {
            return "\(scoutCount), about four bees in every hundred, will look for a cavity "
                + "and dance for what they find."
        }

        let rows = self.rows(after: rounds)
        guard let leader = rows.first, leader.dancers > 0 else {
            return "\(scoutCount) are searching. Nobody has come back with anything yet."
        }
        let need = max(0, quorum - leader.dancers)
        return "\(leader.dancers.formatted()) are dancing for the \(leader.title) at \(leader.placeName). "
            + "\(need.formatted()) more and the swarm goes."
    }

    /// "Six hours", "a day and three hours", "two days": flying hours, ten
    /// to a day.
    static func duration(rounds: Int) -> String {
        let days = rounds / roundsPerDay
        let hours = rounds % roundsPerDay
        func hoursText(_ count: Int) -> String { count == 1 ? "an hour" : "\(count) hours" }
        func daysText(_ count: Int) -> String { count == 1 ? "a day" : "\(count) days" }
        let text: String
        if days == 0 { text = hoursText(max(1, hours)) }
        else if hours == 0 { text = daysText(days) }
        else { text = "\(daysText(days)) and \(hoursText(hours))" }
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    /// What the tally is, for somebody who has not read the book.
    static let explanation = "A swarm has no leader. A few hundred scouts each find a cavity, "
        + "judge it, and dance for it on the cluster: longer for a better one. Other scouts "
        + "follow a dance, look for themselves and dance in turn, and every scout stops after a "
        + "few trips, so a site only keeps its support by winning new scouts. When enough of "
        + "them are at one cavity at the same moment, the swarm flies."

    /// Where it comes from, and what the game has done to it.
    static let howWeKnow = "Martin Lindauer watched swarms do this in Munich in the 1950s, and "
        + "Thomas Seeley spent thirty years measuring it. Scouts are three to five bees in a "
        + "hundred, they dance longer for a better cavity, and the swarm moves when a quorum of "
        + "a few dozen is at one site. In his tests four swarms in five chose the best of five "
        + "boxes. In the game a real debate of one to three days takes about two hive days, a "
        + "real swarm would leave within the hour of agreeing where yours waits for you, and "
        + "the rates were set to match how often and how fast real swarms decide. They were not measured."
}
