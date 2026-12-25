//
//  ColonyDetailViews.swift
//  FlowerPower
//
//  What is behind a tile.
//
//  The dashboard's tiles say one number each, which is the right amount for a
//  glance and not enough to understand anything. These are the pages they open:
//  the full-size section that used to sit unfurled on the dashboard, unchanged
//  and reused rather than rewritten, with two things added that it never had
//  room for.
//
//  The first is a sentence or two saying what the numbers mean. A colony is a
//  superorganism with about nine readings worth watching, and every one of them
//  is a thing a beekeeper knows and a player has no reason to. "Comb occupancy:
//  94%" is not information until somebody says that a colony with nowhere left
//  to put anything raises swarm cells within the week.
//
//  The second is the shape of the number over time, where the record holds it.
//  `HistoryView` has the full set with a range picker; these are the same
//  charts, drawn the same way, looking back two months — because the question a
//  tile raises is almost always "is that going up or down", and answering it
//  should not mean leaving for another screen.
//

import SwiftUI
import Charts
import FlowerPowerCore
import FlowerPowerGame

// MARK: - Routing

/// A tile's page.
///
/// One view rather than eight destinations registered on the stack, so that the
/// dashboard has a single `navigationDestination` and the tile kind — which is
/// the package's enum, not the view's — is the only thing that has to travel.
///
/// The switch sits in a `Group`, the way `HistoryView` and `GardenView` put
/// their branches, so the body is one view with a builder inside it rather
/// than a bare switch leaning on `body`'s implicit builder. Every page is
/// `private` to this file, like everything else in it: nothing outside needs
/// to name them, and this router is the only way in.
struct ColonyDetailView: View {

    let kind: DashboardSummary.Tile.Kind
    var onPhotograph: () -> Void = {}

    var body: some View {
        Group {
            switch kind {
            case .stores: StoresDetailView()
            case .population: PopulationDetailView()
            case .queen: QueenDetailView()
            // The entrance is part of the nest, and the intake is the honey's
            // story; each opens the page with the chart for it.
            case .nest, .entrance: NestDetailView()
            case .health: HealthDetailView()
            case .honey, .intake: HoneyDetailView()
            // Two lines on the overview, one page: what is in bloom and what
            // is out there to photograph are the same question from either
            // side.
            case .forage, .lookFor: ForageDetailView(onPhotograph: onPhotograph)
            case .record: RecordDetailView()
            }
        }
    }
}

// MARK: - Stores

private struct StoresDetailView: View {

    @Environment(GameStore.self) private var store

    var body: some View {
        DetailPage("Stores") {
            StoresSection(
                stores: store.snapshot.stores,
                season: store.snapshot.season,
                banked: store.snapshot.honeyTaken
            )

            Explainer(
                "Everything edible in the comb, counted as the honey it is worth. "
                + "The number that decides whether the colony sees spring is the "
                + "gap between what is in there and what the winter will cost — "
                + "and the cost moves, because it is set by the size of the "
                + "cluster that has to be kept alive. A small colony needs less. "
                + ColonyScale.explanation
            )

            StoresTrace(samples: store.history.recent(60))
        }
    }
}

// MARK: - Population

private struct PopulationDetailView: View {

    @Environment(GameStore.self) private var store

    var body: some View {
        DetailPage("Population") {
            PopulationSection(population: store.snapshot.population)

            Explainer(
                "A summer worker lives about six weeks and a winter one about six "
                + "months, so the same count means two quite different things in "
                + "July and in October. What is worth watching is the brood: a "
                + "colony with eggs and larvae in it is a colony that will still "
                + "be here in a month, whatever the adults are doing today. "
                + ColonyScale.beesExplanation
            )

            PopulationTrace(samples: store.history.recent(60))
        }
    }
}

// MARK: - Queen

private struct QueenDetailView: View {

    @Environment(GameStore.self) private var store

    var body: some View {
        DetailPage("Queen") {
            QueenSection(queen: store.snapshot.queen)

            Explainer(
                "One queen lays every egg in the nest, so everything downstream of "
                + "her — the brood, next month's foragers, the colony's ability to "
                + "replace its losses — is her. She mates once, in the air, with a "
                + "dozen or more drones and never again, and the sperm she stored "
                + "on that flight has to last her life. A queen who mated poorly "
                + "runs out and begins laying only drones, which is the end of the "
                + "colony unless it supersedes her first."
            )

            NavigationLink {
                LineageView()
            } label: {
                Label("The whole line", systemImage: "crown.fill")
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(Theme.queen)
        }
    }
}

// MARK: - Nest

private struct NestDetailView: View {

    @Environment(GameStore.self) private var store

    var body: some View {
        DetailPage("Nest") {
            NestConditionSection(nest: store.snapshot.nest, canAffordComb: store.snapshot.canAffordComb)

            Explainer(
                "Brood needs thirty-five degrees, give or take one, and the colony "
                + "holds it there through a January night by shivering — which is "
                + "paid for out of the larder. How flat the nest line stays while "
                + "the outside one swings is the clearest thing a colony does that "
                + "cannot be seen from the entrance. Comb space, meanwhile, is what "
                + "limits how much they can store: a nest with nowhere left to put "
                + "anything raises swarm cells within the week."
            )

            TemperatureTrace(samples: store.history.recent(60))
        }
    }
}

// MARK: - Health

private struct HealthDetailView: View {

    @Environment(GameStore.self) private var store

    var body: some View {
        DetailPage("Health") {
            HealthSection(health: store.snapshot.health)

            Explainer(
                "Nothing here is treated with anything. The colony's own defences "
                + "are what work on it: hygienic bees uncap infested cells and "
                + "throw the brood out, and how many of them there are comes from "
                + "the queen. A well-mated queen with a dozen fathers behind her "
                + "brood is the difference between a mite load that plateaus and "
                + "one that does not."
            )
        }
    }
}

// MARK: - Honey

private struct HoneyDetailView: View {

    @Environment(GameStore.self) private var store

    var body: some View {
        DetailPage("Honey") {
            HoneyDecisionCard(snapshot: store.snapshot)

            // The card above already says what a surplus is; this says how
            // it moves through the year, which it did not.
            Explainer(
                "The winter is reckoned for the "
                + "colony as it stands, so at midsummer, with the nest at its "
                + "fullest, the reserve is at its largest; it shrinks as the "
                + "summer bees die off, and the crop is usually taken in autumn. "
                + "Anything taken stays yours: a colony that turns out to be "
                + "short can be given it back."
            )

            IntakeTrace(samples: store.history.recent(60))
        }
    }
}

// MARK: - Forage

private struct ForageDetailView: View {

    @Environment(GameStore.self) private var store
    var onPhotograph: () -> Void

    /// For the bloom prompt, which works from the real calendar. The same
    /// preference the Garden and the Collection read, under the same key.
    @AppStorage("hemisphere") private var hemisphereRaw = Hemisphere.likelyHere.rawValue

    private var snapshot: ColonySnapshot { store.snapshot }

    /// Everything the bees can actually work today, the player's flowers first
    /// — that is the half of it they can do something about.
    ///
    /// Wild stands of one plant are folded into a single line. The country
    /// plants the same willow in several places, and the list read "Pussy
    /// Willow, Pussy Willow, Pussy Willow" with two of the three lines
    /// identical. The player's own flowers stay one to a line: each is a
    /// photograph they took.
    private var working: [ForageLine] {
        let garden = snapshot.patches
            .filter { $0.isInBloom && !$0.hasFaded }
            .map { ForageLine(patches: [$0], isWild: false) }
        let wild = Dictionary(
            grouping: snapshot.wildPatches.filter { $0.isInBloom && !$0.hasFaded },
            by: \.speciesName
        )
        .values
        .map { ForageLine(patches: $0.sorted { $0.distanceMetres < $1.distanceMetres }, isWild: true) }
        .sorted { $0.patch.distanceMetres < $1.patch.distanceMetres }
        return garden + wild
    }

    var body: some View {
        DetailPage("Forage") {
            // The gentlest possible way of getting someone outside — and
            // emphatically not hidden in winter. Two plants flower in winter,
            // both of them keystones, and they are the only things that do;
            // that is exactly when it is worth being told. It sat at the foot
            // of the overview until the overview was held to one screen, and
            // the "Look for" line there opens this page to it.
            BloomPromptCard(prompt: BloomPrompt(
                hemisphere: Hemisphere(rawValue: hemisphereRaw) ?? .northern,
                patches: snapshot.patches,
                terrain: snapshot.terrain,
                wildPatches: snapshot.wildPatches
            ), onPhotograph: onPhotograph)

            Explainer(
                "A photograph is a stand of flowers, and a stand does not last. "
                + GardenClock.rule(
                    config: .standard, realSecondsPerTick: SimClock.defaultRealSecondsPerTick
                )
                + " So the garden has to be added to rather than "
                + "collected. What grows wild in the country around the nest the "
                + "bees find on their own, and it is theirs whether you go out or "
                + "not."
            )

            if working.isEmpty {
                ContentUnavailableView(
                    "Nothing in bloom",
                    systemImage: "leaf",
                    description: Text(
                        snapshot.season == .winter
                            ? "Two plants flower in winter and both are keystones. It is worth going to look."
                            : "Nothing you have found is in bloom and in range. Photograph something that is."
                    )
                )
                .frame(maxWidth: .infinity)
                .card()
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle("In bloom", systemImage: "leaf.fill")
                    ForEach(working) { entry in
                        PatchLine(line: entry)
                        if entry.id != working.last?.id {
                            Divider()
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
            }

            // The camera is the bloom card's button at the top of the page,
            // beside the flowers it names; a second one down here was the
            // same button twice.
            IntakeTrace(samples: store.history.recent(60))
        }
    }
}

/// A stand the bees can work, and whether it is one the player went out and
/// found or one that was simply there.
///
/// One stand, or several wild stands of the same plant: `patches` is never
/// empty and is nearest first.
private struct ForageLine: Identifiable {
    let patches: [PatchSummary]
    let isWild: Bool
    /// The nearest stand, which speaks for the line.
    var patch: PatchSummary { patches[0] }
    /// The nearest patch's own identity. A garden patch and a wild one can
    /// never share one — `EntityID`s are unique across the world.
    var id: EntityID { patch.id }
}

/// One stand of flowers, in a line.
private struct PatchLine: View {

    let line: ForageLine
    private var patch: PatchSummary { line.patch }
    private var isWild: Bool { line.isWild }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: isWild ? "leaf.fill" : "camera.macro")
                .foregroundStyle(isWild ? Theme.wild : Theme.honey)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(line.patches.count > 1
                     ? "\(patch.speciesName) ×\(line.patches.count)"
                     : patch.speciesName)
                    .font(.subheadline.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)

                Text(facts)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                // Only worth saying while it is true. A stand at full vigour
                // needs no comment; one that is going is the cue to go out.
                if patch.isFading {
                    Text(String(format: "%.0f%% of the stand left", patch.vigour * 100))
                        .font(.caption2)
                        .foregroundStyle(Theme.caution)
                }
            }

            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    /// How far, who is on it, and whether it is wild, joined with middle
    /// dots. Built as a list of parts rather than one expression of `+` and
    /// ternaries passed to `Text`, which is the shape of expression the type
    /// checker gives up on.
    private var facts: String {
        let near = Int(patch.distanceMetres.rounded())
        let far = Int((line.patches.last?.distanceMetres ?? patch.distanceMetres).rounded())
        var parts: [String] = [near == far ? "\(near) m" : "\(near)–\(far) m"]
        let foragers = line.patches.reduce(0) { $0 + $1.foragersWorkingIt }
        if foragers > 0 {
            parts.append("\(foragers.asBees) working \(line.patches.count > 1 ? "them" : "it")")
        } else {
            parts.append("nobody on \(line.patches.count > 1 ? "them" : "it")")
        }
        if isWild { parts.append("wild") }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Record

private struct RecordDetailView: View {

    @Environment(GameStore.self) private var store

    private var snapshot: ColonySnapshot { store.snapshot }

    var body: some View {
        DetailPage("Record") {
            // The year's account used to appear on the dashboard in winter and
            // nowhere else, which meant that the one thing written to be read
            // was unreachable for three seasons out of four.
            if snapshot.hasSomethingToRead {
                YearInReviewCard(review: snapshot.review(year: snapshot.yearWorthReading))
            }

            RecordLinks()

            // What each account is now sits on its own row, so all that is
            // left to say is the one fact that is about all of them.
            Explainer(
                "Five accounts of the same colony. The record keeps the last two "
                + "years of days — longer than most colonies live."
            )
        }
    }
}

// MARK: - Furniture

/// The shape every detail page has: a scroll of cards on the grouped
/// background, with the tile's own name in the bar.
private struct DetailPage<Content: View>: View {

    let title: String
    let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                content
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(title)
    }
}

/// What the numbers above it mean.
private struct Explainer: View {

    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
    }
}

// MARK: - The charts

/// Stores against what the winter will cost.
///
/// The same marks `HistoryView` draws, because two charts of one quantity that
/// look different are two quantities as far as anybody reading them is
/// concerned.
/// Internal rather than private: the overview draws it too, where a wide
/// screen has the room.
struct StoresTrace: View {

    let samples: [DailySample]

    private var summary: String {
        guard let first = samples.first, let last = samples.last else {
            return "No days recorded."
        }
        let lowest = samples.map(\.edibleEnergy).min() ?? last.edibleEnergy
        let short = last.edibleEnergy < last.winterRequirement
        return "\(samples.count.counted("day")). "
            + "Stores from \(first.edibleEnergy.asWeight) to "
            + "\(last.edibleEnergy.asWeight), lowest \(lowest.asWeight). "
            + "The winter needs \(last.winterRequirement.asWeight), "
            + "so they are \(short ? "short of it" : "ahead of it")."
    }

    var body: some View {
        TraceCard(
            title: "The last two months in the hive",
            symbolName: "drop.fill",
            caption: samples.last.map {
                "\($0.edibleEnergy.asWeight) of the \($0.winterRequirement.asWeight) needed"
            },
            summary: summary,
            samples: samples
        ) {
            Chart {
                ForEach(samples) { sample in
                    // In kilograms, as every figure for stores is said
                    // (`ColonyScale`).
                    AreaMark(
                        x: .value("Day", Double(sample.day)),
                        y: .value("Kilograms", ColonyScale.kilograms(sample.edibleEnergy))
                    )
                    .foregroundStyle(Theme.honey.opacity(0.35))

                    LineMark(
                        x: .value("Day", Double(sample.day)),
                        y: .value("Kilograms", ColonyScale.kilograms(sample.edibleEnergy)),
                        series: .value("Series", "Stores")
                    )
                    .foregroundStyle(by: .value("Series", "Stores"))

                    LineMark(
                        x: .value("Day", Double(sample.day)),
                        y: .value("Kilograms", ColonyScale.kilograms(sample.winterRequirement)),
                        series: .value("Series", "Winter needs")
                    )
                    .foregroundStyle(by: .value("Series", "Winter needs"))
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                }
                .interpolationMethod(.monotone)
            }
            .chartForegroundStyleScale([
                "Stores": Theme.honey,
                "Winter needs": Theme.alarm
            ])
        }
    }
}

/// Adults, brood and winter bees, with the seasons behind them.
/// Internal rather than private, for the same reason as `StoresTrace`.
struct PopulationTrace: View {

    let samples: [DailySample]

    private var spans: [SeasonSpan] { SeasonSpan.spans(covering: samples) }

    /// A little headroom over the tallest line, and the same number the season
    /// bands are drawn to — a band has to be given a height, and giving it one
    /// the scale does not share would clip it.
    private var ceiling: Double {
        let tallest = samples.map { Self.bees(max($0.adults, $0.brood)) }.max() ?? 1
        return max(600, (tallest * 1.1).rounded(.up))
    }

    /// A count as the bees it stands for, sixty to each one the engine
    /// follows (`ColonyScale`). Not rounded to the hundred, as the figures in
    /// words are: a line drawn through rounded points has steps in it.
    private static func bees(_ simulated: Int) -> Double {
        Double(simulated * ColonyScale.beesPerBee)
    }

    private var summary: String {
        guard let first = samples.first, let last = samples.last else {
            return "No days recorded."
        }
        let peak = samples.map(\.adults).max() ?? last.adults
        return "\(samples.count.counted("day")). "
            + "Adults from \(first.adults.asBees) to \(last.adults.asBees), at most \(peak.asBees). "
            + "Brood from \(first.brood.asBees) to \(last.brood.asBees). "
            + "\(last.winterBees.scaled("winter bees")) now."
    }

    var body: some View {
        TraceCard(
            title: "The last two months in the hive",
            symbolName: "person.3.fill",
            caption: samples.last.map { "\($0.adults.asBees) adults, \($0.brood.asBees) brood" },
            summary: summary,
            samples: samples
        ) {
            Chart {
                // A colony halving in size is alarming in June and is simply
                // what October looks like, so the season goes behind the line.
                ForEach(spans) { span in
                    RectangleMark(
                        xStart: .value("From", Double(span.firstDay) - 0.5),
                        xEnd: .value("To", Double(span.lastDay) + 0.5),
                        yStart: .value("Bees", 0.0),
                        yEnd: .value("Bees", ceiling)
                    )
                    .foregroundStyle(Theme.colour(for: span.season).opacity(0.14))
                }

                ForEach(samples) { sample in
                    LineMark(
                        x: .value("Day", Double(sample.day)),
                        y: .value("Bees", Self.bees(sample.adults)),
                        series: .value("Series", "Adults")
                    )
                    .foregroundStyle(by: .value("Series", "Adults"))
                    .lineStyle(by: .value("Series", "Adults"))

                    LineMark(
                        x: .value("Day", Double(sample.day)),
                        y: .value("Bees", Self.bees(sample.brood)),
                        series: .value("Series", "Brood")
                    )
                    .foregroundStyle(by: .value("Series", "Brood"))
                    .lineStyle(by: .value("Series", "Brood"))

                    LineMark(
                        x: .value("Day", Double(sample.day)),
                        y: .value("Bees", Self.bees(sample.winterBees)),
                        series: .value("Series", "Winter bees")
                    )
                    .foregroundStyle(by: .value("Series", "Winter bees"))
                    .lineStyle(by: .value("Series", "Winter bees"))
                }
                .interpolationMethod(.monotone)
            }
            .chartYScale(domain: 0...ceiling)
            .chartForegroundStyleScale([
                "Adults": Theme.honey,
                "Brood": Theme.broodNest,
                "Winter bees": Theme.propolis
            ])
            // Three lines apart by more than hue, as History's are.
            .chartLineStyleScale([
                "Adults": StrokeStyle(lineWidth: 2),
                "Brood": StrokeStyle(lineWidth: 2, dash: [6, 3]),
                "Winter bees": StrokeStyle(lineWidth: 2, dash: [2, 3])
            ])
        }
    }
}

/// The nest against the weather outside.
private struct TemperatureTrace: View {

    let samples: [DailySample]

    private var summary: String {
        guard !samples.isEmpty else { return "No days recorded." }
        let nest = samples.map(\.nestTemperature)
        let outside = samples.map(\.outsideTemperature)
        return "\(samples.count.counted("day")). "
            + "The nest held between \(Int((nest.min() ?? 0).rounded())) and "
            + "\(Int((nest.max() ?? 0).rounded())) degrees, against outside "
            + "\(Int((outside.min() ?? 0).rounded())) to "
            + "\(Int((outside.max() ?? 0).rounded())). Brood needs 35."
    }

    var body: some View {
        TraceCard(
            title: "Nest and outside",
            symbolName: "thermometer.medium",
            caption: samples.last.map {
                "\(Int($0.nestTemperature.rounded()))°C in the nest, "
                    + "\(Int($0.outsideTemperature.rounded()))°C outside"
            },
            summary: summary,
            samples: samples
        ) {
            Chart {
                ForEach(samples) { sample in
                    LineMark(
                        x: .value("Day", Double(sample.day)),
                        y: .value("°C", sample.nestTemperature),
                        series: .value("Series", "Nest")
                    )
                    .foregroundStyle(by: .value("Series", "Nest"))

                    LineMark(
                        x: .value("Day", Double(sample.day)),
                        y: .value("°C", sample.outsideTemperature),
                        series: .value("Series", "Outside")
                    )
                    .foregroundStyle(by: .value("Series", "Outside"))
                }
                .interpolationMethod(.monotone)

                // 35.0 rather than 35: every y value in a chart has to be the
                // same plottable type, and the temperatures are Doubles.
                RuleMark(y: .value("Brood nest", 35.0))
                    .foregroundStyle(Color.secondary.opacity(0.4))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 3]))
            }
            .chartForegroundStyleScale([
                "Nest": Theme.broodNest,
                "Outside": Color(red: 0.36, green: 0.65, blue: 0.85)
            ])
        }
    }
}

/// What came in each day.
private struct IntakeTrace: View {

    let samples: [DailySample]

    private var summary: String {
        guard !samples.isEmpty else { return "No days recorded." }
        let total = samples.reduce(0) { $0 + $1.nectarIntake }
        let best = samples.map(\.nectarIntake).max() ?? 0
        let empty = samples.filter { $0.nectarIntake < 0.5 }.count
        return "\(total.asWeight(of: .nectar)) over \(samples.count.counted("day")). "
            + "The best day brought in \(best.asWeight(of: .nectar)), "
            + "and \(empty.counted("day")) brought in nothing."
    }

    var body: some View {
        TraceCard(
            title: "Nectar brought in",
            symbolName: "arrow.down.to.line",
            caption: samples.last.map { "\($0.nectarIntake.asWeight(of: .nectar)) on the last full day" },
            summary: summary,
            samples: samples
        ) {
            Chart(samples) { sample in
                BarMark(
                    x: .value("Day", Double(sample.day)),
                    y: .value("Kilograms", sample.nectarIntake * ColonyScale.gramsPerUnit(of: .nectar) / 1000)
                )
                .foregroundStyle(Theme.nectar)
            }
        }
    }
}

/// One chart, in the app's card, with the axis treatment they all share.
///
/// A copy of `HistoryView`'s own furniture rather than a shared type, and
/// deliberately: that file is the record's own screen and belongs to it. What
/// is shared is the idiom — the day labels, the leading axis, the chart
/// collapsed to a single accessibility element with the shape of the line read
/// for it, because Swift Charts otherwise publishes several hundred stops that
/// each say a number and none of which says what the chart shows.
private struct TraceCard<Content: View>: View {

    /// Taller with the text, as the History charts are, so the axis labels
    /// do not crowd out the line they label.
    @ScaledMetric private var chartHeight: CGFloat = 160

    let title: String
    let symbolName: String
    let caption: String?
    let summary: String
    /// Passed in so the card can decide there is nothing to draw. A single day
    /// cannot be a line, and an empty chart with axes on it looks like a bug.
    let samples: [DailySample]
    let content: Content

    init(
        title: String,
        symbolName: String,
        caption: String? = nil,
        summary: String,
        samples: [DailySample],
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.symbolName = symbolName
        self.caption = caption
        self.summary = summary
        self.samples = samples
        self.content = content()
    }

    var body: some View {
        if samples.count >= 2 {
            VStack(alignment: .leading, spacing: 8) {
                Label(title, systemImage: symbolName)
                    .font(.subheadline.weight(.semibold))

                if let caption {
                    Text(caption)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                // At least the chart's height, and as much more as the card
                // is given: on a wide screen it sits in a row beside the
                // bloom prompt, and grows to meet that card's foot.
                content
                    .frame(minHeight: chartHeight, maxHeight: .infinity)
                    .chartXScale(domain: samples.dayDomain)
                    .chartXAxis {
                        AxisMarks(values: .automatic(desiredCount: 4)) { value in
                            AxisGridLine()
                            AxisTick()
                            AxisValueLabel {
                                if let day = value.as(Double.self) {
                                    Text(Self.label(forDay: Int(day.rounded())))
                                }
                            }
                        }
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading)
                    }
                    .chartLegend(position: .bottom, alignment: .leading, spacing: 8)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(title) chart")
                    .accessibilityValue(summary)

                NavigationLink {
                    HistoryView()
                } label: {
                    Label("The whole record", systemImage: "chart.xyaxis.line")
                        .font(.caption.weight(.medium))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
    }

    /// Days are counted from the colony's founding, which past the first year
    /// makes for a number nobody can place. The axis shows the day of the year,
    /// with the year alongside once there is more than one.
    private static func label(forDay day: Int) -> String {
        let dayOfYear = day % Season.daysPerYear + 1
        let year = day / Season.daysPerYear + 1
        return year > 1 ? "\(dayOfYear)/y\(year)" : "\(dayOfYear)"
    }
}
