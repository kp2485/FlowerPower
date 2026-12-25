//
//  GardenClock.swift
//  FlowerPowerGame
//
//  How long a photograph has, said in the player's days.
//
//  The hive keeps its own time: a day in there is two hours out here, and a
//  winter's day is one. A stand of flowers is at its best for sixty hive days
//  and gone a hundred and twenty after that, and for a long while the app
//  said so in those words — "about two months, and gone a few months later"
//  — to a person who would reasonably hear their own months. It is five days
//  and then ten. The first garden anybody kept on a phone went over entirely
//  while its owner thought it had most of a season left.
//
//  So everything the garden says about time goes through here, and comes out
//  as something a person can put in a diary: "until Sunday", "three more
//  days", "by the end of the week".
//
//  Nothing in here is a notification, on purpose. A flower going over is the
//  calendar, and the first week on a phone established that being pinged
//  about the calendar is how notifications get turned off. This is for the
//  garden to say when it is looked at.
//

import Foundation
import FlowerPowerCore

public enum GardenClock {

    /// Where a photograph is in its life.
    public enum Phase: Equatable, Sendable {
        /// Full strength, until then.
        case atItsBest(until: Date)
        /// Past its best and losing ground, with nothing left by then.
        case fading(goneBy: Date)
        /// Nothing left of it.
        case goneOver
        /// A stand from before stands faded. It stays as it is.
        case lasting
    }

    public static func phase(of patch: PatchSummary) -> Phase {
        if patch.hasFaded { return .goneOver }
        if let until = patch.bestUntil { return .atItsBest(until: until) }
        if let gone = patch.goneBy { return .fading(goneBy: gone) }
        return .lasting
    }

    // MARK: - Petals

    /// How many petals a flower drawn for this photograph still has.
    public static let petalCount = 5

    /// Petals left, of `petalCount`: all of them on the day it was taken,
    /// none when it has gone, and never none while there is anything left —
    /// the last petal hangs on until the stand is actually over.
    public static func petals(for patch: PatchSummary) -> Int {
        if patch.hasFaded { return 0 }
        guard let left = patch.lifeLeft else { return petalCount }
        return min(petalCount, max(1, Int((left * Double(petalCount)).rounded(.up))))
    }

    // MARK: - Words

    /// A stretch of the player's time, to the nearest thing worth saying.
    ///
    /// Never a number of hours past a day and a half, never a number of days
    /// past a fortnight: nobody plans a walk by "eleven days".
    public static func span(_ seconds: TimeInterval) -> String {
        let hours = seconds / 3600
        if hours < 1 { return "less than an hour" }
        if hours < 1.5 { return "an hour" }
        if hours < 20 { return "\(Int(hours.rounded())) hours" }
        let days = hours / 24
        if days < 1.5 { return "a day" }
        if days < 12.5 { return "\(Int(days.rounded())) days" }
        if days < 17.5 { return "a fortnight" }
        let weeks = Int((days / 7).rounded())
        return "\(weeks) weeks"
    }

    /// One line for a photograph: what it is doing and for how long.
    public static func line(for patch: PatchSummary, now: Date) -> String {
        switch phase(of: patch) {
        case .atItsBest(let until):
            return "At its best for \(span(until.timeIntervalSince(now))) more"
        case .fading(let gone):
            return "Fading. Gone in \(span(gone.timeIntervalSince(now)))"
        case .goneOver:
            return "Gone over"
        case .lasting:
            return "A stand that lasts"
        }
    }

    /// The short form, for a badge on a thumbnail.
    public static func badge(for patch: PatchSummary, now: Date) -> String {
        switch phase(of: patch) {
        case .atItsBest(let until): return short(until.timeIntervalSince(now))
        case .fading(let gone): return short(gone.timeIntervalSince(now))
        case .goneOver: return "Gone over"
        case .lasting: return ""
        }
    }

    private static func short(_ seconds: TimeInterval) -> String {
        let hours = max(0, seconds / 3600)
        if hours < 1 { return "under 1 h" }
        if hours < 36 { return "\(Int(hours.rounded())) h" }
        return "\(Int((hours / 24).rounded())) d"
    }

    // MARK: - The garden as a whole

    /// What the garden's own photographs come to, for one line above them.
    public struct Summary: Equatable, Sendable {
        public let atTheirBest: Int
        public let fading: Int
        public let goneOver: Int
        /// The next thing to happen to any of them, and when.
        public let next: Next?

        public enum Next: Equatable, Sendable {
            /// One that is at its best starts to fade.
            case startsToFade(name: String, on: Date)
            /// One that is fading goes.
            case goes(name: String, on: Date)
        }

        public var isEmpty: Bool { atTheirBest + fading + goneOver == 0 }
        /// Nothing left that the bees can work.
        public var isSpent: Bool { !isEmpty && atTheirBest + fading == 0 }
    }

    public static func summary(of patches: [PatchSummary]) -> Summary {
        var best = 0, fading = 0, gone = 0
        var next: (Date, Summary.Next)?
        // In the order given, and the earliest date wins with the first of
        // two that tie: nothing here depends on how a set happens to hash.
        for patch in patches {
            switch phase(of: patch) {
            case .atItsBest(let until):
                best += 1
                if next.map({ until < $0.0 }) ?? true {
                    next = (until, .startsToFade(name: patch.speciesName, on: until))
                }
            case .fading(let goneBy):
                fading += 1
                if next.map({ goneBy < $0.0 }) ?? true {
                    next = (goneBy, .goes(name: patch.speciesName, on: goneBy))
                }
            case .goneOver:
                gone += 1
            case .lasting:
                best += 1
            }
        }
        return Summary(atTheirBest: best, fading: fading, goneOver: gone, next: next?.1)
    }

    /// The garden in a sentence or two.
    public static func sentence(for summary: Summary, now: Date) -> String {
        if summary.isEmpty { return "Nothing photographed yet." }
        if summary.isSpent {
            return summary.goneOver == 1
                ? "Your one flower has gone over. The bees are living on what grows wild."
                : "All \(summary.goneOver) of your flowers have gone over. The bees are living on what grows wild."
        }
        var parts: [String] = []
        if summary.atTheirBest > 0 { parts.append("\(summary.atTheirBest) at \(summary.atTheirBest == 1 ? "its" : "their") best") }
        if summary.fading > 0 { parts.append("\(summary.fading) fading") }
        if summary.goneOver > 0 { parts.append("\(summary.goneOver) gone over") }
        var text = parts.joined(separator: ", ") + "."
        switch summary.next {
        case .startsToFade(let name, let on)?:
            text += " \(name) starts to fade in \(span(on.timeIntervalSince(now)))."
        case .goes(let name, let on)?:
            text += " \(name) is gone in \(span(on.timeIntervalSince(now)))."
        case nil:
            break
        }
        return text
    }

    // MARK: - The rule, for the places that explain it

    /// How long a photograph lasts at this colony's clock, as two stretches
    /// of the player's time: at its best, and then fading.
    ///
    /// At the ordinary rate, with no winter in it. A winter shortens both,
    /// and the photograph's own dates are the ones to trust once it exists.
    public static func lifetime(
        config: SimulationConfig, realSecondsPerTick: Double
    ) -> (best: String, fade: String) {
        let day = realSecondsPerTick * Double(SimClock.ticksPerDay)
        return (
            best: span(Double(config.patchFreshDays) * day),
            fade: span(Double(config.patchFadeDays) * day)
        )
    }

    /// The sentence every screen that explains fading uses.
    public static func rule(config: SimulationConfig, realSecondsPerTick: Double) -> String {
        let life = lifetime(config: config, realSecondsPerTick: realSecondsPerTick)
        return "A photograph is at its best for about \(life.best) of yours, "
            + "then fades over the next \(life.fade)."
    }
}
