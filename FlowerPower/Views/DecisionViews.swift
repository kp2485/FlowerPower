//
//  DecisionViews.swift
//  FlowerPower
//
//  The decisions, in the app.
//
//  Each of these mirrors a notification's action buttons for a player who
//  opened the app instead. They are cards on the dashboard rather than
//  interruptions: the notification did the interrupting, and here the
//  decision simply waits with the reasons laid out beside it.
//

import SwiftUI
import FlowerPowerCore
import FlowerPowerGame

// MARK: - A siege

struct ThreatDecisionCard: View {

    let threat: ActiveThreat
    let snapshot: ColonySnapshot
    @Environment(GameStore.self) private var store

    /// Answering a decision is the one thing on this screen the player
    /// actually does, so it gets a tap. Counted rather than flagged so a
    /// second answer feels like one too.
    @State private var answers = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: Theme.symbol(for: threat.predator))
                    .foregroundStyle(Theme.alarm)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(threat.predator.displayName) at the nest")
                        .font(.headline)
                    Text(threat.style.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(remaining)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)

            Text(explanation)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if threat.isAnswered(by: snapshot.posture) {
                Label("Holding: \(snapshot.posture.displayName)", systemImage: "checkmark.shield.fill")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.healthy)
            } else if threat.style.hasAnswer {
                VStack(spacing: 8) {
                    ForEach(threat.options.filter { $0 != .instinct }, id: \.self) { posture in
                        Button {
                            if store.respond(to: threat, with: posture) { answers += 1 }
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(posture.displayName).font(.subheadline.weight(.semibold))
                                Text(posture.detail).font(.caption).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.bordered)
                        .tint(Theme.honey)
                    }
                }
                Text("Or let instinct handle it, which is what happens if you do nothing.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .card()
        .sensoryFeedback(.success, trigger: answers)
    }

    private var remaining: String {
        let days = threat.daysRemaining(on: snapshot.day)
        return days <= 0 ? "resolves today" : "\(days.counted("day")) to decide"
    }

    /// The engine owns this now, as `AttackStyle.explanation` — and it gained
    /// something in the move. The two styles with no posture to offer used to
    /// return the empty string, so a card could show a siege and then say
    /// nothing at all about it. They now say that there is nothing to be done,
    /// which is a better thing for a player to read than a blank.
    private var explanation: String { threat.style.explanation }
}

// MARK: - A swarm gathering

struct SwarmDecisionCard: View {

    let swarm: PendingSwarm
    let snapshot: ColonySnapshot
    /// Opens the move. The sheet is the dashboard's, not this card's: a tick
    /// that settled the swarm took the card away, and a sheet belonging to it
    /// vanished in the middle of the player's choosing.
    var onRelocate: () -> Void
    @Environment(GameStore.self) private var store
    @State private var answers = 0

    private var swarmDeadline: String {
        let days = swarm.daysRemaining(on: snapshot.day)
        return days <= 0 ? "any time now" : days.counted("day")
    }

    /// Nothing to offer from the largest cavity there is.
    private var canMoveToLarger: Bool {
        HiveLocationType.allCases.contains { $0.maximumCells > snapshot.nest.siteType.maximumCells }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "arrow.triangle.branch")
                    .foregroundStyle(Theme.caution)
                    .accessibilityHidden(true)
                Text("The colony is preparing to swarm")
                    .font(.headline)
                Spacer()
                Text(swarmDeadline)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .accessibilityElement(children: .combine)

            Text("Swarm cells are started. The old queen will leave with most of the flying bees, and what stays will rest on a virgin queen's mating flight. This is how colonies reproduce — and how most of them end.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if swarm.discouraged {
                Label("Making room. It may still go.", systemImage: "hammer.fill")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.healthy)
            } else if swarm.accepted == true {
                Label("You are letting them go.", systemImage: "bird")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            } else {
                // Space first. It is what a beekeeper actually does about
                // congestion, and the only answer here that does not cost the
                // colony bees.
                // None of these is styled as the recommendation, deliberately.
                // Measured over 200 colonies, making room is worth more than
                // either of the others and more than any of them is worth
                // against simply letting the swarm go — so an interface that
                // pushed one of them forward would be pushing the wrong one.
                // They are alternatives with different costs, and the card
                // says what each costs.
                //
                // Opening the nest up only on its cue, a full nest: there it
                // is worth two points, and offered for the whole swarm window
                // it cost four. Most of a swarm window is not a full nest, and
                // then the card says nothing about comb at all.
                if snapshot.swarmOffersComb {
                    Button {
                        if store.addComb() > 0 { answers += 1 }
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Open the Nest Up").font(.subheadline.weight(.semibold))
                            Text("\(snapshot.combOnOffer.scaled("cells")) of drawn comb, paid for in the honey it takes to make the wax. Room they can use today rather than room they cannot afford to fill.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.bordered)
                    .tint(Theme.honey)
                } else if snapshot.addCombIsOnCue, snapshot.canAddComb {
                    Label(
                        "There is room to open the nest up, but not the honey to draw comb into it — wax costs about seven times its weight in stores.",
                        systemImage: "drop.triangle"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }

                if snapshot.canSplit {
                    Button {
                        if store.splitColony() { answers += 1 }
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Divide Them Yourself").font(.subheadline.weight(.semibold))
                            Text("Move the queen and the house bees out now. Fewer go than would leave in a swarm, and the foragers stay with the nest because they know where it is.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.bordered)
                    .tint(Theme.honey)
                } else if let days = snapshot.daysUntilSplitPossible {
                    // Said rather than shown as a dead button. A colony is
                    // divided onto a queen cell, and one that has only just
                    // started cups has nothing to leave behind.
                    Label(
                        days == 1
                            ? "You could divide them yourself tomorrow, once a queen cell is far enough along to leave behind."
                            : "You could divide them yourself in \(days) days, once a queen cell is far enough along to leave behind.",
                        systemImage: "clock"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }

                Button {
                    store.discourageSwarm()
                    answers += 1
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Make Room").font(.subheadline.weight(.semibold))
                        Text(HivePosture.makeRoom.detail).font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered)
                .tint(Theme.honey)

                if canMoveToLarger {
                    Button(action: onRelocate) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Move to a Larger Cavity").font(.subheadline.weight(.semibold))
                            Text("Abscond to somewhere roomier. The bees go; the comb, stores and brood do not.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.bordered)
                    .tint(Theme.honey)
                }

                Text("Or let them go, which is what happens if you do nothing.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .card()
        .sensoryFeedback(.success, trigger: answers)
    }

}

// MARK: - A swarm has left

struct DepartedSwarmCard: View {

    let swarm: DepartedSwarmSummary
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var isChoosingSite = false
    @State private var isGifting = false
    @State private var answers = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "bird.fill")
                    .foregroundStyle(Theme.queen)
                    .accessibilityHidden(true)
                Text("A swarm has left")
                    .font(.headline)
            }

            Text("\(swarm.queenTitle) has gone with \(swarm.beeCount.scaled("bees")) and \(swarm.honeyCarried.asWeight) of honey in their crops. The colony that stays rests on a virgin queen. You can stay with it, or go with the swarm to a cavity on the map. The garden stays where it is planted, and whichever you leave carries on without you.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let debate = swarm.debate {
                SwarmDebateLine(debate: debate, rounds: swarm.debateRounds)
            }

            Button {
                isChoosingSite = true
            } label: {
                Label("Follow the Swarm", systemImage: "arrow.right.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.honey)
            .foregroundStyle(Theme.onHoney)

            ButtonRow {
                Button("Stay With the Colony") {
                    store.letSwarmGo()
                    answers += 1
                }
                .buttonStyle(.bordered)
                Button("Give the Swarm Away") { isGifting = true }
                    .buttonStyle(.bordered)
            }
            .tint(Theme.honey)
        }
        .card()
        .sensoryFeedback(.success, trigger: answers)
        .sheet(isPresented: $isChoosingSite) {
            let options = store.siteOptions()
            Group {
                if options.isEmpty {
                    // A colony with no map round it has nowhere in particular
                    // to go, so the swarm is asked what kind of hole instead.
                    NewColonyView(reason: .firstColony) { site in
                        store.followSwarm(to: HiveLocation(type: site))
                        answers += 1
                        isChoosingSite = false
                        dismiss()
                    }
                } else {
                    SiteChooserView(
                        reason: .followingSwarm, options: options,
                        debate: swarm.debate, debateRounds: swarm.debateRounds
                    ) { site in
                        store.followSwarm(toSiteAt: site.chunk)
                        answers += 1
                        isChoosingSite = false
                        // Going with a swarm changes everything on the
                        // screen behind. Leaving this sheet up to say "That
                        // has been answered" stood between the player and
                        // the colony they had just moved into.
                        dismiss()
                    }
                }
            }
            .childSheet()
        }
        .sheet(isPresented: $isGifting) {
            ShareSwarmView()
                .childSheet()
        }
    }
}

// MARK: - A swarm from a colony on the map

/// A colony the player is not living in has thrown a swarm.
///
/// The way back to a colony they left: not into it, but with what comes out
/// of it. The colony they have now stays on the map in its turn.
struct WildSwarmCard: View {

    let swarm: MapSwarm
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private var lingerLine: String {
        swarm.daysLeft <= 0
            ? "They will not hang there another day."
            : "They will hang there for \(swarm.daysLeft.counted("day")) more, and then find a cavity of their own."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "bird")
                    .foregroundStyle(Theme.queen)
                    .accessibilityHidden(true)
                Text("A swarm you could go with")
                    .font(.headline)
            }

            Text("\(swarm.source), \(MapDistance.text(metres: swarm.distanceMetres, direction: swarm.direction)): about \(swarm.workers.counted("bee")) and a laying queen, hanging near the nest they left. \(lingerLine)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("Go with them and the colony you have now carries on without you, and stays on the map. The garden stays where it is planted.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            // As with a swarm of the player's own: once they have gone with
            // it the sheet this card is in has nothing left to say.
            WildSwarmActions { dismiss() }
        }
        .card()
    }
}

/// The two answers to a swarm from a colony on the map, and the chooser the
/// first one opens. Shared by the decision card and the colony's card on the
/// map, so the question is answered the same way from both.
struct WildSwarmActions: View {

    /// What to do once the player has gone with the swarm. The decision
    /// card closes its sheet; the map's card has no sheet to close.
    var onFollowed: () -> Void = {}

    @Environment(GameStore.self) private var store
    @State private var isChoosingSite = false
    @State private var answers = 0

    var body: some View {
        // Asked for when drawn rather than published, like every other list
        // of sites: it is a dozen parishes of arithmetic.
        let options = store.wildSwarmSiteOptions()

        VStack(alignment: .leading, spacing: 12) {
            if options.isEmpty {
                Label(
                    "There is no free cavity in reach of that colony for a swarm to take.",
                    systemImage: "exclamationmark.triangle"
                )
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                isChoosingSite = true
            } label: {
                Label("Go With the Swarm", systemImage: "arrow.right.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.honey)
            .foregroundStyle(Theme.onHoney)
            .disabled(options.isEmpty)

            Button {
                store.letWildSwarmGo()
                answers += 1
            } label: {
                Text("Stay Here")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(Theme.honey)
        }
        .sensoryFeedback(.success, trigger: answers)
        .sheet(isPresented: $isChoosingSite) {
            SiteChooserView(reason: .followingWildSwarm, options: options) { site in
                store.followWildSwarm(toSiteAt: site.chunk)
                answers += 1
                isChoosingSite = false
                onFollowed()
            }
            .childSheet()
        }
    }
}

// MARK: - The autumn entrance

struct EntranceDecisionCard: View {

    let snapshot: ColonySnapshot
    @Environment(GameStore.self) private var store
    @State private var answers = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "door.left.hand.closed")
                    .foregroundStyle(Theme.propolis)
                    .accessibilityHidden(true)
                Text("Autumn: the entrance")
                    .font(.headline)
            }

            Text("The bees will narrow the entrance with propolis before winter unless you say otherwise. Sealed, it keeps mice out and warmth in, and the damp with it. Open, the cluster breathes and anything small can walk in.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            ButtonRow {
                Button("Seal It") {
                    store.decideEntrance(sealed: true)
                    answers += 1
                }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(Theme.onHoney)
                Button("Keep It Open") {
                    store.decideEntrance(sealed: false)
                    answers += 1
                }
                .buttonStyle(.bordered)
            }
            .tint(Theme.honey)
        }
        .card()
        .sensoryFeedback(.success, trigger: answers)
    }
}

// MARK: - Honey

struct HoneyDecisionCard: View {

    let snapshot: ColonySnapshot
    @Environment(GameStore.self) private var store
    @State private var amount: Double = 0
    @State private var harvests = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "drop.fill")
                    .foregroundStyle(Theme.honey)
                    .accessibilityHidden(true)
                Text("The colony's surplus").font(.headline)
                Spacer()
                Text("\(snapshot.honeyTaken.rounded().asWeight) taken so far")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .minimumScaleFactor(0.7)
            }
            .accessibilityElement(children: .combine)

            Text("What the bees have put away beyond what they need for winter. Every jar taken is a jar they do not have if the spring is late — the cap is what they can spare, and it moves with the season.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if snapshot.harvestableHoney < 1 {
                Text("Nothing to spare right now.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            } else {
                Slider(value: $amount, in: 0...snapshot.harvestableHoney, step: 1)
                    .tint(Theme.honey)
                    .accessibilityLabel("Honey to take")
                    // The slider still moves in the engine's units, a unit a
                    // step; what is said is the weight (`ColonyScale`).
                    .accessibilityValue("\(amount.asWeight) of \(snapshot.harvestableHoney.rounded(.down).asWeight)")
                HStack {
                    Text("\(amount.asWeight) of \(snapshot.harvestableHoney.rounded(.down).asWeight)")
                        .font(.caption.monospacedDigit())
                        .minimumScaleFactor(0.7)
                    Spacer()
                    Button("Take") {
                        store.takeHoney(amount)
                        amount = 0
                        harvests += 1
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.honey)
                    .foregroundStyle(Theme.onHoney(enabled: amount >= 1))
                    .disabled(amount < 1)
                }
            }
        }
        .card()
        .sensoryFeedback(.success, trigger: harvests)
        // The cap moves with the season, and a slider left past it read
        // "1.2 kg of 480 g".
        .onChange(of: snapshot.harvestableHoney) { _, cap in
            amount = min(amount, cap.rounded(.down))
        }
    }
}

// MARK: - Giving it back

/// The harvest run backwards, and the only decision in the game that spends
/// the score.
///
/// Everything shown here is the engine's arithmetic, not this view's: how
/// short they are, how much of the bank would actually fit in the comb, and
/// whether the question is open at all. A card that works out its own numbers
/// is a card that is quietly wrong in November.
struct FeedDecisionCard: View {

    let snapshot: ColonySnapshot
    @Environment(GameStore.self) private var store
    @State private var amount: Double = 0
    @State private var feeds = 0
    @State private var hasOpened = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "takeoutbag.and.cup.and.straw.fill")
                    .foregroundStyle(Theme.honey)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("They are short for winter").font(.headline)
                    // Up, so a colony a fraction short is not "0 kg short".
                    Text("\(snapshot.storesShortfall.rounded(.up).asWeight) short")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .minimumScaleFactor(0.7)
                }
                Spacer()
                Text("\(snapshot.honeyTaken.rounded().asWeight) banked")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .minimumScaleFactor(0.7)
            }
            .accessibilityElement(children: .combine)

            Text("Honey you took is still yours to give back, and a colony that goes into winter short of what it needs does not come out of it. What goes in is honey like any other: they will eat it, and burn it keeping warm.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if snapshot.feedOnOffer < 1 {
                Text(snapshot.honeyTaken < 1
                     ? "There is next to none of it left to give."
                     : "There is no room in the comb for any of it.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            } else {
                Slider(value: $amount, in: 0...snapshot.feedOnOffer, step: 1)
                    .tint(Theme.honey)
                    .accessibilityLabel("Honey to give back")
                    .accessibilityValue("\(amount.asWeight) of \(snapshot.feedOnOffer.rounded(.down).asWeight)")
                HStack {
                    Text("\(amount.asWeight) of \(snapshot.feedOnOffer.rounded(.down).asWeight)")
                        .font(.caption.monospacedDigit())
                        .minimumScaleFactor(0.7)
                    Spacer()
                    Button(DecisionAction.feed.title) {
                        if store.feed(amount) > 0 { feeds += 1 }
                        amount = 0
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.honey)
                    .foregroundStyle(Theme.onHoney(enabled: amount >= 1))
                    .disabled(amount < 1)
                }
                Text("Or leave them to it, which is what happens if you do nothing.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .card()
        .sensoryFeedback(.success, trigger: feeds)
        .onAppear {
            // Opens at what they are actually short of — the amount the
            // notification's one button would give — so the common case is a
            // single tap and the slider is for disagreeing with it. Rounded
            // down, because the cap is shown whole and up read "13 of 12", and
            // once, so coming back from another tab keeps what was set.
            guard !hasOpened else { return }
            hasOpened = true
            amount = min(snapshot.storesShortfall.rounded(.up), snapshot.feedOnOffer.rounded(.down))
        }
        .onChange(of: snapshot.feedOnOffer) { _, cap in
            amount = min(amount, cap.rounded(.down))
        }
    }
}

// MARK: - Scouts

/// The one decision the world adds: a tenth of the foragers, for three days,
/// to see the ground the dancers keep pointing at.
///
/// In the shape of the feed card because it is the same kind of question — a
/// cost stated plainly, one button, and instinct is to do nothing. It is the
/// only decision here that arrives while things are going *well*: the engine
/// opens it during a flow, which is the only time a colony can spare anybody,
/// and the card does not second-guess that.
struct ScoutDecisionCard: View {

    let snapshot: ColonySnapshot
    let terrain: TerrainSummary

    @Environment(GameStore.self) private var store
    @State private var sendings = 0

    /// Word for word the sentence the watch uses. Two screens describing the
    /// same decision differently is two decisions as far as the player is
    /// concerned.
    private var detail: String {
        let rumoured = terrain.rumoured.count
        return "The dancers are pointing at \(rumoured) "
            + (rumoured == 1 ? "stretch" : "stretches")
            + " of country nobody has been to. A tenth of the foragers "
            + "for 3 days would bring back all of it, "
            + "and that is honey they do not gather."
    }

    private var awayLine: String {
        guard let days = terrain.scoutsDaysRemaining, days > 0 else {
            return "The scouts are out. They are back today."
        }
        return "The scouts are out. They are back in \(days.counted("day"))."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "map.fill")
                    .foregroundStyle(Theme.wildInk)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ground they have not seen").font(.headline)
                    Text("\(terrain.discovered.count.counted("stretch", plural: "stretches")) known")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .minimumScaleFactor(0.7)
                }
                Spacer()
            }
            .accessibilityElement(children: .combine)

            if terrain.scoutsOut {
                // Nothing to answer while they are away. The card stays so
                // that the place the question was asked is the place the
                // answer to it is reported.
                Text(awayLine)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack {
                    Spacer()
                    Button(DecisionAction.scout.title) {
                        if store.sendScouts() { sendings += 1 }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.honey)
                    .foregroundStyle(Theme.onHoney)
                }

                Text("Or let the foragers find it in their own time, which is what happens if you do nothing.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card()
        .sensoryFeedback(.success, trigger: sendings)
    }
}
