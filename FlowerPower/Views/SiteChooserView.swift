//
//  SiteChooserView.swift
//  FlowerPower
//
//  Choosing where on the map a swarm settles.
//
//  `NewColonyView` asks what kind of hole the bees would like, and is right
//  for the first colony: there is no map yet, so there is nowhere in
//  particular to choose. Every colony after that lives in a country the
//  player has been looking at for months, and the question is the real one —
//  the hollow oak on Long Covert, two kilometres to the north-east, or the
//  church wall at Nettlebed with last year's comb still in it.
//
//  What is being chosen is a place, and a place settles three things at once:
//  the cavity, which is room, warmth and safety as it always was; the ground,
//  which is what grows there and what comes hunting; and the distance, which
//  is how far the bees now fly to the garden. The garden does not come. It is
//  where it was planted.
//

import SwiftUI
import FlowerPowerCore
import FlowerPowerGame

struct SiteChooserView: View {

    /// What brought the player here, which changes the words and whether the
    /// move is confirmed.
    enum Reason {
        /// A swarm has left and the player is going with it.
        case followingSwarm
        /// The colony died. A new swarm arrives the spring after.
        case afterCollapse
        /// The colony the player has is abandoning its nest.
        case relocating
        /// A swarm somebody sent is being settled.
        case adoptingSwarm
        /// A colony on the map has thrown a swarm and the player is going
        /// with it.
        case followingWildSwarm
    }

    let reason: Reason
    let options: [SiteOption]
    /// How the last colony ended, after a collapse.
    var epitaph: String?
    /// Offers only cavities with more room than this, when there are any.
    /// For "Move to a Larger Cavity".
    var largerThan: Int?
    /// The swarm's own debate over these cavities, and how far it has got.
    /// When the scouts have agreed, theirs is the cavity that starts
    /// selected: the bees choose, and the player may overrule them.
    var debate: SwarmDebate?
    var debateRounds = 0
    /// How big the swarm is, when it comes from off the map and so is the
    /// player's to say: beginning again after a collapse.
    var swarm: Binding<FoundingSwarm>? = nil
    let onChoose: (SiteOption) -> Void

    @State private var selection: ChunkCoordinate?
    @State private var isConfirming = false
    @State private var hasMourned = false

    @Environment(\.isPresented) private var isPresented
    @Environment(\.dismiss) private var dismiss

    /// The cavities offered. Larger ones only when that was asked for and the
    /// map has some; all of them otherwise, with a line saying why.
    private var offered: [SiteOption] {
        guard let largerThan else { return options }
        let larger = options.filter { $0.siteType.maximumCells > largerThan }
        return larger.isEmpty ? options : larger
    }

    private var nothingLarger: Bool {
        guard let largerThan else { return false }
        return !options.contains { $0.siteType.maximumCells > largerThan }
    }

    /// Where the scouts have agreed to go, if they have and it is on offer.
    private var scoutsChoice: SiteOption? {
        guard let debate, debate.isDecided(after: debateRounds), let chunk = debate.chosen
        else { return nil }
        return offered.first { $0.chunk == chunk }
    }

    /// Where most of them are dancing for while they still disagree.
    private var scoutsLeaning: SiteOption? {
        guard let debate, reason == .followingSwarm, !debate.isDecided(after: debateRounds),
              let leader = debate.rows(after: debateRounds).first(where: \.isLeading)
        else { return nil }
        return offered.first { $0.chunk == leader.chunk }
    }

    /// What is selected: the player's pick, else where the scouts agreed,
    /// else where they are leaning, else the first on the list.
    private var chosen: SiteOption? {
        offered.first { $0.chunk == selection } ?? scoutsChoice ?? scoutsLeaning ?? offered.first
    }

    /// What the scouts make of a cavity right now, for its row.
    private func scoutsNote(for option: SiteOption) -> String? {
        guard let debate else { return nil }
        if option.chunk == scoutsChoice?.chunk { return "The scouts chose this one." }
        guard !debate.isDecided(after: debateRounds),
              let row = debate.rows(after: debateRounds).first(where: { $0.chunk == option.chunk }),
              row.dancers > 0
        else { return nil }
        return "\(row.tally) dancing for it\(row.isLeading ? ", the most" : "")."
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header

                    if let swarm {
                        FoundingSwarmPicker(selection: swarm)
                    }

                    if nothingLarger {
                        Label(
                            "No cavity your bees know of is bigger than the one they are in. Scouts may find one further out.",
                            systemImage: "exclamationmark.triangle"
                        )
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }

                    if let debate, reason == .followingSwarm {
                        SwarmDebateView(debate: debate, rounds: debateRounds)

                        if let scoutsChoice, let chosen, chosen.chunk != scoutsChoice.chunk {
                            Label(
                                "You are overruling the scouts, who chose the \(scoutsChoice.title) at \(scoutsChoice.placeName).",
                                systemImage: "hand.raised"
                            )
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    ForEach(offered) { option in
                        SiteOptionRow(
                            option: option, isSelected: option.chunk == chosen?.chunk,
                            scoutsNote: scoutsNote(for: option)
                        )
                            .contentShape(Rectangle())
                            .onTapGesture { selection = option.chunk }
                            .accessibilityAction { selection = option.chunk }
                    }
                }
                .padding()
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // Not after a collapse, where this is the whole screen and
                // there is nothing behind it to go back to.
                if isPresented, reason != .afterCollapse {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    guard let chosen else { return }
                    // A move throws away everything the colony has built, and
                    // going with a swarm is leaving the colony for good. Both
                    // are asked twice — and this button stands where "Follow
                    // the Swarm" stood a moment ago, so a second tap meant
                    // for that one would otherwise settle the swarm.
                    if asksTwice {
                        isConfirming = true
                    } else {
                        onChoose(chosen)
                    }
                } label: {
                    Label(actionTitle, systemImage: "hexagon.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.honey)
                .foregroundStyle(Theme.onHoney)
                .controlSize(.large)
                .disabled(chosen == nil)
                // On the button, so the question opens from what was pressed.
                .confirmationDialog(
                    reason == .relocating ? "Abandon the nest?" : "Go with the swarm?",
                    isPresented: $isConfirming,
                    titleVisibility: .visible
                ) {
                    if reason == .relocating {
                        Button("Abscond to \(chosen?.title ?? "Here")", role: .destructive) {
                            if let chosen { onChoose(chosen) }
                        }
                        Button("Stay", role: .cancel) {}
                    } else {
                        Button("Settle There") {
                            if let chosen { onChoose(chosen) }
                        }
                        Button("Not Yet", role: .cancel) {}
                    }
                } message: {
                    Text(confirmation)
                }
                .padding()
                .background(.bar)
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
        .sensoryFeedback(.error, trigger: hasMourned)
        .onAppear {
            if reason == .afterCollapse { hasMourned = true }
        }
    }

    // MARK: - Words

    private var title: String {
        switch reason {
        case .followingSwarm: return "Follow the Swarm"
        case .afterCollapse: return "Begin Again"
        case .relocating: return "Move the Hive"
        case .adoptingSwarm: return "Settle the Swarm"
        case .followingWildSwarm: return "Go With the Swarm"
        }
    }

    /// Whether settling here is asked twice.
    private var asksTwice: Bool {
        switch reason {
        case .relocating, .followingSwarm, .followingWildSwarm: return true
        case .afterCollapse, .adoptingSwarm: return false
        }
    }

    /// What the second asking says.
    private var confirmation: String {
        if reason == .relocating {
            return "The comb, the stores and all the brood stay behind, and so does the garden. This cannot be undone."
        }
        var lines: [String] = []
        if let chosen { lines.append("The \(chosen.title) at \(chosen.placeName).") }
        lines.append("You leave this colony to carry on without you, and start again with the swarm.")
        if let debate, reason == .followingSwarm, let chosen {
            if let scoutsChoice {
                if scoutsChoice.chunk != chosen.chunk {
                    lines.append("The scouts chose the \(scoutsChoice.title) at \(scoutsChoice.placeName). You are taking them somewhere else.")
                }
            } else if debate.hasFailed(after: debateRounds) {
                lines.append("The scouts never agreed. You are deciding for them.")
            } else {
                lines.append("The scouts have not agreed yet. You are deciding for them.")
            }
        }
        return lines.joined(separator: " ")
    }

    /// The heading over a swarm's cavities, which follows its debate: it
    /// went on saying the scouts were out looking after they had agreed.
    private var followingHeadline: String {
        guard let debate else { return "The swarm's scouts are out looking at cavities." }
        if debate.isDecided(after: debateRounds) { return "The swarm's scouts have chosen a cavity." }
        if debate.hasFailed(after: debateRounds) { return "The swarm's scouts could not agree on a cavity." }
        return "The swarm's scouts are out looking at cavities."
    }

    private var actionTitle: String {
        reason == .relocating ? "Abscond to Here" : "Settle Here"
    }

    @ViewBuilder
    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch reason {
            case .followingSwarm:
                Text(followingHeadline)
                    .font(.title3.weight(.semibold))
                Text("Where they settle is the cavity, the ground around it, and how far it is from here. The colony you are leaving stays on the map, and so does the garden: the flowers are where you planted them, and a swarm that goes far has a long flight back.")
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
                Text("Most colonies end. Next spring a swarm will come looking for a home on the same ground. The flowers you photographed are still growing where you planted them, and the comb this colony drew is still in its cavity.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

            case .relocating:
                Text("Abandoning the nest for a new site.")
                    .font(.title3.weight(.semibold))
                Text("No colony can carry its comb. The adults go, with what honey they can hold in their crops; the stores, the comb and every larva stay behind. The garden stays where it is planted, so the further they go, the longer the flight back to it.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

            case .adoptingSwarm:
                Text("Somewhere for the swarm to live.")
                    .font(.title3.weight(.semibold))
                Text("You go with them. The colony you have now stays where it is and carries on without you, and you will see it on the map.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

            case .followingWildSwarm:
                Text("Their scouts are out looking at cavities.")
                    .font(.title3.weight(.semibold))
                Text("These are the cavities in reach of the colony the swarm left, measured from the nest you are in now. You go with them: the colony you have stays where it is and carries on without you, and the garden stays where it is planted.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - One cavity

private struct SiteOptionRow: View {

    let option: SiteOption
    let isSelected: Bool
    var scoutsNote: String?

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                .foregroundStyle(isSelected ? Theme.honey : .secondary)
                .imageScale(.large)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(option.title)
                        .font(.headline)
                    Spacer()
                    Text(option.siteType.maximumCells.scaled("cells"))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Text(whereLine)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(option.siteType.summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if let scoutsNote {
                    Label(scoutsNote, systemImage: "bubble.left.and.bubble.right.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.queen)
                        .fixedSize(horizontal: false, vertical: true)
                }

                ForEach(notes, id: \.self) { note in
                    Label(note, systemImage: "circle.hexagongrid.fill")
                        .font(.caption)
                        .foregroundStyle(Theme.propolis)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack(spacing: 16) {
                    SiteTrait(label: "Room", value: roomFraction, tint: Theme.comb)
                    SiteTrait(label: "Warmth", value: option.siteType.insulation, tint: Theme.honey)
                    SiteTrait(label: "Safety", value: option.siteType.defensibility, tint: Theme.healthy)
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

    /// The place, the ground and the flight, in one line.
    private var whereLine: String {
        let ground = "\(option.placeName), \(option.biome.displayName.lowercased())"
        if option.isPresentNest { return "\(ground). The nest they died in." }
        return "\(ground). \(MapDistance.text(metres: option.distanceMetres, direction: option.direction))."
    }

    /// What is particular to this cavity.
    private var notes: [String] {
        var notes: [String] = []
        if option.combLeft > 0 {
            notes.append("\(option.combLeft.scaled("cells")) of old comb, ready to use.")
        }
        if !option.isPresentNest {
            switch option.past {
            case .stayedBehind: notes.append("The colony you left here did not last.")
            case .swarm: notes.append("A swarm you let go lived here.")
            case .wildSwarm: notes.append("A swarm from a colony of yours lived here.")
            case .died: notes.append("A colony of yours died here.")
            case .abandoned: notes.append("You left this nest once.")
            case nil: break
            }
        }
        if !option.isKnownGround {
            notes.append("Found by the swarm's own scouts. Your foragers have not been there.")
        }
        return notes
    }

    private var roomFraction: Double {
        let largest = HiveLocationType.allCases.map(\.maximumCells).max() ?? 1
        return Double(option.siteType.maximumCells) / Double(largest)
    }
}

/// One of the three bars a cavity is read by.
struct SiteTrait: View {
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

// MARK: - Preview

#Preview("Following a swarm") {
    SiteChooserView(
        reason: .followingSwarm,
        options: [
            SiteOption(
                chunk: ChunkCoordinate(q: 1, r: 0), siteType: .livingTreeCavity,
                feature: .hollowOak, placeName: "Long Covert", biome: .woodland,
                distanceMetres: 1_400, direction: "east", combLeft: 0,
                isKnownGround: true, isPresentNest: false, past: nil
            ),
            SiteOption(
                chunk: ChunkCoordinate(q: -1, r: 1), siteType: .insideWalls,
                feature: .churchWall, placeName: "the Churchyard at Nettlebed", biome: .village,
                distanceMetres: 2_800, direction: "south-west", combLeft: 310,
                isKnownGround: true, isPresentNest: false, past: .stayedBehind
            )
        ]
    ) { _ in }
}
