//
//  HistoryView.swift
//  FlowerPower
//
//  The colony's numbers over time.
//
//  The dashboard answers "how is the colony now"; the almanac answers "what
//  happened". Neither answers "is it getting better", which is the question a
//  keeper opening their records actually has. Four charts, all off one record
//  kept in the package: the population with the seasons behind it, the stores
//  against what the winter will cost, the nest against the weather outside,
//  and what came in each day.
//
//  Everything selected, banded or derived here is computed in
//  `FlowerPowerCore`'s `History.swift` — the ranges, the season runs, the
//  readiness, and which recorded day a finger between two of them means — so
//  this file only draws.
//
//  All four charts scrub. A chart you cannot touch is a picture, and the
//  question a keeper has about a line is almost always "what was that day":
//  the dip in the stores, the week the intake stopped. So a drag puts a rule
//  on the day and the caption above the chart turns into that day's reading.
//

import SwiftUI
import Charts
import FlowerPowerCore
import FlowerPowerGame

struct HistoryView: View {

    @Environment(GameStore.self) private var store
    @State private var range: HistoryRange = .month

    private var history: ColonyHistory { store.history }
    private var today: Int { store.snapshot.day }

    /// The days on the page.
    private var samples: [DailySample] {
        history.samples(in: range, endingOn: today)
    }

    /// A single day cannot be a line. The empty state stands until there are
    /// two of them, which is the morning of the colony's second day.
    private var hasEnoughToChart: Bool { samples.count >= 2 }

    var body: some View {
        Group {
            if history.samples.count < 2 {
                ContentUnavailableView(
                    "Nothing to chart yet",
                    systemImage: "chart.xyaxis.line",
                    description: Text("The colony is recorded once a hive day, which is about two hours of yours. Come back then and there will be a line.")
                )
            } else {
                ScrollView {
                    VStack(spacing: 16) {
                        RangePicker(range: $range, history: history, today: today)

                        if hasEnoughToChart {
                            // Identified by the range, so that changing it
                            // builds fresh charts and drops whatever day was
                            // under a finger. A selection carried over into a
                            // different span of days is a readout nobody
                            // asked for.
                            VStack(spacing: 16) {
                                PopulationChart(samples: samples)
                                StoresChart(samples: samples)
                                TemperatureChart(samples: samples)
                                IntakeChart(samples: samples)
                                RecordFootnote(history: history)
                            }
                            .id(range)
                        } else {
                            Text("Not enough of this range has been lived through yet. Try a longer one.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .card()
                        }
                    }
                    .padding()
                }
                .background(Color(.systemGroupedBackground))
            }
        }
        .navigationTitle("History")
    }
}

// MARK: - Range

private struct RangePicker: View {

    @Binding var range: HistoryRange
    let history: ColonyHistory
    let today: Int

    var body: some View {
        Picker("Range", selection: $range) {
            // Only the ranges the record can actually fill, so a colony three
            // weeks old is not offered a year of nothing.
            ForEach(HistoryRange.allCases.filter { history.offers($0, endingOn: today) }) { option in
                Text(option.displayName).tag(option)
            }
        }
        .pickerStyle(.segmented)
    }
}

// MARK: - Population

private struct PopulationChart: View {

    let samples: [DailySample]
    @State private var selectedDay: Double?

    private var selected: DailySample? { samples.sample(nearestTo: selectedDay) }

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

    /// Where the lines start, where they end and how high they got, which is
    /// what somebody reads a population chart for.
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
        ChartCard(
            title: "Population",
            symbolName: "person.3.fill",
            caption: samples.last.map { "\($0.adults.asBees) adults, \($0.brood.asBees) brood" },
            summary: summary,
            selected: selected,
            readout: { "\($0.adults.asBees) adults, \($0.brood.asBees) brood, \($0.winterBees.scaled("winter bees"))" }
        ) {
            Chart {
                SeasonBands(spans: spans, ceiling: ceiling)

                if let day = selected?.day {
                    RuleMark(x: .value("Day", Double(day)))
                        .foregroundStyle(SelectionRule.colour)
                        .lineStyle(SelectionRule.stroke)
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
            // On the `Chart` itself, where the x values are known to be
            // `Double`s — the day number — rather than on a generic card
            // that only knows it holds some view. This hands back a
            // fractional day, and the record turns it into one it holds.
            .chartXSelection(value: $selectedDay)
            .chartXScale(domain: samples.dayDomain)
            .chartYScale(domain: 0...ceiling)
            .chartForegroundStyleScale([
                "Adults": Theme.honey,
                "Brood": Theme.broodNest,
                "Winter bees": Theme.propolis
            ])
            // Three lines apart by more than hue.
            .chartLineStyleScale([
                "Adults": StrokeStyle(lineWidth: 2),
                "Brood": StrokeStyle(lineWidth: 2, dash: [6, 3]),
                "Winter bees": StrokeStyle(lineWidth: 2, dash: [2, 3])
            ])
        }
    }
}

/// The seasons, drawn behind everything else.
///
/// A colony halving in size is alarming in June and is simply what October
/// looks like, and no population chart is readable without knowing which one
/// it is showing. The half-day either side makes a band cover the whole width
/// of the days it holds rather than stopping at their centres; the height is
/// passed in rather than left to the chart, because every bound of a
/// `RectangleMark` has to be given for its type to be inferred.
private struct SeasonBands: ChartContent {

    let spans: [SeasonSpan]
    let ceiling: Double

    var body: some ChartContent {
        ForEach(spans) { span in
            RectangleMark(
                xStart: .value("From", Double(span.firstDay) - 0.5),
                xEnd: .value("To", Double(span.lastDay) + 0.5),
                yStart: .value("Bees", 0.0),
                yEnd: .value("Bees", ceiling)
            )
            .foregroundStyle(Theme.colour(for: span.season).opacity(0.14))
        }
    }
}

/// How the day under the finger is drawn, on every chart the same way.
///
/// The four charts share an x axis — the day — and a mark that looked
/// different on one of them would read as meaning something different. The
/// mark itself is written out in each chart as `if let day { RuleMark(…) }`,
/// the plain idiom, rather than as a `ChartContent` of its own wrapping a
/// `ForEach` over nothing or one thing; what is shared is only its look.
///
/// Computed rather than stored: a stored `static let` has to be `Sendable`
/// under Swift 6, and whether `StrokeStyle` is is a question for the SDK
/// rather than one worth asking here.
private enum SelectionRule {
    static var colour: Color { Color.secondary.opacity(0.55) }
    static var stroke: StrokeStyle { StrokeStyle(lineWidth: 1) }
}

private extension Array where Element == DailySample {

    /// The recorded day a finger at some fractional x means.
    ///
    /// The search is `ColonyHistory`'s, in the package, where it is tested.
    /// This is only the unwrapping and the rounding.
    func sample(nearestTo day: Double?) -> DailySample? {
        guard let day, day.isFinite else { return nil }
        return ColonyHistory.sample(nearestTo: Int(day.rounded()), in: self)
    }
}

// MARK: - Stores

private struct StoresChart: View {

    let samples: [DailySample]
    @State private var selectedDay: Double?

    private var selected: DailySample? { samples.sample(nearestTo: selectedDay) }

    /// The gap between the two lines is the story, so the summary is about
    /// the gap rather than about either line.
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
        ChartCard(
            title: "Stores",
            symbolName: "drop.fill",
            caption: samples.last.map {
                "\($0.edibleEnergy.asWeight) of the \($0.winterRequirement.asWeight) needed"
            },
            summary: summary,
            selected: selected,
            readout: {
                "\($0.edibleEnergy.asWeight) stored, "
                    + "\($0.winterRequirement.asWeight) needed for the winter"
            }
        ) {
            Chart {
                if let day = selected?.day {
                    RuleMark(x: .value("Day", Double(day)))
                        .foregroundStyle(SelectionRule.colour)
                        .lineStyle(SelectionRule.stroke)
                }

                ForEach(samples) { sample in
                    // The stores are the area; the requirement is the line to
                    // stay above. The gap between them is the whole story of
                    // an autumn, and neither on its own says anything.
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
            .chartXSelection(value: $selectedDay)
            .chartXScale(domain: samples.dayDomain)
            .chartForegroundStyleScale([
                "Stores": Theme.honey,
                "Winter needs": Theme.alarm
            ])
        }
    }
}

// MARK: - Temperature

private struct TemperatureChart: View {

    let samples: [DailySample]
    @State private var selectedDay: Double?

    private var selected: DailySample? { samples.sample(nearestTo: selectedDay) }

    /// How steady the nest line is against how far the outside one moves is
    /// the colony's thermoregulation, and it is the one thing here that
    /// cannot be read off the last day alone.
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
        ChartCard(
            title: "Nest and outside",
            symbolName: "thermometer.medium",
            caption: samples.last.map {
                "\(Int($0.nestTemperature.rounded()))°C in the nest, "
                    + "\(Int($0.outsideTemperature.rounded()))°C outside"
            },
            summary: summary,
            selected: selected,
            readout: {
                "\(Int($0.nestTemperature.rounded()))°C in the nest, "
                    + "\(Int($0.outsideTemperature.rounded()))°C outside"
            }
        ) {
            Chart {
                if let day = selected?.day {
                    RuleMark(x: .value("Day", Double(day)))
                        .foregroundStyle(SelectionRule.colour)
                        .lineStyle(SelectionRule.stroke)
                }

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

                // Brood needs 35°C or so. How flat the nest line stays across
                // a cold snap is the colony's thermoregulation, drawn.
                // 35.0 rather than 35: every y value in a chart has to be the
                // same plottable type, and the temperatures are Doubles.
                RuleMark(y: .value("Brood nest", 35.0))
                    .foregroundStyle(Color.secondary.opacity(0.4))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 3]))
            }
            .chartXSelection(value: $selectedDay)
            .chartXScale(domain: samples.dayDomain)
            .chartForegroundStyleScale([
                "Nest": Theme.broodNest,
                "Outside": Color(red: 0.36, green: 0.65, blue: 0.85)
            ])
        }
    }
}

// MARK: - Intake

private struct IntakeChart: View {

    let samples: [DailySample]
    @State private var selectedDay: Double?

    private var selected: DailySample? { samples.sample(nearestTo: selectedDay) }

    /// The total and the empty days. A flow is a handful of very good days
    /// among ordinary ones, and the count of days with nothing is the
    /// clearest sign of a dearth there is.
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
        ChartCard(
            title: "Nectar brought in",
            symbolName: "arrow.down.to.line",
            caption: samples.last.map { "\($0.nectarIntake.asWeight(of: .nectar)) on the last full day" },
            summary: summary,
            selected: selected,
            readout: { "\($0.nectarIntake.asWeight(of: .nectar)) brought in" }
        ) {
            Chart {
                if let day = selected?.day {
                    RuleMark(x: .value("Day", Double(day)))
                        .foregroundStyle(SelectionRule.colour)
                        .lineStyle(SelectionRule.stroke)
                }

                // A bar a day reads well for a month and turns into a smear
                // for a year, so a long range is filled instead. Decided once
                // for the chart rather than once per day inside the `ForEach`,
                // and each shape is its own `ChartContent`, so this builder
                // holds two plain branches and no marks.
                if samples.count > 90 {
                    IntakeArea(samples: samples)
                } else {
                    IntakeBars(samples: samples)
                }
            }
            .chartXSelection(value: $selectedDay)
            .chartXScale(domain: samples.dayDomain)
        }
    }
}

/// A long range's intake, filled.
private struct IntakeArea: ChartContent {

    let samples: [DailySample]

    var body: some ChartContent {
        ForEach(samples) { sample in
            AreaMark(
                x: .value("Day", Double(sample.day)),
                y: .value("Kilograms", sample.nectarIntake * ColonyScale.gramsPerUnit(of: .nectar) / 1000)
            )
            .foregroundStyle(Theme.nectar.gradient)
        }
    }
}

/// A short range's intake, a bar a day.
private struct IntakeBars: ChartContent {

    let samples: [DailySample]

    var body: some ChartContent {
        ForEach(samples) { sample in
            BarMark(
                x: .value("Day", Double(sample.day)),
                y: .value("Kilograms", sample.nectarIntake * ColonyScale.gramsPerUnit(of: .nectar) / 1000)
            )
            .foregroundStyle(Theme.nectar)
        }
    }
}

// MARK: - Furniture

/// One chart, in the app's card, with the axis treatment they all share.
private struct ChartCard<Content: View>: View {

    let title: String
    let symbolName: String
    let caption: String?
    /// The shape of the line, in words. Swift Charts publishes an element per
    /// mark, which on a year of daily samples is several hundred stops that
    /// each say a number and none of which says what the chart shows. The
    /// chart is collapsed to one element and this is read for it.
    let summary: String
    /// The day under the finger, found in the package, or nil. Where the
    /// finger is belongs to the chart above — each of the four is scrubbed
    /// on its own, and `.chartXSelection` goes on its `Chart` — so the card
    /// is only told the answer, and draws the readout and the tick from it.
    let selected: DailySample?
    /// That day's numbers, in the chart's own units.
    let readout: (DailySample) -> String
    let content: Content

    /// Grows with the text, or at the larger sizes the legend and axes took
    /// most of a fixed height and left the line a sliver.
    @ScaledMetric private var chartHeight: CGFloat = 170

    init(
        title: String,
        symbolName: String,
        caption: String? = nil,
        summary: String,
        selected: DailySample?,
        readout: @escaping (DailySample) -> String,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.symbolName = symbolName
        self.caption = caption
        self.summary = summary
        self.selected = selected
        self.readout = readout
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbolName)
                .font(.subheadline.weight(.semibold))

            // Either the last day's figures or — while a finger is down — the
            // day under it, in two lines' room whether it needs them or not.
            // A caption that grew a line as the drag began would move the
            // whole chart out from under the finger reading it.
            if let line = captionLine {
                Text(line)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(selected == nil ? Color.secondary : Color.primary)
                    .lineLimit(2, reservesSpace: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel(spokenCaptionLine ?? line)
            }

            content
                .frame(height: chartHeight)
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
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        // A day at a time as the finger crosses the record. `Int?` is
        // `Equatable`, so letting go — which clears the selection — is a
        // change too, and lands as one tick.
        .sensoryFeedback(.selection, trigger: selected?.day)
    }

    /// The line above the chart: the day under the finger while there is one,
    /// and the last recorded day otherwise.
    private var captionLine: String? {
        guard let selected else { return caption }
        return "Day \(Self.label(forDay: selected.day)) · \(readout(selected))"
    }

    /// The same, said aloud. The middle dot is a typographic join rather than
    /// a word, and "12/y2" is a way of writing a date rather than of saying
    /// one.
    private var spokenCaptionLine: String? {
        guard let selected else { return nil }
        let year = selected.day / Season.daysPerYear + 1
        let dayOfYear = selected.day % Season.daysPerYear + 1
        return "Day \(dayOfYear) of year \(year). \(readout(selected))"
    }

    /// Days are counted from the colony's founding, which past the first year
    /// makes for a number nobody can place. The axis shows the day of the
    /// year, with the year alongside once there is more than one.
    static func label(forDay day: Int) -> String {
        let dayOfYear = day % Season.daysPerYear + 1
        let year = day / Season.daysPerYear + 1
        return year > 1 ? "\(dayOfYear)/y\(year)" : "\(dayOfYear)"
    }
}

/// How far back the record goes, said plainly, because the cap is real and a
/// player looking at a three-year-old colony should know why year one is gone.
private struct RecordFootnote: View {

    let history: ColonyHistory

    var body: some View {
        if let first = history.firstDay, let last = history.lastDay {
            Text("Recorded from day \(first + 1) to day \(last + 1). "
                 + "The colony keeps the last \(ColonyHistory.limit) days.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

extension Array where Element == DailySample {

    /// The days these samples cover, half a day either side so the season
    /// bands — drawn that way — meet the edges. Left to itself a chart's axis
    /// ran from day zero, and thirty days of a two-year-old colony came out
    /// as a sliver at the right-hand edge.
    var dayDomain: ClosedRange<Double> {
        let first = Double(first?.day ?? 0) - 0.5
        let last = Double(last?.day ?? 1) + 0.5
        return first...Swift.max(first + 1, last)
    }
}
