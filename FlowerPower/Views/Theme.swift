//
//  Theme.swift
//  FlowerPower
//
//  One place for the game's visual vocabulary, so the phone and the watch
//  describe the same colony the same way.
//

import SwiftUI
import FlowerPowerCore
import FlowerPowerGame

enum Theme {

    // MARK: - Palette

    /// A colour for text and controls, which has to read on a card in both
    /// appearances.
    ///
    /// This palette was tuned on a dark card. Honey on a light one is 1.9:1,
    /// so every decision button in light mode was close to unreadable. Each
    /// colour that carries meaning as ink now has a darker light-mode form, at
    /// 4.5:1 or better on a card, and a lighter dark-mode one where it needed
    /// it. Increase Contrast pushes both a step further.
    private static func ink(
        light: (Double, Double, Double),
        dark: (Double, Double, Double)
    ) -> Color {
        Color(UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            let base = isDark ? dark : light
            let target = isDark ? 1.0 : 0.0
            let push = traits.accessibilityContrast == .high ? 0.3 : 0
            func stepped(_ value: Double) -> CGFloat { CGFloat(value + (target - value) * push) }
            return UIColor(red: stepped(base.0), green: stepped(base.1), blue: stepped(base.2), alpha: 1)
        })
    }

    /// Honey as ink: text, tints, and the fill of a prominent button.
    static let honey = ink(light: (0.50, 0.32, 0.02), dark: (0.93, 0.68, 0.13))
    /// A label on a prominent button, which is `honey`-filled.
    static let onHoney = Color(UIColor { $0.userInterfaceStyle == .dark ? .black : .white })
    /// The same, for a prominent button that can be disabled. A disabled
    /// prominent button loses its honey fill for a dark grey one, and a black
    /// label on that grey is no label at all: the surplus card's "Take" sat
    /// on the dashboard as a blank black pill until the slider moved.
    static func onHoney(enabled: Bool) -> AnyShapeStyle {
        enabled ? AnyShapeStyle(onHoney) : AnyShapeStyle(Color.secondary)
    }
    /// Honey as a thing: comb, the nest on the map, anything drawn rather
    /// than read. The same bright gold in both appearances.
    static let honeyFill = Color(red: 0.93, green: 0.68, blue: 0.13)
    static let wax = Color(red: 0.96, green: 0.90, blue: 0.74)
    /// The outline of a cell somebody has described but no bee has seen.
    ///
    /// Wax on paper, and in the light that is all it needs to be. On the dark
    /// paper of `fog` the same full-strength wax drew every rumoured cell as
    /// a bright hairline grid, louder than the country the bees know.
    static let rumourLine = Color(UIColor { traits in
        UIColor(red: 0.96, green: 0.90, blue: 0.74,
                alpha: traits.userInterfaceStyle == .dark ? 0.28 : 1)
    })
    static let nectar = Color(red: 0.98, green: 0.82, blue: 0.35)
    /// Kept well apart from `honeyFill`. They were 1.08:1, the same gold twice
    /// over, in bands of comb that the legend claimed could be told apart.
    static let pollen = Color(red: 0.82, green: 0.38, blue: 0.12)
    static let propolis = ink(light: (0.45, 0.28, 0.12), dark: (0.74, 0.54, 0.34))
    static let comb = Color(red: 0.85, green: 0.72, blue: 0.42)
    static let broodNest = Color(red: 0.72, green: 0.50, blue: 0.24)

    static let queen = ink(light: (0.50, 0.28, 0.63), dark: (0.78, 0.60, 0.90))
    static let worker = Color(red: 0.85, green: 0.65, blue: 0.16)
    static let drone = Color(red: 0.42, green: 0.42, blue: 0.46)

    static let alarm = ink(light: (0.72, 0.16, 0.13), dark: (0.98, 0.50, 0.45))
    static let caution = ink(light: (0.57, 0.29, 0.02), dark: (0.96, 0.66, 0.25))
    static let healthy = ink(light: (0.14, 0.44, 0.21), dark: (0.47, 0.80, 0.52))

    // MARK: - Mappings

    static func colour(for kind: BeeKind) -> Color {
        switch kind {
        case .queen: return queen
        case .worker: return worker
        case .drone: return drone
        }
    }

    static func colour(for resource: ResourceKind) -> Color {
        switch resource {
        case .honey: return honeyFill
        case .nectar: return nectar
        case .pollen: return pollen
        case .beeBread: return Color(red: 0.55, green: 0.33, blue: 0.14)
        case .royalJelly: return Color(red: 0.97, green: 0.95, blue: 0.88)
        case .wax: return wax
        case .propolis: return propolis
        case .water: return Color(red: 0.36, green: 0.65, blue: 0.85)
        }
    }

    /// A resource as a symbol beside its name, on a card. Wax and royal jelly
    /// are pale enough as things to vanish on a light one.
    static func symbolColour(for resource: ResourceKind) -> Color {
        switch resource {
        case .honey: return honey
        case .wax, .royalJelly: return comb
        default: return colour(for: resource)
        }
    }

    static func colour(for status: ColonyStatus) -> Color {
        switch status {
        // Grey rather than red. Red is an alarm, and an alarm asks the player
        // to do something; there is nothing left to do about a collapse.
        case .collapsed: return .secondary
        case .critical: return alarm
        case .struggling: return caution
        case .steady: return honey
        case .thriving: return healthy
        }
    }

    /// Used to band the history charts, so a line can be read against the
    /// time of year it happened in. Deliberately muted: these are drawn behind
    /// the data and must never compete with it.
    static func colour(for season: Season) -> Color {
        switch season {
        case .spring: return Color(red: 0.55, green: 0.78, blue: 0.45)
        case .summer: return Color(red: 0.98, green: 0.82, blue: 0.35)
        case .autumn: return Color(red: 0.85, green: 0.55, blue: 0.25)
        case .winter: return Color(red: 0.55, green: 0.68, blue: 0.82)
        }
    }

    /// The seven kinds of country, for the World map.
    ///
    /// In the same family as the season bands above and for the same reason:
    /// these are the ground, and the things that matter — a flower in its
    /// cell, the nest, the wax outline of a plantable cell — are drawn on top
    /// of them. Anything saturated enough to be pretty on its own would drown
    /// the data. They are also kept far apart from one another in hue rather
    /// than in brightness, so that the map still separates for a player who
    /// cannot tell a green from a red.
    static func colour(for biome: Biome) -> Color {
        switch biome {
        case .meadow: return Color(red: 0.66, green: 0.76, blue: 0.50)
        case .hedgerow: return Color(red: 0.47, green: 0.63, blue: 0.42)
        case .woodland: return Color(red: 0.31, green: 0.48, blue: 0.37)
        case .riverbank: return Color(red: 0.51, green: 0.71, blue: 0.70)
        // Pale straw rather than gold: a rape field must not be mistaken for
        // honey, which on this map means something the colony has stored.
        case .farmland: return Color(red: 0.87, green: 0.81, blue: 0.56)
        case .village: return Color(red: 0.78, green: 0.56, blue: 0.45)
        case .heath: return Color(red: 0.64, green: 0.54, blue: 0.68)
        // The far country. Kept in the same muted family, and placed in the
        // gaps the seven leave: ochre, silver-green, rust, blue spruce, sand
        // rose, deep teal and eucalypt grey-blue. Each is a hue apart from
        // its nearest neighbour at home, not just a shade.
        case .prairie: return Color(red: 0.80, green: 0.68, blue: 0.38)
        case .garrigue: return Color(red: 0.70, green: 0.74, blue: 0.66)
        case .savanna: return Color(red: 0.78, green: 0.50, blue: 0.30)
        case .taiga: return Color(red: 0.33, green: 0.43, blue: 0.52)
        case .desert: return Color(red: 0.89, green: 0.72, blue: 0.62)
        case .rainforest: return Color(red: 0.16, green: 0.45, blue: 0.42)
        case .bush: return Color(red: 0.55, green: 0.65, blue: 0.74)
        }
    }

    /// What grows in the country rather than in the garden.
    ///
    /// A leaf green, kept well away from the honey golds the garden's own
    /// plantings are drawn in: on the map the difference between a flower the
    /// player photographed and a stand of heather the bees simply found is the
    /// difference between something they did and something that was there, and
    /// the two must not be read as the same mark. Darker and less saturated
    /// than `healthy`, because there are far more of these than there are
    /// garden cells and a bright one repeated two hundred times is a rash.
    static let wild = Color(red: 0.24, green: 0.45, blue: 0.29)
    /// The same, for words about a wild stand rather than a mark on the map.
    static let wildInk = ink(light: (0.20, 0.40, 0.25), dark: (0.56, 0.78, 0.60))

    /// Ground no bee has been over, and everything past the edge of the world.
    ///
    /// The colour of old wax paper: a map that stops rather than a darkness
    /// that hides something. Nothing is drawn on it, so it is the one colour
    /// here that is allowed to be plain.
    ///
    /// Still paper in dark mode, but paper in a dim room: at full brightness
    /// it was a cream block filling half of an otherwise black screen, and the
    /// brightest thing on it was the part with nothing on it. Not through
    /// `ink`, which pushes dark colours towards white for high contrast — the
    /// wrong way for a background.
    static let fog = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.21, green: 0.20, blue: 0.17, alpha: 1)
            : UIColor(red: 0.94, green: 0.91, blue: 0.83, alpha: 1)
    })

    /// How worried a dashboard tile looks.
    ///
    /// A ramp rather than four unrelated colours, because the tiles are read as
    /// a group: a glance across the grid should sort itself into what is fine,
    /// what is worth a look and what is on fire without anything being read at
    /// all. Green, the app's own gold, amber, red — and the judgement behind
    /// which band a tile is in belongs to `DashboardSummary`, where it can be
    /// tested, rather than to whatever view happens to be drawing it.
    ///
    /// Its own label rather than one more `colour(for:)`, because the engine
    /// has a `Severity` too (`SimEvent.Severity`, below) and the two share a
    /// case name: `Theme.colour(for: .notable)` would have been ambiguous,
    /// and a leading-dot call that is fine today would become ambiguous the
    /// day either enum gained a case the other already has.
    static func colour(forDashboard severity: DashboardSummary.Severity) -> Color {
        switch severity {
        case .calm: return healthy
        case .notable: return honey
        case .caution: return caution
        case .alarm: return alarm
        }
    }

    static func colour(for severity: SimEvent.Severity) -> Color {
        switch severity {
        case .critical: return alarm
        case .warning: return caution
        case .notable: return honey
        case .routine: return .secondary
        }
    }

    static func colour(for stage: DevelopmentStage) -> Color {
        switch stage {
        case .egg: return Color(red: 0.97, green: 0.96, blue: 0.90)
        case .larva: return Color(red: 0.95, green: 0.90, blue: 0.72)
        case .pupa: return Color(red: 0.80, green: 0.66, blue: 0.40)
        case .adult: return worker
        }
    }

    /// A milestone badge's face. Concrete `Color`s on both branches rather
    /// than `.quaternary` and friends, because a ternary of hierarchical
    /// styles has nothing for the compiler to infer a single type from.
    static func badgeFill(earned: Bool) -> AnyShapeStyle {
        earned
            ? AnyShapeStyle(honey.gradient)
            : AnyShapeStyle(Color.secondary.opacity(0.2))
    }

    /// The glyph on it.
    static func badgeGlyph(earned: Bool) -> AnyShapeStyle {
        earned ? AnyShapeStyle(onHoney) : AnyShapeStyle(Color.secondary)
    }

    // MARK: Symbols

    // The engine owns these now — see `Symbols.swift` in the package. They
    // were exhaustive switches over engine types living in a file no compiler
    // on the development machine can see, and two of them were a second and
    // third time over in `WatchTheme` and `WidgetTheme`. `Theme` keeps the
    // colours, because `Color` is SwiftUI and a palette is a house style in a
    // way that "a shield means defence" is not.

    static func symbol(for season: Season) -> String { season.symbolName }

    static func symbol(for sky: Sky) -> String { sky.symbolName }

    static func symbol(for resource: ResourceKind) -> String { resource.symbolName }

    static func symbol(for job: WorkerJob) -> String { job.symbolName }

    static func symbol(for predator: Predator) -> String { predator.symbolName }

    // MARK: - Layout

    static let cardCorner: CGFloat = 16
    static let cardPadding: CGFloat = 16
}

// MARK: - Reusable surfaces

/// The standard panel used throughout the app.
struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(Theme.cardPadding)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Theme.cardCorner))
    }
}

extension View {
    func card() -> some View { modifier(CardBackground()) }
}

/// Buttons side by side while they fit on one line each, and stacked when they
/// do not, rather than squeezed into lumps at the larger text sizes.
struct ButtonRow<Content: View>: View {

    @ViewBuilder var content: Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack { content }
            VStack(alignment: .leading) { content }
        }
    }
}

/// A labelled horizontal bar, used for stores, readiness and health.
struct MeterView: View {

    let label: String
    let value: Double          // 0...1
    // `var` with an explicit default: a `let` optional gets no default in the
    // memberwise initialiser, which made `caption` accidentally mandatory.
    var caption: String? = nil
    var tint: Color = Theme.honey
    var symbolName: String?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if let symbolName {
                    Image(systemName: symbolName)
                        .foregroundStyle(tint)
                        .imageScale(.small)
                }
                Text(label)
                    .font(.subheadline.weight(.medium))
                Spacer()
                if let caption, !dynamicTypeSize.isAccessibilitySize {
                    Text(caption)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        // The label wraps; the number must not, or a reading
                        // becomes "12 patri…".
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }

            // At the accessibility sizes one line beside the label is not
            // room enough for a sentence: "3.5 kg of the 6.8 kg needed" came
            // out as "3.5 kg of the 6.8 kg n…". It gets a line of its own
            // there and as many more as it needs.
            if let caption, dynamicTypeSize.isAccessibilitySize {
                Text(caption)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(.quaternary)
                    Capsule()
                        .fill(tint.gradient)
                        .frame(width: geometry.size.width * min(1, max(0, value)))
                }
            }
            .frame(height: 8)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label)
        .accessibilityValue(caption ?? "\(Int((value * 100).rounded())) percent")
    }
}
