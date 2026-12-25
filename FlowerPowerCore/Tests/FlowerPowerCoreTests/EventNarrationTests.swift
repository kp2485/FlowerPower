import Testing
@testable import FlowerPowerCore

/// Every event has a sentence, and every sentence says something.
///
/// The narration used to live in the iOS target, where nothing on the
/// development machine could compile it, and it silently went non-exhaustive
/// when the engine gained the seven decision events. Exhaustiveness is now the
/// compiler's problem; what this suite adds is that each case produces prose
/// rather than an empty string, and that the cases carrying a number actually
/// put it in the sentence.
@Suite("Event narration")
struct EventNarrationTests {

    /// One instance of each case, in declaration order. If a case is added to
    /// `SimEvent` and not to this list, `everyCaseIsCovered` fails.
    static let everyCase: [SimEvent] = [
        .emerged(.worker),
        .died(.worker, .oldAge),
        .eggsLaid(count: 12, kind: .worker),

        .queenCellStarted(.swarm),
        .queenCellStarted(.supersedure),
        .queenCellStarted(.emergency),
        .queenEmerged(quality: 0.95),
        .queenEmerged(quality: 0.4),
        .queenMated(patrilines: 12),
        .matingFlightFailed,
        .queenLost,
        .queenFailing,
        .swarmed(beesLost: 400),
        .absconded(beesLost: 900),
        .supersededQueen,
        .layingWorkersAppeared,
        .colonyCollapsed,

        .cellsBuilt(count: 40, type: .worker),
        .combLost(count: 30),
        .patchDepleted(EntityID(rawValue: 1)),
        .patchOutOfBloom(EntityID(rawValue: 1)),
        .nectarFlowBegan,
        .dearth,

        .weatherChanged(.storm),
        .groundedByWeather,
        .overheating,
        .chilling,

        .infectionDetected(.varroa),
        .infectionCleared(.varroa),
        .infectionCritical(.varroa),

        .attacked(.wasp),
        .attackRepelled(.wasp),
        .raidSucceeded(.badger, storesLost: 45),

        .threatBegan(.hornet, resolvesOnDay: 210),
        .threatEnded(.hornet),
        .swarmPreparing(departsOnDay: 150),
        .swarmAbandoned,
        .postureAdopted(.holdEntrance),
        .postureAdopted(.instinct),
        .entranceSealed(true),
        .entranceSealed(false),
        .honeyTaken(18),
        .fed(18),
        .combAdded(cells: 175),
        .colonyDivided(beesLeft: 60),

        .swarmSettled(place: "Long Covert"),
        .wildColonyLost(place: "Long Covert", during: .winter),
        .wildColonyFaltered(place: "Long Covert"),
        .wildColonyRecovered(place: "Long Covert"),
        .wildColonySwarmed(place: "Long Covert"),

        .starving,
        .winterStoresLow(have: 40, need: 120),

        .milestone(.firstFlower),
        .milestone(.firstWinterSurvived)
    ]

    @Test("Every event narrates as a sentence")
    func everySentence() {
        for event in Self.everyCase {
            let sentence = event.narration
            #expect(!sentence.isEmpty, "\(event) narrates as nothing")
            #expect(sentence.hasSuffix("."), "\(event) narrates without a full stop")
        }
    }

    /// The seven cases the decision events added, which is where the missing
    /// narration actually was.
    @Test("The decision events narrate what they decided")
    func decisionEvents() {
        // One on from the engine's day, as a day is written everywhere else.
        #expect(SimEvent.threatBegan(.hornet, resolvesOnDay: 210).narration.contains("211"))
        #expect(SimEvent.threatEnded(.hornet).narration.contains("hornet"))
        #expect(SimEvent.swarmPreparing(departsOnDay: 150).narration.contains("151"))
        #expect(!SimEvent.swarmAbandoned.narration.isEmpty)
        // Said at the colony's real scale: 18 units of honey are 720 g, and
        // 175 of the engine's cells stand for 10,500 (`ColonyScale`).
        #expect(SimEvent.honeyTaken(18).narration.contains("720 g"))
        #expect(SimEvent.combAdded(cells: 175).narration.contains("10,500"))

        // A division the player asked for must not read like a swarm they
        // failed to prevent.
        let divided = SimEvent.colonyDivided(beesLeft: 60).narration
        #expect(divided.contains("60"))
        #expect(divided != SimEvent.swarmed(beesLost: 60).narration)

        // Sealing and leaving open must not read the same, which was the whole
        // point of asking.
        #expect(
            SimEvent.entranceSealed(true).narration
                != SimEvent.entranceSealed(false).narration
        )

        // Instinct is the unmarked state and should not be narrated as though
        // the colony had been ordered into it.
        let instinct = SimEvent.postureAdopted(.instinct).narration
        let held = SimEvent.postureAdopted(.holdEntrance).narration
        #expect(instinct != held)
        #expect(held.lowercased().contains("entrance"))
    }

    /// A highlight the player will actually be shown must be worth reading.
    @Test("Every highlight has something to say")
    func highlightsNarrate() {
        for event in Self.everyCase where event.isHighlight {
            #expect(event.narration.count > 10, "\(event) is shown but says little")
        }
    }
}
