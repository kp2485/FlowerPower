//
//  GardenView.swift
//  FlowerPower
//
//  Every flower the player has ever found, and the record of what it fed.
//
//  This is the part of the game that outlives the colony. A hive can die; the
//  garden is a year of walks. It is also where sharing lives — a flower you
//  found, with what your bees made of it, sent to somebody.
//
//  Every tile is pressable and every tile is holdable. A long press shows the
//  photograph large with the flower's name and state under it, and the three
//  things there are to do with a flower — send it, say what it is, look it up
//  — without opening anything. None of those actions are new; they are the
//  ones already on the detail sheet and in the capture flow, brought within
//  reach of the grid.
//

import SwiftUI
import Photos
import TipKit
import FlowerPowerCore
import FlowerPowerGame

struct GardenView: View {

    /// Which half of the world the player is in, for the seasonal advice and
    /// the guide's bloom calendar. The same preference `FieldGuideView` and
    /// `CollectionView` read, under the same key.
    @AppStorage("hemisphere") private var hemisphereRaw = Hemisphere.likelyHere.rawValue
    private var hemisphere: Hemisphere { Hemisphere(rawValue: hemisphereRaw) ?? .northern }

    @Environment(GameStore.self) private var store
    var onPhotograph: () -> Void

    @State private var filter: Filter = .all
    /// What the grid has opened, if anything. One piece of state rather than
    /// four booleans, because several `.sheet` modifiers stacked on one view
    /// is a way of finding out which of them SwiftUI honours.
    @State private var route: Route?
    /// Bumped when a tile is opened, so the grid ticks under a finger the way
    /// the rest of the app does.
    @State private var opens = 0

    /// Where a tile can lead. Every case is a screen that already existed.
    enum Route: Identifiable {
        /// The flower, at length.
        case detail(PatchSummary)
        /// Sending it to somebody — the same sheet the detail's toolbar opens.
        case share(PatchSummary)
        /// Saying what it is, as the capture flow lets the player do.
        case identify(PatchSummary)
        /// The catalogue's page for it.
        case guideEntry(FieldGuideEntry)

        var id: String {
            switch self {
            case .detail(let patch): return "detail-\(patch.id.rawValue)"
            case .share(let patch): return "share-\(patch.id.rawValue)"
            case .identify(let patch): return "identify-\(patch.id.rawValue)"
            case .guideEntry(let entry): return "guide-\(entry.id)"
            }
        }
    }

    enum Filter: String, CaseIterable, Identifiable {
        case all = "All"
        case inBloom = "In Bloom"
        case unidentified = "Unidentified"
        case rare = "Rare"

        var id: String { rawValue }
    }

    private var snapshot: ColonySnapshot { store.snapshot }

    private var patches: [PatchSummary] {
        switch filter {
        case .all: return snapshot.patches
        case .inBloom: return snapshot.patches.filter { $0.isInBloom && !$0.hasFaded }
        case .unidentified: return snapshot.patches.filter { !$0.isIdentified }
        case .rare: return snapshot.patches.filter { $0.rarity == .rare }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if snapshot.patches.isEmpty {
                    // The garden is the player's own flowers and stays that
                    // way — but what it says when it is empty depends on
                    // whether the bees have anything else, and since the
                    // world was drawn they usually do.
                    EmptyGardenView(
                        hasWildForage: !snapshot.wildPatches.isEmpty,
                        onPhotograph: onPhotograph
                    )
                } else {
                    gardenGrid
                }
            }
            .navigationTitle("Garden")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    SettingsButton()
                }
                // The guide to everything, as against the garden of what has
                // been found. It belongs next to the camera button: this is
                // the screen somebody opens before going out.
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        FieldGuideView()
                    } label: {
                        Label("Field Guide", systemImage: "book.closed")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    PhotographButton(patches: snapshot.patches, action: onPhotograph)
                }
            }
            .sensoryFeedback(.selection, trigger: opens)
            .sheet(item: $route) { route in
                destination(for: route)
                    .childSheet()
            }
        }
    }

    /// What each route opens.
    ///
    /// A function of its own rather than the switch written into `.sheet`'s
    /// closure: four cases that bind a value, one of them with a trailing
    /// closure and one a stack with a toolbar, is a lot to infer inside a
    /// closure argument, and here the return type is written down. The
    /// guide's page is the one case with a body of its own, for the same
    /// reason.
    @ViewBuilder
    private func destination(for route: Route) -> some View {
        switch route {
        case .detail(let patch):
            FlowerDetailView(patch: patch)
        case .share(let patch):
            ShareFlowerView(patch: patch)
        case .identify(let patch):
            SpeciesPickerView { species in
                store.attachIdentification(
                    species,
                    confidence: SpeciesPickerView.manualConfidence,
                    to: patch.id
                )
            }
        case .guideEntry(let entry):
            guidePage(for: entry)
        }
    }

    private func guidePage(for entry: FieldGuideEntry) -> some View {
        NavigationStack {
            FieldGuideDetailView(entry: entry, hemisphere: hemisphere)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        // `dismiss` here would close the garden, not the
                        // sheet: this is part of the garden's own view.
                        Button("Done") { route = nil }
                    }
                }
        }
    }

    private var gardenGrid: some View {
        ScrollView {
            VStack(spacing: 16) {
                TipView(AppTips.garden)
                // The season outside, not the colony's. The game's year runs
                // in about a month, so its season told the player to look for
                // winter flowers in July — and contradicted the bloom prompt
                // and the Field Guide, which both use this.
                WantedCard(
                    season: RealSeason.current(in: hemisphere),
                    patches: snapshot.patches,
                    onOpen: { species in
                        if let entry = FieldGuide(patches: snapshot.patches).entry(id: species.id) {
                            route = .guideEntry(entry)
                        }
                    },
                    onPhotograph: onPhotograph
                )

                Picker("Filter", selection: $filter) {
                    ForEach(Filter.allCases) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
                .pickerStyle(.segmented)

                if patches.isEmpty {
                    ContentUnavailableView(
                        "Nothing here",
                        systemImage: "line.3.horizontal.decrease.circle",
                        description: Text("No flowers match this filter.")
                    )
                    .padding(.top, 40)
                } else {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 104), spacing: 12)],
                        spacing: 12
                    ) {
                        ForEach(patches) { patch in
                            Button {
                                route = .detail(patch)
                                opens += 1
                            } label: {
                                FlowerThumbnail(patch: patch)
                            }
                            .buttonStyle(.pressableTile)
                            .contextMenu {
                                menu(for: patch)
                            } preview: {
                                FlowerPreview(patch: patch)
                            }
                        }
                    }
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
    }

    /// What a held tile offers.
    ///
    /// Nothing here is invented: opening it is the tap, sharing is the button
    /// in `FlowerDetailView`'s toolbar, naming it is `SpeciesPickerView` as
    /// the capture flow uses it, and the guide page is the one
    /// `FieldGuideView` pushes. The menu is a shortcut past a sheet, not a
    /// second set of features.
    @ViewBuilder
    private func menu(for patch: PatchSummary) -> some View {
        Button("Open", systemImage: "info.circle") {
            route = .detail(patch)
        }

        Button("Send to a Friend", systemImage: "square.and.arrow.up") {
            route = .share(patch)
        }

        // Offered whatever the placement, because a plant put to a family is
        // not identified either and the player may well know the species.
        // The title is bound to a `String` first: a ternary of two string
        // literals passed straight in has two initialisers to choose from.
        let naming: String = patch.isIdentified ? "Name It Again" : "Name It Yourself"
        Button(naming, systemImage: "text.magnifyingglass") {
            route = .identify(patch)
        }

        if let entry = guideEntry(for: patch) {
            Button("Field Guide Entry", systemImage: "book.closed") {
                route = .guideEntry(entry)
            }
        }
    }

    /// The guide's page for this flower, when the plant was placed finely
    /// enough for the catalogue to have one. A patch known only to a family
    /// has no species page to open, and offering one would be a lie.
    private func guideEntry(for patch: PatchSummary) -> FieldGuideEntry? {
        guard let taxon = patch.taxon, taxon.rank == .species,
              let species = FlowerCatalogue.all.first(where: { $0.taxon == taxon })
        else { return nil }
        return FieldGuide(patches: snapshot.patches).entry(id: species.id)
    }
}

// MARK: - Wanted

/// The garden in a line, and what is worth going out for.
///
/// One card where there were two, and each flower named once. It used to
/// list what was in season and then, underneath, list the keystones among
/// them again in a sentence — the same three names twice on the first
/// screen of the tab, above the photographs the tab is for.
///
/// The flowers are posters: tap one and the Field Guide opens at it, which
/// is what somebody about to go and look for rosemary wants next. One the
/// garden already has, and that has not gone over, is ticked off.
private struct WantedCard: View {

    let season: Season
    let patches: [PatchSummary]
    let onOpen: (FlowerSpecies) -> Void
    let onPhotograph: () -> Void

    /// Keystones first, then whatever else is out, each once.
    private var wanted: [FlowerSpecies] {
        var seen: Set<String> = []
        var found: [FlowerSpecies] = []
        for species in FlowerCatalogue.keystones(for: season) + FlowerCatalogue.inBloom(during: season)
        where seen.insert(species.id).inserted {
            found.append(species)
        }
        return Array(found.prefix(6))
    }

    private var keystoneIDs: Set<String> {
        Set(FlowerCatalogue.keystones(for: season).map(\.id))
    }

    /// Whether the garden has a living stand of it.
    private func isInTheGarden(_ species: FlowerSpecies) -> Bool {
        patches.contains { $0.taxon == species.taxon && !$0.hasFaded }
    }

    private var summary: GardenClock.Summary { GardenClock.summary(of: patches) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // What the garden has, and what happens to it next.
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                PetalClock(petals: summary.isSpent ? 0 : GardenClock.petalCount)
                    .frame(width: 18, height: 18)
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 3 }
                    .accessibilityHidden(true)
                Text(GardenClock.sentence(for: summary, now: .now))
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if summary.isSpent {
                Button(action: onPhotograph) {
                    Label("Photograph a Flower", systemImage: "camera.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.honey)
            }

            Divider()

            Label(
                "Out your way this \(season.displayName.lowercased())",
                systemImage: Theme.symbol(for: season)
            )
            .font(.subheadline.weight(.semibold))

            if wanted.isEmpty {
                Text("Almost nothing flowers outside now. Your bees are living on what they stored.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(wanted, id: \.id) { species in
                            poster(for: species)
                        }
                    }
                    // Room for the shadowless edge of the last one to show
                    // there is more to the right.
                    .padding(.trailing, 24)
                }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()

                if wanted.contains(where: { keystoneIDs.contains($0.id) }) {
                    Label(
                        "Flowers when little else does, and is worth far more than its yield suggests.",
                        systemImage: "star.fill"
                    )
                    .font(.caption2)
                    .foregroundStyle(Theme.honey)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func poster(for species: FlowerSpecies) -> some View {
        let found = isInTheGarden(species)
        let keystone = keystoneIDs.contains(species.id)
        return Button {
            onOpen(species)
        } label: {
            HStack(spacing: 5) {
                if found {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Theme.healthy)
                } else if keystone {
                    Image(systemName: "star.fill")
                        .foregroundStyle(Theme.honey)
                }
                Text(species.commonName)
                    .strikethrough(found, color: .secondary)
                    .foregroundStyle(found ? .secondary : .primary)
            }
            .font(.footnote.weight(.medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.quaternary.opacity(found ? 0.4 : 0.8), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(species.commonName)
        .accessibilityValue(
            found ? "In your garden" : keystone ? "A keystone, worth finding" : "Out now"
        )
        .accessibilityHint("Opens its page in the Field Guide")
    }
}

// MARK: - The petal clock

/// A flower that loses a petal for every fifth of its life that has gone.
///
/// What a photograph has left, drawn as the thing it is. Five petals on the
/// day it was taken; one hanging on at the end; a bare centre once the stand
/// has gone over. Where each fallen petal was is left as a faint outline, so
/// a flower with two is read as "two of five" and not as a different flower.
struct PetalClock: View {

    /// How many are left, of `GardenClock.petalCount`.
    let petals: Int
    var tint: Color = Theme.pollen

    var body: some View {
        Canvas { context, size in
            let side = min(size.width, size.height)
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            let count = GardenClock.petalCount
            let petal = CGRect(
                x: -side * 0.15, y: -side * 0.49, width: side * 0.30, height: side * 0.40
            )

            for index in 0..<count {
                var layer = context
                layer.translateBy(x: centre.x, y: centre.y)
                layer.rotate(by: .degrees(Double(index) * 360 / Double(count)))
                let path = Path(ellipseIn: petal)
                // They fall clockwise from the top, so the last one left is
                // the one a clock's hand would reach last.
                if index >= count - petals {
                    layer.fill(path, with: .color(tint))
                } else {
                    layer.stroke(path, with: .color(tint.opacity(0.35)), lineWidth: max(0.5, side * 0.04))
                }
            }

            let heart = side * 0.13
            context.fill(
                Path(ellipseIn: CGRect(
                    x: centre.x - heart, y: centre.y - heart, width: heart * 2, height: heart * 2
                )),
                with: .color(petals > 0 ? Theme.nectar : tint.opacity(0.45))
            )
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Thumbnail

private struct FlowerThumbnail: View {

    let patch: PatchSummary

    var body: some View {
        VStack(spacing: 0) {
            PhotoThumbnail(localIdentifier: patch.photoLocalIdentifier)
                .aspectRatio(1, contentMode: .fill)
                .frame(maxWidth: .infinity)
                .clipped()
                .overlay(alignment: .topTrailing) {
                    if patch.rarity != .common {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .padding(5)
                            .background(.ultraThinMaterial, in: Circle())
                            .padding(4)
                            .accessibilityHidden(true)
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    // How long it has, in the player's days, and a flower
                    // that has lost that share of its petals. On every tile
                    // and not only the ones in trouble: "five days" on a
                    // photograph taken this morning is the thing the game
                    // most needs somebody to know.
                    if !clockText.isEmpty {
                        HStack(spacing: 4) {
                            PetalClock(petals: GardenClock.petals(for: patch))
                                .frame(width: 13, height: 13)
                            Text(clockText)
                                .font(.caption2.weight(.medium))
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(4)
                        .opacity(patch.hasFaded ? 0.85 : 1)
                    }
                }
                .saturation(patch.hasFaded ? 0.25 : 1)

            VStack(alignment: .leading, spacing: 2) {
                Text(patch.speciesName)
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
                    .foregroundStyle(patch.isIdentified ? .primary : .secondary)

                ProgressView(value: patch.hasFaded ? 0 : patch.remainingFraction)
                    .tint(Theme.nectar)
                    .scaleEffect(y: 0.6, anchor: .center)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(8)
        }
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(spokenName)
        .accessibilityValue(
            patch.hasFaded
                ? "Gone over"
                : "\(GardenClock.line(for: patch, now: .now)). "
                    + "\(Int((patch.remainingFraction * 100).rounded())) percent forage left"
        )
    }

    /// The pill's words: how long is left, or that it is out of season, or
    /// that it has gone. Nothing for a stand that never fades and is out.
    private var clockText: String {
        if patch.hasFaded { return "Gone over" }
        if !patch.isInBloom { return "Out of season" }
        return GardenClock.badge(for: patch, now: .now)
    }

    /// The star and the "out of season" pill are the two things a tile says
    /// with a badge rather than a word, so the label says them instead.
    private var spokenName: String {
        var parts = [patch.speciesName]
        if patch.rarity != .common { parts.append(patch.rarity.displayName.lowercased()) }
        if !patch.isInBloom { parts.append("out of season") }
        return parts.joined(separator: ", ")
    }
}

/// What a held tile lifts off the grid: the photograph, large, and the three
/// things about it that are true today.
///
/// Deliberately not the detail sheet in miniature. A context-menu preview is
/// read in the second before a finger moves to the menu, so it carries the
/// picture and a line, and everything else waits for the tap.
private struct FlowerPreview: View {

    let patch: PatchSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PhotoThumbnail(localIdentifier: patch.photoLocalIdentifier)
                .aspectRatio(1, contentMode: .fit)
                .frame(width: 260, height: 260)
                .clipped()

            VStack(alignment: .leading, spacing: 3) {
                Text(patch.speciesName)
                    .font(.headline)
                    .lineLimit(2)

                if let scientific = patch.scientificName {
                    Text(scientific)
                        .font(.caption.italic())
                        .foregroundStyle(.secondary)
                }

                Text(state)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(width: 260, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(patch.speciesName)
        // The middle dot is a typographic join, not a word.
        .accessibilityValue(parts.joined(separator: ", "))
    }

    /// Where this flower stands today: in bloom or not, how much is left, and
    /// who is on it.
    private var state: String { parts.joined(separator: " · ") }

    private var parts: [String] {
        var parts: [String] = [patch.hasFaded ? "Gone over" : patch.isInBloom ? "In bloom" : "Out of season"]
        parts.append("\(patch.hasFaded ? 0 : Int((patch.remainingFraction * 100).rounded()))% forage left")
        if patch.foragersWorkingIt > 0 {
            parts.append("\(patch.foragersWorkingIt.scaled("bees")) on it")
        }
        if !patch.isIdentified { parts.append("not yet named") }
        return parts
    }
}

/// Loads a thumbnail for a patch.
///
/// Two sources behind one view. A flower the player photographed is a
/// `PHAsset` in their library; one somebody sent them never entered it, on
/// purpose, and lives in the app's own container instead. The identifier says
/// which — see `SharedImageStore`.
struct PhotoThumbnail: View {

    let localIdentifier: String

    @Environment(\.displayScale) private var displayScale
    @State private var image: UIImage?
    /// The pixel bucket the image on screen was loaded for, so a tile that
    /// grows past it reloads and one that wobbles by a point does not.
    @State private var loadedFor: CGFloat = 0
    @State private var side: CGFloat = 0

    var body: some View {
        // The picture is an overlay on a rectangle that takes whatever size
        // it is offered, so a landscape photograph filling a square tile is
        // clipped to the tile rather than reporting its own wider size up
        // to the grid and spilling over its neighbours.
        Rectangle()
            .fill(Theme.wax.opacity(0.5))
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: "photo")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
            .clipped()
        // Measured rather than assumed. Every thumbnail used to be fetched
        // at 400 pixels: enough for a tile, a third of what the detail
        // sheet's full-width square draws on a 3× screen.
        // The scale is captured by value: the measuring closure is
        // `Sendable` and may not reach back into the view for it.
        .onGeometryChange(for: CGFloat.self) { [displayScale] proxy in
            max(proxy.size.width, proxy.size.height) * displayScale
        } action: { pixels in
            side = pixels
        }
        .task(id: "\(localIdentifier)|\(wanted)") { @MainActor in
            guard wanted > 0, wanted > loadedFor || image == nil else { return }
            if let loaded = await PhotoLoader.image(for: localIdentifier, covering: wanted) {
                image = loaded
                loadedFor = wanted
            } else if loadedFor == 0 {
                image = nil
            }
        }
    }

    private var wanted: CGFloat {
        side > 0 ? PhotoLoader.bucket(forPixels: side) : 0
    }
}

// MARK: - Detail and sharing

/// One flower, at length. Not private: the World map opens the same sheet for
/// the same patch, and a flower tapped on the map and a flower tapped in the
/// garden should not be two different descriptions of it.
///
/// At length, but not all at once. This screen used to open with three full
/// cards under the photograph — the patch's state, the species' yield, and
/// the trait diagram — which is four scrolls of text for a question that is
/// usually "is there anything left on it". So the figures worth glancing at
/// sit in a row under the name, and the two cards of prose behind them open
/// on a tap. The diagram is left alone: it is a picture rather than a list,
/// and a picture folded shut says nothing at all.
struct FlowerDetailView: View {

    /// The patch as it was when the sheet opened. What is shown is looked up
    /// live from the store by its id, so the forage left and the bees working
    /// it move with the colony rather than freezing at the moment of the tap.
    private let opened: PatchSummary
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    init(patch: PatchSummary) {
        self.opened = patch
    }

    private var patch: PatchSummary {
        store.snapshot.patches.first { $0.id == opened.id }
            ?? store.snapshot.wildPatches.first { $0.id == opened.id }
            ?? opened
    }
    @State private var isSharing = false
    @State private var isViewingPhoto = false

    /// The catalogue entry when the plant was placed to a species, and the
    /// family's or genus's typical forage when it was placed less precisely —
    /// which is still a real description, and still worth explaining.
    private var species: FlowerSpecies? {
        guard let taxon = patch.taxon else { return nil }
        return FlowerCatalogue.all.first { $0.taxon == taxon }
            ?? FlowerSpecies.generic(for: taxon)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // A square of its own with the picture laid over it. On
                    // the picture itself the ratio took a landscape photo's
                    // width, and the whole sheet went wider than the screen.
                    // A tap opens the photograph whole: the square is a
                    // crop of it, and a player who took the picture wants
                    // to see the picture.
                    Button {
                        isViewingPhoto = true
                    } label: {
                        Color.clear
                            .aspectRatio(1, contentMode: .fit)
                            .overlay { PhotoThumbnail(localIdentifier: patch.photoLocalIdentifier) }
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Your photograph of \(patch.speciesName)")
                    .accessibilityHint("Shows the whole photograph")

                    VStack(alignment: .leading, spacing: 6) {
                        Text(patch.speciesName)
                            .font(.title2.weight(.semibold))

                        if let scientific = species?.scientificName {
                            Text(scientific)
                                .font(.subheadline.italic())
                                .foregroundStyle(.secondary)
                        }

                        Text(patch.discoveredAt.formatted(date: .long, time: .shortened))
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if patch.isShared {
                            Label(
                                patch.sharedBy.map { "Sent by \($0)" } ?? "Sent by a friend",
                                systemImage: "gift.fill"
                            )
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Theme.queen)
                            .padding(.top, 2)
                        }
                    }

                    GlanceRow(patch: patch)

                    PatchStateCard(patch: patch)

                    if let species {
                        FlowerFactsCard(species: species, patch: patch)
                        FloralTraitsView(species: species)
                    }

                    if !patch.isIdentified {
                        Text("Your bees still forage this one, at a reduced yield. A clearer, closer photo may let it be identified.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .topBarLeading) {
                    // Sends the flower itself rather than a picture of it.
                    // This used to be a plain `ShareLink` on the image, which
                    // sent a photograph that was pleasant to receive and fed
                    // nobody's bees.
                    Button {
                        isSharing = true
                    } label: {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                }
            }
            .sheet(isPresented: $isSharing) {
                ShareFlowerView(patch: patch)
            }
            .fullScreenCover(isPresented: $isViewingPhoto) {
                PhotoViewer(localIdentifier: patch.photoLocalIdentifier, title: patch.speciesName)
            }
        }
    }
}

/// The three figures somebody opened this sheet for, on one line.
///
/// A player tapping a thumbnail almost always wants one of: is it flowering,
/// is there anything left, is anyone on it. Answering that above the fold is
/// what lets the cards underneath stay shut.
private struct GlanceRow: View {

    let patch: PatchSummary

    var body: some View {
        HStack(spacing: 10) {
            Figure(
                value: "\(Int(patch.remainingFraction * 100))%",
                label: "Forage left",
                tint: Theme.nectar,
                symbolName: "drop.fill"
            )
            Figure(
                value: patch.foragersWorkingIt.asBees,
                label: "Bees on it",
                tint: Theme.worker,
                symbolName: "circle.hexagongrid.fill"
            )
            Figure(
                value: patch.isInBloom ? "Yes" : "No",
                label: "In bloom",
                tint: patch.isInBloom ? Theme.healthy : Theme.caution,
                symbolName: patch.isInBloom ? "sun.max.fill" : "calendar.badge.exclamationmark"
            )
        }
        .frame(maxWidth: .infinity)
    }

    private struct Figure: View {

        let value: String
        let label: String
        let tint: Color
        let symbolName: String

        var body: some View {
            VStack(spacing: 4) {
                Image(systemName: symbolName)
                    .foregroundStyle(tint)
                    .imageScale(.small)
                Text(value)
                    .font(.title3.weight(.semibold).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityValue(value)
        }
    }
}

/// A card that stays shut until it is asked for.
///
/// One line of summary on the closed row, so that folding a card away never
/// hides the answer — only the working. The chevron and the whole row are the
/// control, which is what `DisclosureGroup` gives for free.
private struct ExpandableCard<Content: View>: View {

    let title: String
    let symbolName: String
    /// The gist, read without opening it.
    let summary: String
    let content: Content

    /// Written out rather than left to the memberwise one, so the trailing
    /// closure is a view builder without relying on the synthesised
    /// initialiser to carry the attribute across.
    init(
        title: String,
        symbolName: String,
        summary: String,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.symbolName = symbolName
        self.summary = summary
        self.content = content()
    }

    /// Shut to begin with, every time. A card that opens by default is the
    /// thing this type exists to stop.
    @State private var isExpanded = false

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            content
                .padding(.top, 10)
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Label(title, systemImage: symbolName)
                    .font(.subheadline.weight(.semibold))
                Text(summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
            .accessibilityHint(isExpanded ? "Collapses the details" : "Expands the details")
        }
        .tint(Theme.honey)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .sensoryFeedback(.selection, trigger: isExpanded)
    }
}

/// What this one patch is doing today, as against what the species is like in
/// general: how much of it is left, how many bees are on it, and whether it is
/// flowering at all. These are facts about the flower in the photograph rather
/// than about its kind, so they sit above the reference material.
private struct PatchStateCard: View {

    let patch: PatchSummary

    /// A stand that has gone over is finished whatever its nectaries still
    /// hold, and its cell has gone back to the garden.
    private var remaining: Double { patch.hasFaded ? 0 : patch.remainingFraction }

    var body: some View {
        ExpandableCard(
            title: "Right now",
            symbolName: "clock.fill",
            summary: summary
        ) {
            details
        }
    }

    /// The closed row's line: how far off it is, and anything wrong with it.
    ///
    /// Not how much is left. The glance row directly above already says
    /// "100% Forage left", and this line used to open by saying it again.
    private var summary: String {
        var parts: [String] = []
        if let cell = patch.cell {
            let metres = Int(Double(HexCoordinate.origin.distance(to: cell)) * HexCoordinate.cellMetres)
            parts.append("\(metres) m from the nest")
        }
        if patch.hasFaded { parts.append("gone over") }
        if !patch.isInBloom { parts.append("not in bloom") }
        if !patch.hasFaded, GardenClock.phase(of: patch) != .lasting {
            parts.append(GardenClock.line(for: patch, now: .now).lowercased())
        }
        return parts.isEmpty ? "Distance, foragers and how long it will last" : parts.joined(separator: ", ").capitalisingFirst
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 14) {
            MeterView(
                label: "Forage remaining",
                value: remaining,
                caption: "\(Int((remaining * 100).rounded()))%",
                tint: Theme.nectar,
                symbolName: "drop.fill"
            )

            LabeledContent("Bees working it", value: patch.foragersWorkingIt.asBees)
                .font(.subheadline)

            // Where it stands. Distance was taken off this screen the day
            // location came out of the app, and rightly: every patch sat at
            // the same nominal 800 m, so the number said nothing. It says
            // something again — a flower in the first ring is worked at a
            // distance efficiency of 0.89 against 0.67, and the player can
            // see which of their flowers are the close ones.
            if let cell = patch.cell, !patch.hasFaded {
                let ring = HexCoordinate.origin.distance(to: cell)
                let metres = Int(Double(ring) * HexCoordinate.cellMetres)

                Label(
                    "In the garden · \(metres) m from the nest, ring \(ring)",
                    systemImage: "mappin.and.ellipse"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                // The middle dot is a typographic join, not a word.
                .accessibilityLabel("In the garden, \(metres) metres from the nest, ring \(ring)")
            }

            if patch.hasFaded {
                Label("Gone over. The bees have finished with it.", systemImage: "leaf.arrow.circlepath")
                    .font(.caption)
                    .foregroundStyle(Theme.caution)
                    .fixedSize(horizontal: false, vertical: true)
            } else if GardenClock.phase(of: patch) != .lasting {
                // The same flower as on its tile, and the same clock: the
                // player's days, not the hive's.
                HStack(spacing: 8) {
                    PetalClock(petals: GardenClock.petals(for: patch))
                        .frame(width: 18, height: 18)
                    Text(GardenClock.line(for: patch, now: .now) + ".")
                        .font(.caption)
                        .foregroundStyle(patch.isFading ? Theme.caution : .secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }

            if !patch.hasFaded, !patch.isInBloom {
                Label("Not in bloom this season", systemImage: "calendar.badge.exclamationmark")
                    .font(.caption)
                    .foregroundStyle(Theme.caution)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct FlowerFactsCard: View {

    let species: FlowerSpecies
    let patch: PatchSummary

    var body: some View {
        ExpandableCard(
            title: "What your bees make of it",
            symbolName: "drop.fill",
            summary: summary
        ) {
            details
        }
    }

    /// The closed row: the yield in a phrase, when it flowers, and the one
    /// word that changes how the plant is worth having.
    private var summary: String {
        var parts: [String] = [
            species.nectarRichness == 0 ? "No nectar, pollen only" : "Nectar and pollen"
        ]
        parts.append(Season.allCases.filter(species.bloomSeasons.contains)
            .map(\.displayName)
            .formatted(.list(type: .and)))
        if species.isKeystone { parts.append("keystone") }
        return parts.joined(separator: " · ")
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 14) {
            MeterView(
                label: "Nectar",
                value: min(1, species.nectarRichness / 2.5),
                caption: species.nectarRichness == 0 ? "None" : nil,
                tint: Theme.nectar,
                symbolName: "drop.fill"
            )
            MeterView(
                label: "Pollen",
                value: min(1, species.pollenRichness / 2.0),
                tint: Theme.pollen,
                symbolName: "circle.grid.3x3.fill"
            )

            LabeledContent("Blooms") {
                Text(Season.allCases
                    .filter(species.bloomSeasons.contains)
                    .map(\.displayName)
                    .formatted(.list(type: .and)))
            }
            .font(.subheadline)

            LabeledContent("Rarity", value: patch.rarity.displayName)
                .font(.subheadline)

            if species.isKeystone {
                Label(
                    "A keystone plant — it flowers when the colony has few other options, which makes it worth more than its yield alone.",
                    systemImage: "star.fill"
                )
                .font(.caption)
                .foregroundStyle(Theme.honey)
                .fixedSize(horizontal: false, vertical: true)
            }

            if species.nectarRichness == 0 {
                Label(
                    "This one offers no nectar at all — only pollen. Your bees take it for the brood, not for honey.",
                    systemImage: "info.circle"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Empty state

private struct EmptyGardenView: View {

    /// Whether there is anything standing wild within flying range. A colony
    /// with a heath at the end of the lane is not being starved by an empty
    /// garden, and telling it so would be a lie the map contradicts.
    var hasWildForage = false
    var onPhotograph: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("No Flowers Yet", systemImage: "camera.macro")
        } description: {
            Text(hasWildForage
                 ? "Your bees are living on what they can find in the country around them. A flower you photograph is far richer than anything wild — it is the difference between getting through the year and getting through the winter."
                 : "Your bees can only eat what you find for them. Photograph a flower to start.")
        } actions: {
            Button("Photograph a Flower", action: onPhotograph)
                .buttonStyle(.borderedProminent)
                .tint(Theme.honey)
                .foregroundStyle(Theme.onHoney)
        }
    }
}

#Preview {
    GardenView(onPhotograph: {})
        .environment(GameStore.preview())
}
