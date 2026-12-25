//
//  DanceFloorView.swift
//  FlowerPower
//
//  The waggle dance, drawn so that it can be read.
//
//  Everything here is `DanceFloor`'s, in the package: which patches are
//  danced for, the bearing of each from the nest, where the sun stands, how
//  long a bee waggles for that distance. This file only draws it — the
//  dancer on the comb on the left, at the speed she really dances, and on
//  the right the same angle laid out on the ground, so the one can be seen
//  to be the other.
//
//  The two pictures share one arc, in one colour. On the comb it runs from
//  straight up to the line she waggles along. On the compass it runs from
//  the sun to the flowers. That arc is the whole of the code, and a player
//  who has seen it twice can read the next dance without the compass.
//

import SwiftUI
import FlowerPowerCore
import FlowerPowerGame

/// The card on the Nest tab: the dancer, small, and what she is saying.
///
/// The whole of it does not fit here. The comb is pinned to the top of the
/// Nest tab and what scrolls under it is a third of a screen, which is not
/// room for two pictures and three sentences. So this is the door to it: she
/// dances here at her own speed, and the reading is a tap away with the
/// screen to itself.
struct DanceFloorCard: View {

    let snapshot: ColonySnapshot

    @AppStorage("hemisphere") private var hemisphereRaw = Hemisphere.likelyHere.rawValue
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var hemisphere: Hemisphere { Hemisphere(rawValue: hemisphereRaw) ?? .northern }

    var body: some View {
        let dances = DanceFloor.dances(in: snapshot, hemisphere: hemisphere)

        NavigationLink {
            DanceFloorPage()
        } label: {
            HStack(spacing: 14) {
                Group {
                    if let first = dances.first {
                        DanceStage(dance: first, animated: !reduceMotion, annotated: false)
                    } else {
                        QuietComb()
                    }
                }
                .frame(width: 84, height: 84)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text("The dance floor")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    if let first = dances.first {
                        Text(DanceFloor.headline(for: first))
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                        Text(DanceFloor.tally(dances))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text(DanceFloor.quiet(in: snapshot) ?? "Nobody is dancing.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows the dance and how to read it")
    }
}

/// The dance floor with the screen to itself.
struct DanceFloorPage: View {

    @Environment(GameStore.self) private var store
    @AppStorage("hemisphere") private var hemisphereRaw = Hemisphere.likelyHere.rawValue
    @Environment(\.openTab) private var openTab
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The dance being watched. Nil until one is picked, and then the
    /// best-followed is shown.
    @State private var selected: EntityID?

    private var hemisphere: Hemisphere { Hemisphere(rawValue: hemisphereRaw) ?? .northern }

    var body: some View {
        let snapshot = store.snapshot
        let dances = DanceFloor.dances(in: snapshot, hemisphere: hemisphere)
        let watched = dances.first { $0.id == selected } ?? dances.first

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let watched {
                    if dances.count > 1 {
                        picker(dances, watched: watched)
                    }
                    dance(watched)
                } else {
                    quiet(snapshot)
                }
                howWeKnow
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("The Dance Floor")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func dance(_ watched: WaggleDance) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            DanceStage(dance: watched, animated: !reduceMotion, annotated: true)
                .aspectRatio(1.25, contentMode: .fit)
                .accessibilityHidden(true)

            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 5) {
                    DanceCompass(dance: watched)
                        .frame(width: 128, height: 128)
                    Text("On the ground")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(DanceFloor.reading(of: watched).enumerated()), id: \.offset) { step, line in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("\(step + 1)")
                                .font(.caption2.weight(.bold).monospacedDigit())
                                .foregroundStyle(Theme.onHoney)
                                .frame(width: 18, height: 18)
                                .background(Theme.honey, in: Circle())
                            Text(line)
                                .font(.subheadline)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(
                    "A dance for \(watched.flowerName). "
                    + DanceFloor.reading(of: watched).joined(separator: " ")
                )
            }

            Button {
                openTab(.world)
            } label: {
                Label("Find \(watched.flowerName) on the Map", systemImage: "map")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(Theme.honey)

            Text("\(watched.foragers.scaled("foragers")) are flying to it. "
                 + (reduceMotion ? "" : "She dances here at her own speed. ")
                 + "Come back later in the day and the same flowers are danced at a different angle, because the sun has moved.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func quiet(_ snapshot: ColonySnapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            QuietComb()
                .aspectRatio(2.2, contentMode: .fit)
                .accessibilityHidden(true)
            Text(DanceFloor.quiet(in: snapshot) ?? "Nobody is dancing.")
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            Text("Come back in daylight, in flying weather, and the dances can be read here.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var howWeKnow: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle("How we know", systemImage: "text.book.closed")
            ForEach(DanceFloor.howWeKnow, id: \.self) { paragraph in
                Text(paragraph)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    /// One chip a dance, best-followed first.
    private func picker(_ dances: [WaggleDance], watched: WaggleDance) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(dances) { dance in
                    let isWatched = dance.id == watched.id
                    Button {
                        selected = dance.id
                    } label: {
                        HStack(spacing: 5) {
                            if dance.isWild {
                                Image(systemName: "leaf.fill")
                                    .font(.caption2)
                                    .accessibilityHidden(true)
                            }
                            Text(dance.flowerName)
                                .font(.subheadline.weight(.medium))
                            Text(dance.foragers.asBees)
                                .font(.caption.monospacedDigit())
                                .opacity(0.75)
                        }
                        .padding(.vertical, 7)
                        .padding(.horizontal, 12)
                        .foregroundStyle(isWatched ? AnyShapeStyle(Theme.onHoney) : AnyShapeStyle(.primary))
                        .background(
                            isWatched ? AnyShapeStyle(Theme.honey) : AnyShapeStyle(Color(.tertiarySystemFill)),
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(
                        "\(dance.flowerName)\(dance.isWild ? ", wild" : ""), "
                        + "\(dance.foragers.scaled("foragers"))"
                    )
                    .accessibilityAddTraits(isWatched ? .isSelected : [])
                }
            }
        }
        .scrollClipDisabled()
        .sensoryFeedback(.selection, trigger: selected)
    }
}

/// The comb with nobody on it.
private struct QuietComb: View {
    var body: some View {
        Canvas { context, size in
            drawCombCells(in: &context, size: size)
        }
        .background(Theme.comb.opacity(0.28))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Geometry both pictures share

private enum DanceInk {
    /// The arc: the one thing that is the same in both pictures.
    static let arc = Theme.queen
    static let sun = Color(red: 0.96, green: 0.66, blue: 0.10)
}

private extension CGPoint {
    func moved(_ distance: CGFloat, toward degreesClockwiseFromUp: Double) -> CGPoint {
        let radians = degreesClockwiseFromUp * .pi / 180
        return CGPoint(x: x + distance * CGFloat(sin(radians)), y: y - distance * CGFloat(cos(radians)))
    }
}

/// The arc from one direction round to another, the short way, as a path.
/// Directions in degrees clockwise from up, which is how both pictures
/// measure everything.
private func arcPath(centre: CGPoint, radius: CGFloat, from start: Double, sweep: Double) -> Path {
    var path = Path()
    let steps = max(2, Int(abs(sweep) / 4))
    for step in 0...steps {
        let angle = start + sweep * Double(step) / Double(steps)
        let point = centre.moved(radius, toward: angle)
        if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
    }
    return path
}

private func sunMark(at centre: CGPoint, radius: CGFloat, in context: inout GraphicsContext) {
    for ray in 0..<8 {
        var line = Path()
        line.move(to: centre.moved(radius * 1.35, toward: Double(ray) * 45))
        line.addLine(to: centre.moved(radius * 1.85, toward: Double(ray) * 45))
        context.stroke(line, with: .color(DanceInk.sun), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
    }
    context.fill(
        Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)),
        with: .color(DanceInk.sun)
    )
}

/// A few rows of cells behind everything, so it is a comb and not a page.
private func drawCombCells(in context: inout GraphicsContext, size: CGSize) {
    let radius = max(7, min(size.width, size.height) / 11)
    let width = radius * 1.732
    var row = 0
    var y = -radius
    while y < size.height + radius {
        var x = (row % 2 == 0 ? 0 : width / 2) - width
        while x < size.width + width {
            var cell = Path()
            for corner in 0..<6 {
                let point = CGPoint(x: x, y: y).moved(radius, toward: Double(corner) * 60)
                if corner == 0 { cell.move(to: point) } else { cell.addLine(to: point) }
            }
            cell.closeSubpath()
            context.stroke(cell, with: .color(Theme.comb.opacity(0.55)), lineWidth: 1)
            x += width
        }
        y += radius * 1.5
        row += 1
    }
}

// MARK: - On the comb

/// The dancer, on the vertical face of the comb.
///
/// The straight run takes as long as `dance.waggleSeconds` says, the body
/// swings at thirteen times a second as a waggling bee's does, and the
/// return loops alternate right and left. Up the page is up the comb.
private struct DanceStage: View {

    let dance: WaggleDance
    let animated: Bool
    /// The dashed line to the sun, the arc and the figure. Off for the small
    /// one on the Nest tab, which is a dancer and not a diagram.
    let annotated: Bool

    /// Seconds for one return loop. A real one lengthens a little with
    /// distance; it is the waggle that carries the message, so this is held
    /// steady and the waggle is the part kept to the clock.
    private let loopSeconds = 1.7
    private let waggleHertz = 13.0

    var body: some View {
        TimelineView(.animation(paused: !animated)) { timeline in
            Canvas { context, size in
                draw(in: &context, size: size, at: timeline.date.timeIntervalSinceReferenceDate)
            }
        }
        .background(Theme.comb.opacity(0.28))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func draw(in context: inout GraphicsContext, size: CGSize, at time: TimeInterval) {
        let side = min(size.width, size.height)
        // The small one has no sun over it to leave room for, and a figure
        // drawn to the diagram's scale would be a smudge at that size.
        let centre = CGPoint(x: size.width / 2, y: size.height * (annotated ? 0.56 : 0.5))
        let zoom: CGFloat = annotated ? 1 : 2
        let angle = dance.angleFromVertical
        let waggle = max(0.2, dance.waggleSeconds)

        drawCombCells(in: &context, size: size)

        // The run: longer for a longer waggle, within what the picture holds.
        let run = min(side * (annotated ? 0.46 : 0.6), side * (0.20 + 0.075 * CGFloat(waggle)) * zoom)
        let start = centre.moved(run / 2, toward: angle + 180)
        let bulge = min(max(run * 0.55, side * 0.17), side * 0.30)

        // Where a return loop is, a fraction of the way round it.
        func loop(_ fraction: Double, side sign: Double) -> CGPoint {
            let along = CGFloat(cos(.pi * fraction)) * run / 2
            let out = CGFloat(sin(.pi * fraction)) * bulge
            return centre.moved(along, toward: angle).moved(out, toward: angle + 90 * sign)
        }

        // Straight up, and the arc from it to the run.
        if annotated {
            // The sun at the top of the comb wherever the run starts, so
            // that a dance straight down does not push it off the picture.
            let sun = CGPoint(x: start.x, y: side * 0.085)
            var up = Path()
            up.move(to: start)
            up.addLine(to: CGPoint(x: sun.x, y: sun.y + side * 0.06))
            context.stroke(up, with: .color(DanceInk.sun.opacity(0.9)), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
            sunMark(at: sun, radius: side * 0.028, in: &context)

            if abs(angle) >= 3 {
                context.stroke(
                    arcPath(centre: start, radius: side * 0.17, from: 0, sweep: angle),
                    with: .color(DanceInk.arc), style: StrokeStyle(lineWidth: 3, lineCap: .round)
                )
            }
        }

        // The figure she traces: both loops faint, the run as the zigzag it is.
        for sign in [1.0, -1.0] {
            var path = Path()
            for step in 0...24 {
                let point = loop(Double(step) / 24, side: sign)
                if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            context.stroke(path, with: .color(Theme.propolis.opacity(0.28)), lineWidth: 1.2)
        }
        var zigzag = Path()
        let teeth = max(4, Int(waggle * waggleHertz))
        for tooth in 0...teeth {
            let along = run * CGFloat(tooth) / CGFloat(teeth)
            let point = start.moved(along, toward: angle)
                .moved(tooth % 2 == 0 ? side * 0.016 : -side * 0.016, toward: angle + 90)
            if tooth == 0 { zigzag.move(to: point) } else { zigzag.addLine(to: point) }
        }
        context.stroke(zigzag, with: .color(Theme.propolis.opacity(0.55)), lineWidth: 1.2)

        // The bees watching, who are the point of it.
        for (index, follower) in [(-0.62, 0.50), (0.60, 0.62), (-0.30, 0.86), (0.28, 0.92)].enumerated()
        where annotated {
            let place = CGPoint(
                x: centre.x + side * 0.30 * CGFloat(follower.0),
                y: centre.y + side * 0.30 * CGFloat(follower.1)
            )
            let heading = atan2(Double(centre.x - place.x), Double(place.y - centre.y)) * 180 / .pi
            let nod = animated ? sin(time * 3 + Double(index)) * 4 : 0
            drawBee(at: place, heading: heading + nod, length: side * 0.10, opacity: 0.45, in: &context)
        }

        // Where she is now.
        let cycle = 2 * (waggle + loopSeconds)
        let phase = animated ? time.truncatingRemainder(dividingBy: cycle) : 0.5 * waggle
        let half = waggle + loopSeconds
        let within = phase.truncatingRemainder(dividingBy: half)
        let sign: Double = phase < half ? 1 : -1

        let place: CGPoint
        let heading: Double
        if within < waggle {
            let swing = animated ? sin(2 * .pi * waggleHertz * within) : 0
            place = start.moved(run * CGFloat(within / waggle), toward: angle)
                .moved(side * 0.022 * zoom * CGFloat(swing), toward: angle + 90)
            heading = angle + swing * 14
        } else {
            let fraction = (within - waggle) / loopSeconds
            place = loop(fraction, side: sign)
            let ahead = loop(min(1, fraction + 0.03), side: sign)
            heading = atan2(Double(ahead.x - place.x), Double(place.y - ahead.y)) * 180 / .pi
        }
        drawBee(at: place, heading: heading, length: side * 0.15 * zoom, opacity: 1, in: &context)

        // The angle, in figures, out of the dancer's way.
        if annotated, abs(angle) >= 3 {
            let label = Text("\(Int(abs(angle).rounded()))°")
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(DanceInk.arc)
            context.draw(label, at: start.moved(side * 0.25, toward: angle / 2))
        }
    }

    /// A bee from above: wings, striped abdomen, thorax, head. Facing
    /// `heading`, degrees clockwise from up.
    private func drawBee(
        at place: CGPoint, heading: Double, length: CGFloat, opacity: Double,
        in context: inout GraphicsContext
    ) {
        var bee = context
        bee.opacity = opacity
        bee.translateBy(x: place.x, y: place.y)
        bee.rotate(by: .degrees(heading))

        let unit = length / 10
        func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: (x - w / 2) * unit, y: (y - h / 2) * unit, width: w * unit, height: h * unit))
        }

        // Wings, swept back from the thorax.
        for side in [-1.0, 1.0] {
            var wing = bee
            wing.rotate(by: .degrees(side * 28))
            wing.fill(oval(CGFloat(side) * 1.6, 1.2, 2.6, 6.2), with: .color(.white.opacity(0.55)))
            wing.stroke(oval(CGFloat(side) * 1.6, 1.2, 2.6, 6.2), with: .color(Theme.propolis.opacity(0.35)), lineWidth: 0.5)
        }
        // Abdomen, with its bands.
        bee.fill(oval(0, 2.6, 4.2, 6.4), with: .color(Theme.worker))
        for band in [1.4, 3.0, 4.4] {
            bee.fill(oval(0, CGFloat(band), 3.9 - CGFloat(band) * 0.35, 0.8), with: .color(Theme.propolis))
        }
        // Thorax and head.
        bee.fill(oval(0, -1.6, 3.6, 3.4), with: .color(Theme.propolis))
        bee.fill(oval(0, -3.9, 2.6, 2.2), with: .color(.black.opacity(0.8)))
    }
}

// MARK: - On the ground

/// The same angle, north up: the nest, the sun, and the way to the flowers.
private struct DanceCompass: View {

    let dance: WaggleDance

    var body: some View {
        Canvas { context, size in
            let side = min(size.width, size.height)
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            let rim = side * 0.40

            // The dial.
            let dial = Path(ellipseIn: CGRect(x: centre.x - rim, y: centre.y - rim, width: rim * 2, height: rim * 2))
            context.stroke(dial, with: .color(.secondary.opacity(0.45)), lineWidth: 1)
            for tick in 0..<8 {
                var mark = Path()
                mark.move(to: centre.moved(rim, toward: Double(tick) * 45))
                mark.addLine(to: centre.moved(rim * (tick % 2 == 0 ? 0.90 : 0.95), toward: Double(tick) * 45))
                context.stroke(mark, with: .color(.secondary.opacity(0.6)), lineWidth: 1)
            }
            context.draw(
                Text("N").font(.caption2.weight(.bold)).foregroundStyle(.secondary),
                at: centre.moved(rim * 0.74, toward: 0)
            )

            // To the sun, dashed as on the comb.
            var toSun = Path()
            toSun.move(to: centre)
            toSun.addLine(to: centre.moved(rim, toward: dance.sunAzimuth))
            context.stroke(toSun, with: .color(DanceInk.sun.opacity(0.9)), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
            sunMark(at: centre.moved(rim + side * 0.05, toward: dance.sunAzimuth), radius: side * 0.028, in: &context)

            // To the flowers: further out for further away, up to the rim.
            let reach = rim * CGFloat(0.42 + 0.50 * min(1, dance.distanceMetres / 3000))
            let flowers = centre.moved(reach, toward: dance.bearing)
            var toFlowers = Path()
            toFlowers.move(to: centre)
            toFlowers.addLine(to: flowers)
            context.stroke(toFlowers, with: .color(Theme.propolis), style: StrokeStyle(lineWidth: 2, lineCap: .round))

            // The arc from the sun round to the flowers: the dance's angle.
            let angle = dance.angleFromVertical
            if abs(angle) >= 3 {
                context.stroke(
                    arcPath(centre: centre, radius: side * 0.17, from: dance.sunAzimuth, sweep: angle),
                    with: .color(DanceInk.arc), style: StrokeStyle(lineWidth: 3, lineCap: .round)
                )
            }

            // The flowers, and the nest.
            let dot = side * 0.045
            context.fill(
                Path(ellipseIn: CGRect(x: flowers.x - dot, y: flowers.y - dot, width: dot * 2, height: dot * 2)),
                with: .color(dance.isWild ? Theme.wild : Theme.pollen)
            )
            var nest = Path()
            for corner in 0..<6 {
                let point = centre.moved(side * 0.05, toward: Double(corner) * 60)
                if corner == 0 { nest.move(to: point) } else { nest.addLine(to: point) }
            }
            nest.closeSubpath()
            context.fill(nest, with: .color(Theme.honeyFill))
            context.stroke(nest, with: .color(Theme.propolis), lineWidth: 1.5)
        }
        .background(Color(.tertiarySystemFill))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
