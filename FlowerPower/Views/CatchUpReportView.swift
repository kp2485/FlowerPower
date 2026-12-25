//
//  CatchUpReportView.swift
//  FlowerPower
//
//  What happened while you were away.
//
//  This is the payoff screen of an idle game, and it has one job: make the time
//  the player was not looking feel like it mattered. So it leads with the
//  events — a swarm, a new queen, a raid — and treats the raw counts of births
//  and deaths as background.
//
//  It used to lead with all of them, in arrival order, up to sixty sentences
//  deep, which made the screen a wall: a fortnight away put the line saying
//  the queen was lost somewhere between two saying the weather turned, and
//  any chatty kind of event could fill the cap on its own. So the lines come
//  through `ReportDigest`, in the package, which groups them by what a player
//  would call them, counts each group, orders them by how much they matter
//  and caps each one separately. The screen opens as a headline, four
//  numbers, and a row per group that expands on a tap.
//

import SwiftUI
import FlowerPowerCore
import FlowerPowerGame

struct CatchUpReportView: View {

    let report: CatchUpReport
    var onDismiss: () -> Void

    /// The grouping is the package's, done once when the sheet is built
    /// rather than on every redraw: it is a pass over up to sixty events, and
    /// this view redraws each time a group is opened.
    private let digest: ReportDigest

    /// Closes the report onto the Colony tab, where the questions are.
    private let onSeeDecisions: () -> Void

    init(
        report: CatchUpReport,
        onSeeDecisions: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.report = report
        self.onSeeDecisions = onSeeDecisions
        self.onDismiss = onDismiss
        digest = ReportDigest(report: report)
    }

    @Environment(GameStore.self) private var store

    /// Flipped once, on appearing, when the report carries a milestone. The
    /// trigger form never plays on its initial value, so this is the change
    /// from false that plays — and it cannot play twice for one report.
    @State private var reachedSomething = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Header(report: report, headline: store.snapshot.headline)

                    // What they are still asking, before any of the
                    // figures: it is the only part of this sheet there is
                    // anything to do about.
                    let waiting = AwayStory.waiting(in: store.snapshot)
                    if !waiting.isEmpty {
                        WaitingCard(waiting: waiting, action: onSeeDecisions)
                    }

                    PopulationChangeCard(report: report)

                    if !digest.isEmpty {
                        HighlightsCard(digest: digest)
                    }

                    // The raids and the infections have their own cards
                    // still, because a count of stores taken and a pathogen's
                    // name are figures the digest's sentences do not carry.
                    if report.storesRaided > 0 || !report.attacks.isEmpty {
                        RaidsCard(report: report)
                    }

                    if !report.newInfections.isEmpty || !report.criticalInfections.isEmpty
                        || !report.clearedInfections.isEmpty {
                        InfectionsCard(report: report)
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("While You Were Away")
            .navigationBarTitleDisplayMode(.inline)
            // A first is the one thing in a catch-up report that is
            // unambiguously good news, which is what makes it the only thing
            // here worth a tap.
            .sensoryFeedback(.success, trigger: reachedSomething)
            .onAppear {
                if !report.milestones.isEmpty { reachedSomething = true }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: onDismiss)
                }
            }
        }
    }
}

// MARK: - Sections

/// How long it was, what happened, and how they are now.
///
/// The middle of those is new. It was a count of days over the colony's
/// present headline, and everything between the two was left to the cards
/// below to add up to.
private struct Header: View {

    let report: CatchUpReport
    let headline: String

    private var story: String { AwayStory.paragraph(for: report) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(AwayStory.elapsed(
                for: report,
                realSecondsPerDay: SimClock.defaultRealSecondsPerTick * Double(SimClock.ticksPerDay)
            ))
            .font(.title3.weight(.semibold))
            .fixedSize(horizontal: false, vertical: true)

            if !story.isEmpty {
                Text(story)
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Label {
                Text("Now: \(headline)")
            } icon: {
                Image(systemName: "hexagon.fill")
                    .foregroundStyle(Theme.honey)
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .accessibilityElement(children: .combine)
    }
}

/// What the colony is still waiting to be told.
///
/// The report ended at the last infection and left the player to find, on
/// the screen behind it, that there were two questions open with a day left
/// on one of them. They are said here, by name, and the button goes to them.
private struct WaitingCard: View {

    let waiting: [String]
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(
                waiting.count == 1 ? "They are asking you something" : "They are asking you \(waiting.count) things",
                systemImage: "questionmark.bubble.fill"
            )

            ForEach(waiting, id: \.self) { question in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: "hexagon")
                        .font(.caption)
                        .foregroundStyle(Theme.honey)
                        .accessibilityHidden(true)
                    Text(question)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button(action: action) {
                Text(waiting.count == 1 ? "Answer It" : "Answer Them")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.honey)
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

private struct HighlightsCard: View {

    let digest: ReportDigest

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            SectionTitle("What happened", systemImage: "sparkles")
                .padding(.bottom, 6)

            ForEach(digest.groups) { group in
                HighlightGroupRow(group: group)

                if group.id != digest.groups.last?.id {
                    Divider()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

/// One heading, shut: a dot for how bad it is, the heading, and the count.
/// Open: the sentences behind it, capped, with a line saying what is left.
private struct HighlightGroupRow: View {

    let group: ReportDigest.Group

    /// The gravest group opens by itself. The one thing this screen must not
    /// do is make a player tap to find out their colony collapsed.
    @State private var isExpanded: Bool
    /// Past the cap, once asked. "And 9 more" was a sentence with nothing
    /// behind it: the lines it counted could not be reached at all.
    @State private var showingAll = false

    private func spoken(_ line: ReportDigest.Line) -> String {
        switch line.severity {
        case .critical: return "Serious: \(line.display)"
        case .warning: return "Warning: \(line.display)"
        default: return line.display
        }
    }

    init(group: ReportDigest.Group) {
        self.group = group
        _isExpanded = State(initialValue: group.severity >= .critical)
    }

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(showingAll ? group.lines : group.visibleLines) { line in
                    HStack(alignment: .top, spacing: 10) {
                        Circle()
                            .fill(Theme.colour(for: line.severity))
                            .frame(width: 7, height: 7)
                            .padding(.top, 6)
                            .accessibilityHidden(true)

                        Text(line.display)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)

                        Spacer(minLength: 0)
                    }
                    // The dot says how much this matters, which a sighted
                    // player reads at a glance and nobody else gets at all.
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(spoken(line))
                }

                if !showingAll, let overflow = group.overflowLine {
                    Button(overflow) { showingAll = true }
                        .font(.caption)
                        .padding(.leading, 17)
                        .accessibilityHint("Shows the rest of this group.")
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 4)
        } label: {
            HStack(spacing: 10) {
                // The heading's own symbol, tinted by the worst thing under
                // it — so the row says what kind of news it is and how bad
                // it is without being read.
                Image(systemName: group.category.symbolName)
                    .foregroundStyle(Theme.colour(for: group.severity))
                    .imageScale(.small)
                    .frame(width: 20)
                    .accessibilityHidden(true)

                // The tally under the heading rather than beside it. Side by
                // side, a long tally squeezed "Forage and weather" onto two
                // centred lines that no longer lined up with the rows above.
                VStack(alignment: .leading, spacing: 2) {
                    Text(group.category.displayName)
                        .font(.subheadline.weight(.medium))
                    Text(group.summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // A disclosure's label is a button's, and a button centres
                // what wraps: the tally's first line sat indented over its
                // second.
                .multilineTextAlignment(.leading)

                Spacer(minLength: 0)
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(group.category.displayName)
            .accessibilityValue(group.summary)
            .accessibilityHint(isExpanded ? "Collapses the lines" : "Expands the lines")
        }
        .tint(Theme.honey)
        .sensoryFeedback(.selection, trigger: isExpanded)
    }
}

private struct PopulationChangeCard: View {

    let report: CatchUpReport

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("The colony", systemImage: "person.3.fill")

            HStack {
                Stat(value: report.eggsLaid, label: "Eggs laid", tint: .primary)
                Stat(value: report.totalEmerged, label: "Emerged", tint: Theme.healthy)
                Stat(value: report.totalDeaths, label: "Died", tint: Theme.alarm)
                Stat(value: report.cellsBuilt, label: "Cells built", tint: Theme.honey)
            }

            let net = report.netPopulationChange
            Label(
                net >= 0 ? "The colony grew by \(net.asBees)" : "The colony shrank by \((-net).asBees)",
                systemImage: net >= 0 ? "arrow.up.right" : "arrow.down.right"
            )
            .font(.subheadline.weight(.medium))
            .foregroundStyle(net >= 0 ? Theme.healthy : Theme.caution)

            // The causes of death, folded away. Nine rows of them under four
            // figures is the sort of thing that makes this screen a wall,
            // and the answer a player wants — how many, and did it grow — is
            // already above. The breakdown is for the one morning in ten
            // when it is not.
            if !report.died.isEmpty {
                DisclosureGroup {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(report.died.sorted(by: { $0.value > $1.value }), id: \.key) { cause, count in
                            HStack {
                                Text(cause.displayName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(count.asBees)
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.top, 6)
                } label: {
                    Text("What they died of")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .accessibilityHint("Expands the causes of death")
                }
                .tint(Theme.honey)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

/// A count of bees, eggs or cells. The engine's figure in, what it stands
/// for out: sixty to each (`ColonyScale`).
private struct Stat: View {

    let value: Int
    let label: String
    let tint: Color

    var body: some View {
        VStack(spacing: 3) {
            Text(value.asBees)
                .font(.title3.weight(.semibold).monospacedDigit())
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label): \(value.asBees)")
    }
}

private struct RaidsCard: View {

    let report: CatchUpReport

    /// The raiders, grouped by the way they attack, gravest way first.
    /// Within a way: most often first, and by name where two came as often,
    /// because a dictionary's own order is a different one every launch.
    private var manners: [(style: AttackStyle, names: String)] {
        let order: [AttackStyle] = [.catastrophic, .entrance, .field, .pilfer, .comb, .parasite]
        let counts = Dictionary(grouping: report.attacks, by: { $0 }).mapValues(\.count)
        return order.compactMap { style in
            let raiders = counts
                .filter { $0.key.attackStyle == style }
                .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key.displayName < $1.key.displayName }
            guard !raiders.isEmpty else { return nil }
            let names = raiders
                .map { $0.value > 1 ? "\($0.key.displayName) ×\($0.value)" : $0.key.displayName }
                .joined(separator: ", ")
            return (style, names)
        }
    }

    private static func phrase(for style: AttackStyle) -> String {
        switch style {
        case .catastrophic: return "Tore at the nest itself"
        case .entrance: return "Came at the entrance"
        case .field: return "Lay in wait among the flowers"
        case .pilfer: return "Stole from the stores"
        case .comb: return "Got into the comb"
        case .parasite: return "Lived on the bees"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("Raids", systemImage: "shield.slash.fill")

            // By how they came, not one glyph a line: the glyph says the
            // manner of the raid, and twelve lines of three glyphs taught
            // nobody what an eye or a door meant. Each manner is said once,
            // in words, with who came that way under it.
            ForEach(manners, id: \.style) { manner in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: manner.style.symbolName)
                        .frame(width: 26)
                        .foregroundStyle(Theme.caution)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Self.phrase(for: manner.style))
                            .font(.subheadline.weight(.medium))
                        Text(manner.names)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }

            if report.storesRaided > 0 {
                Text("\(report.storesRaided.asWeight) of stores taken.")
                    .font(.caption)
                    .foregroundStyle(Theme.alarm)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

private struct InfectionsCard: View {

    let report: CatchUpReport

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("Health", systemImage: "cross.case.fill")

            // Each disease once, with how the absence ended for it. A disease
            // that came and went used to be listed only as having appeared.
            ForEach(Array(Set(report.newInfections).subtracting(report.clearedInfections))
                .sorted { $0.displayName < $1.displayName }, id: \.self) { pathogen in
                Label("\(pathogen.displayName) appeared", systemImage: "microbe.fill")
                    .font(.subheadline)
                    .foregroundStyle(Theme.caution)
            }

            ForEach(Array(Set(report.clearedInfections))
                .sorted { $0.displayName < $1.displayName }, id: \.self) { pathogen in
                Label(report.newInfections.contains(pathogen)
                      ? "\(pathogen.displayName) appeared, and was cleared"
                      : "\(pathogen.displayName) cleared",
                      systemImage: "checkmark.seal.fill")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            ForEach(Array(Set(report.criticalInfections)), id: \.self) { pathogen in
                Label("\(pathogen.displayName) is now critical", systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline)
                    .foregroundStyle(Theme.alarm)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

// The sentence for each event lives in the package, as
// `SimEvent.narration`. It was here, in a target nothing on this machine
// can compile, and had gone non-exhaustive when the engine gained the
// decision events. See EventNarration.swift.
