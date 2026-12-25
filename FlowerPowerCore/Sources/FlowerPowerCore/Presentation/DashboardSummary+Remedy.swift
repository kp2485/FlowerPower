//
//  DashboardSummary+Remedy.swift
//  FlowerPowerCore
//
//  Where to go about an alert.
//
//  An alert said what was wrong and, in italics, what would help — and then
//  sat there. "Winter stores short. Late-blooming flowers are worth far more
//  than their yield suggests" is a sentence about going out with a camera,
//  on a row that did nothing when pressed, with the camera two taps away on
//  a tile with a different name. Every alert now leads to the one page where
//  something can be done about it, or at least seen.
//

import Foundation

extension DashboardSummary {

    /// The page an alert opens, and the words on the way to it.
    public struct Remedy: Equatable, Sendable {
        /// Which of the overview's pages.
        public let page: Tile.Kind
        /// The button: an imperative, short enough for one line.
        public let label: String

        public init(page: Tile.Kind, label: String) {
            self.page = page
            self.label = label
        }
    }

    /// Exhaustive on purpose: a new kind of alert has to say where it leads
    /// before it compiles.
    public static func remedy(for kind: ColonyAlert.Kind) -> Remedy {
        switch kind {
        // The player's own answer to all three is a flower.
        case .starving, .winterStoresLow, .noForage:
            return Remedy(page: .lookFor, label: "Find Them Flowers")
        // Foragers with nothing to fly to: the same answer, seen from the
        // other side.
        case .foragersIdle:
            return Remedy(page: .forage, label: "See What Is in Bloom")
        case .queenless, .queenFailing, .layingWorkers:
            return Remedy(page: .queen, label: "See the Queen")
        case .disease:
            return Remedy(page: .health, label: "See What Ails Them")
        case .underAttack:
            return Remedy(page: .entrance, label: "See the Entrance")
        case .tooCold, .tooHot:
            return Remedy(page: .nest, label: "See the Nest")
        case .crowded, .swarmPreparing:
            return Remedy(page: .nest, label: "See the Room They Have")
        }
    }
}
