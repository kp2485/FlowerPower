//
//  NewColonyView.swift
//  FlowerPower
//
//  Choosing where a swarm settles.
//
//  Shown in two situations that want almost the same screen: the very first
//  launch, and the moment after a colony has died. The second is the one that
//  matters. Before this existed a dead colony simply stopped: the dashboard
//  read "Critical" for ever, the numbers never moved again, and the three
//  methods on the store that could have started another one — startNewGame,
//  relocateHive, setDifficulty — had no callers anywhere in the app.
//
//  It is deliberately not a defeat screen. Losing a colony is the ordinary
//  arc of beekeeping rather than a failure state, and the honest framing is
//  that a new swarm is looking for somewhere to live. The player's garden
//  comes with them, because those are photographs of real places they went
//  and the flowers are still growing there.
//

import SwiftUI
import FlowerPowerCore
import FlowerPowerGame

struct NewColonyView: View {

    /// What brought the player here, which changes only the words.
    enum Reason {
        /// First launch. There has never been a colony.
        case firstColony
        /// The previous colony died.
        case afterCollapse
        /// The player chose to move an existing colony.
        case relocating
    }

    let reason: Reason
    /// Nil on a first launch, otherwise how the last colony ended, so the
    /// player is told what happened rather than left to guess.
    var epitaph: String?
    /// Where the colony is now, when it is moving. It is not offered: leaving
    /// the comb behind to arrive at the same kind of hole is never the point.
    var currentSite: HiveLocationType? = nil
    /// Offers only sites with more room than `currentSite`. For "Move to a
    /// Larger Cavity", which used to open on a Living Tree whatever the colony
    /// was in, smaller than a cave and all.
    var largerOnly = false
    /// How big the swarm is, where that is the player's to say: a colony
    /// founded from nothing. Nil when the bees are the colony's own, moving.
    var swarm: Binding<FoundingSwarm>? = nil
    let onChoose: (HiveLocationType) -> Void

    @State private var selection: HiveLocationType = .livingTreeCavity
    @State private var isConfirming = false

    private var sites: [HiveLocationType] {
        guard let currentSite else { return HiveLocationType.allCases }
        return HiveLocationType.allCases.filter {
            $0 != currentSite && (!largerOnly || $0.maximumCells > currentSite.maximumCells)
        }
    }

    @Environment(\.isPresented) private var isPresented
    @Environment(\.dismiss) private var dismiss

    /// Flipped once, on appearing, so the collapse gets a single error tap.
    /// The trigger form never fires on its initial value, which is the point:
    /// it is the change from false that plays, and it cannot play twice.
    @State private var hasMourned = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header

                    if let swarm {
                        FoundingSwarmPicker(selection: swarm)
                    }

                    Text("Where the bees settle decides almost everything. A big cavity holds more comb, which is the real limit on how much honey a colony can put away. A well-insulated one costs less honey to keep warm through winter. A small entrance can be held by a handful of guards.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    ForEach(sites, id: \.self) { site in
                        SiteRow(site: site, isSelected: site == selection)
                            .contentShape(Rectangle())
                            .onTapGesture { selection = site }
                            // The row carries the button trait but its tap is
                            // a gesture, and a gesture is not an action a
                            // screen reader can reach on its own.
                            .accessibilityAction { selection = site }
                    }
                }
                .padding()
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // Moving, following a swarm and starting over are all opened
                // as sheets, and swiping down was the only way back out of
                // them. Not after a collapse, where this is the whole screen
                // and there is nothing behind it to go back to.
                if isPresented, reason != .afterCollapse {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    // A move throws away everything the colony has built, and
                    // is the only thing that does so without being asked twice.
                    if reason == .relocating {
                        isConfirming = true
                    } else {
                        onChoose(selection)
                    }
                } label: {
                    Label(actionTitle, systemImage: "hexagon.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.honey)
                .foregroundStyle(Theme.onHoney)
                .controlSize(.large)
                .padding()
                .background(.bar)
            }
            .confirmationDialog(
                "Abandon the nest?",
                isPresented: $isConfirming,
                titleVisibility: .visible
            ) {
                Button("Abscond to \(selection.displayName)", role: .destructive) {
                    onChoose(selection)
                }
                Button("Stay", role: .cancel) {}
            } message: {
                Text("The comb, the stores and all the brood stay behind. This cannot be undone.")
            }
        }
        .onAppear {
            if !sites.contains(selection), let first = sites.first { selection = first }
        }
        .sensoryFeedback(.error, trigger: hasMourned)
        // `onAppear` rather than `task`: this is a one-line main-actor write
        // and the closure here is not @Sendable, so there is no hop to argue
        // about. Setting it a second time changes nothing, so a reappearance
        // cannot play it twice.
        .onAppear {
            if reason == .afterCollapse { hasMourned = true }
        }
    }

    // MARK: - Words

    private var title: String {
        switch reason {
        case .firstColony: return "A New Colony"
        case .afterCollapse: return "Begin Again"
        case .relocating: return "Move the Hive"
        }
    }

    private var actionTitle: String {
        reason == .relocating
            ? "Abscond to Here"
            : "Settle Here"
    }

    @ViewBuilder
    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch reason {
            case .firstColony:
                Text("A swarm has left its old home and is looking for somewhere to live.")
                    .font(.title3.weight(.semibold))
                Text("Once they have settled, photograph the flowers you find and your bees will work them.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

            case .afterCollapse:
                Text("That colony is over.")
                    .font(.title3.weight(.semibold))
                if let epitaph {
                    Text(epitaph)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Text("Most colonies end. A new swarm is looking for a home, and the flowers you photographed are still growing where you found them — your garden comes with you.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

            case .relocating:
                Text("Abandoning the nest for a new site.")
                    .font(.title3.weight(.semibold))
                Text("No colony can carry its comb. The adults go, with what honey they can hold in their crops; the stores, the comb and every larva stay behind. They arrive as a swarm does and start again. Your garden comes with them.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - The swarm

/// How big the swarm is that founds the colony: three sizes real swarms come
/// in (`FoundingSwarm`), with the ordinary one already chosen.
///
/// Shared with `SiteChooserView`, which asks the same thing when a colony is
/// begun again on the map.
struct FoundingSwarmPicker: View {

    @Binding var selection: FoundingSwarm

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("The swarm")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            ForEach(FoundingSwarm.allCases) { swarm in
                let isSelected = swarm == selection
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                        .foregroundStyle(isSelected ? Theme.honey : .secondary)
                        .imageScale(.large)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 4) {
                        // Stacked, not side by side: at the accessibility
                        // sizes the count beside the name is what gets cut.
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(swarm.displayName).font(.headline)
                                Spacer()
                                Text(swarm.size)
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(swarm.displayName).font(.headline)
                                Text(swarm.size)
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Text(swarm.summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .card()
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.cardCorner)
                        .strokeBorder(isSelected ? Theme.honey : .clear, lineWidth: 2)
                }
                .contentShape(Rectangle())
                .onTapGesture { selection = swarm }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction { selection = swarm }
            }

            Text("Where they settle")
                .font(.headline)
                .padding(.top, 6)
                .accessibilityAddTraits(.isHeader)
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: - One site

private struct SiteRow: View {

    let site: HiveLocationType
    let isSelected: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                .foregroundStyle(isSelected ? Theme.honey : .secondary)
                .imageScale(.large)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(site.displayName)
                        .font(.headline)
                    Spacer()
                    Text(site.maximumCells.scaled("cells"))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Text(site.summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 16) {
                    Trait(label: "Room", value: roomFraction, tint: Theme.comb)
                    Trait(label: "Warmth", value: site.insulation, tint: Theme.honey)
                    Trait(label: "Safety", value: site.defensibility, tint: Theme.healthy)
                }
            }
        }
        .card()
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardCorner)
                .strokeBorder(isSelected ? Theme.honey : .clear, lineWidth: 2)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    /// Comb capacity as a fraction of the roomiest site there is, so the three
    /// meters are read on the same scale.
    private var roomFraction: Double {
        let largest = HiveLocationType.allCases.map(\.maximumCells).max() ?? 1
        return Double(site.maximumCells) / Double(largest)
    }
}

private struct Trait: View {
    let label: String
    let value: Double
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Capsule()
                .fill(.quaternary)
                .frame(width: 54, height: 5)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(tint)
                        .frame(width: 54 * min(1, max(0, value)), height: 5)
                }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label)
        .accessibilityValue("\(Int((value * 100).rounded())) percent")
    }
}

// The plain-language site notes moved into the package as
// `HiveLocationType.summary`. They were an exhaustive switch over an engine
// type in a file nothing here can compile, which is exactly the shape of the
// `SimEvent.narration` bug — add a site and one screen silently describes it
// as nothing. `SymbolTests` now checks every site has a sentence.

// MARK: - Preview

#Preview("First colony") {
    NewColonyView(reason: .firstColony) { _ in }
}

#Preview("After a collapse") {
    NewColonyView(
        reason: .afterCollapse,
        epitaph: "The queen failed to return from her mating flight, and the colony had no eggs left to raise another."
    ) { _ in }
}
