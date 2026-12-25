//
//  SwarmDebateView.swift
//  FlowerPower
//
//  A swarm choosing where to live, as a tally.
//
//  Everything here is `SwarmDebate`'s, in the package: which cavities the
//  scouts have found, how many are dancing for each, how many it takes. This
//  file draws it. A bar a cavity, filled toward one line that is the same
//  for all of them, because that is what the bees are doing: not voting, but
//  racing to put a quorum at one place.
//

import SwiftUI
import FlowerPowerCore
import FlowerPowerGame

/// The debate as it stands, with every cavity the scouts have found.
struct SwarmDebateView: View {

    let debate: SwarmDebate
    let rounds: Int
    /// Rows to draw before the rest are counted in a line.
    var limit = 6

    @State private var showsSource = false

    var body: some View {
        let rows = debate.rows(after: rounds)

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: icon)
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
                Text(debate.headline(after: rounds))
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(debate.detail(after: rounds))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if !rows.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(rows.prefix(limit)) { row in
                        SwarmDebateRow(row: row)
                    }
                    if rows.count > limit {
                        Text("And \((rows.count - limit).counted("other cavity", plural: "other cavities")) with less.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Label(
                        "The line is \(debate.quorum.formatted()) scouts at one cavity: the quorum.",
                        systemImage: "flag.checkered"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }

            DisclosureGroup(isExpanded: $showsSource) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(SwarmDebate.explanation)
                    Text(SwarmDebate.howWeKnow)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
            } label: {
                Label("How a swarm decides", systemImage: "text.book.closed")
                    .font(.caption.weight(.semibold))
            }
            .tint(Theme.propolis)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var icon: String {
        if debate.isDecided(after: rounds) { return "checkmark.seal.fill" }
        if debate.hasFailed(after: rounds) { return "questionmark.circle" }
        return "bubble.left.and.bubble.right.fill"
    }

    private var tint: Color {
        debate.isDecided(after: rounds) ? Theme.healthy : Theme.queen
    }
}

/// One cavity: its name, its bar, and how many are dancing for it.
private struct SwarmDebateRow: View {

    let row: SwarmDebate.Row

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if dynamicTypeSize.isAccessibilitySize {
                // Three things on a line do not fit at these sizes, and what
                // gave was the place: "the Almsh…", "Low Spi…", on a screen
                // whose whole point is which cavity is which.
                VStack(alignment: .leading, spacing: 2) {
                    title
                    place.fixedSize(horizontal: false, vertical: true)
                    tally
                }
            } else {
                HStack(alignment: .firstTextBaseline) {
                    title
                    place.lineLimit(1)
                    Spacer(minLength: 8)
                    tally
                }
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.comb.opacity(0.25))
                    Capsule()
                        .fill(row.isChosen ? Theme.healthy : (row.isLeading ? Theme.honey : Theme.comb))
                        .frame(width: max(row.dancers > 0 ? 6 : 0, proxy.size.width * row.share))
                }
            }
            .frame(height: 8)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(row.title), \(row.placeName). \(row.tally)."
                + (row.isLeading ? " Leading." : "")
        )
    }

    private var title: some View {
        Text(row.title)
            .font(.subheadline.weight(row.isChosen || row.isLeading ? .semibold : .regular))
    }

    private var place: some View {
        Text(row.placeName)
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    private var tally: some View {
        Text(row.tally)
            .font(.caption.monospacedDigit())
            .foregroundStyle(row.isChosen ? Theme.healthy : .secondary)
    }
}

/// A line of it, for a card that has other things to say.
struct SwarmDebateLine: View {

    let debate: SwarmDebate
    let rounds: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Label(debate.headline(after: rounds), systemImage: "bubble.left.and.bubble.right.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.queen)
            Text(debate.detail(after: rounds))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}
