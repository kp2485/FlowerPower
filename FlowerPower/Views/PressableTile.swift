//
//  PressableTile.swift
//  FlowerPower
//
//  Making a tile look like it can be pressed.
//
//  The garden's thumbnails and the milestone badges were `Button`s wearing
//  `.buttonStyle(.plain)`, which is exactly right for the layout and says
//  nothing at all under a finger: the tile does not move, does not dim, and
//  gives a player no reason to believe anything is going to happen. A plain
//  style is the absence of feedback, not a quiet kind of it.
//
//  So: a small scale and a small dip in opacity while the press is down. The
//  scale is dropped entirely when the system is asked to reduce motion, and
//  the dimming is kept, because somebody who has turned motion off still
//  needs to be told their finger landed.
//
//  This is the only pressed-state style in the app. The Colony tab grew a
//  second one of its own, `TilePressStyle`, which did the same thing with
//  slightly different numbers — and read Reduce Motion from a parameter the
//  dashboard passed in, which works, but is the kind of thing that is right
//  at one call site and forgotten at the next. It was folded in here: the
//  dashboard writes `PressableTileStyle(pressedScale: 0.97)` and nothing
//  else.
//

import SwiftUI
import FlowerPowerCore
import FlowerPowerGame

/// The press feedback every tappable tile in the app shares.
struct PressableTileStyle: ButtonStyle {

    /// How far it shrinks. Deliberately slight: these are photographs and
    /// badges sitting shoulder to shoulder in a grid, and anything more reads
    /// as the grid itself moving. The dashboard's tiles and decision rows
    /// pass 0.97 — three per cent, felt rather than watched — because a row
    /// the width of the screen moves further at its edges for the same
    /// fraction than a thumbnail does.
    var pressedScale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        Tile(configuration: configuration, pressedScale: pressedScale)
    }

    /// The style's work, done in a view rather than in `makeBody` directly.
    ///
    /// A `ButtonStyle` is not a `View`, and an `@Environment` property on one
    /// is never filled in — it reads as the default for ever, which for
    /// `accessibilityReduceMotion` means "no, they did not ask for that". The
    /// only way to read the environment from a style is to put a real view
    /// inside it.
    private struct Tile: View {

        // Spelled out rather than as the protocol's `Configuration`, which
        // is a name that belongs to the conformance and not to this type.
        let configuration: ButtonStyleConfiguration
        let pressedScale: CGFloat

        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            configuration.label
                .scaleEffect(scale)
                .opacity(configuration.isPressed ? 0.82 : 1)
                .animation(press, value: configuration.isPressed)
        }

        private var scale: CGFloat {
            configuration.isPressed && !reduceMotion ? pressedScale : 1
        }

        /// `.snappy` rather than a spring, because it is the curve the map
        /// already moves on and one house style is enough. Nil under Reduce
        /// Motion, which leaves the dimming to land at once.
        private var press: Animation? {
            reduceMotion ? nil : .snappy(duration: 0.18)
        }
    }
}

extension ButtonStyle where Self == PressableTileStyle {

    /// `.buttonStyle(.pressableTile)`, read the way `.plain` is.
    static var pressableTile: PressableTileStyle { PressableTileStyle() }
}

// MARK: - The camera

/// The one thing in the app a player *does*, drawn as that.
///
/// Photographing a flower is the game: it is the player's whole part in the
/// colony's living. It was a plain glyph in the corner, the same size and
/// weight as the gear on the other side of the title, and nothing about it
/// said which of the two the colony's winter depended on. So it is filled
/// with honey now, on every tab that has it — and when the garden has
/// nothing left that a bee can work, it breathes, which is the nearest a
/// button comes to asking.
struct PhotographButton: View {

    /// The player's own photographs, to see whether any is still alive.
    let patches: [PatchSummary]
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isAsking: Bool {
        let garden = GardenClock.summary(of: patches)
        return garden.isEmpty || garden.isSpent
    }

    var body: some View {
        Button(action: action) {
            Label("Photograph a Flower", systemImage: "camera.fill")
                .symbolEffect(.breathe, isActive: isAsking && !reduceMotion)
        }
        .buttonStyle(.borderedProminent)
        .tint(Theme.honey)
        .accessibilityHint(isAsking ? "Your garden has nothing in it the bees can work" : "")
    }
}

