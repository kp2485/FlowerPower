//
//  ColonySnapshot.swift
//  FlowerPowerCore
//
//  A read-only, self-describing view of the colony for the interface to render.
//
//  The UI never reaches into `Hive` or `World`. It asks for a snapshot and
//  displays what it finds. That keeps SwiftUI out of the simulation's business,
//  lets the watch and the phone share one vocabulary, and means the engine can
//  be restructured without touching a single view.
//

import Foundation

// MARK: - Status

public enum ColonyStatus: Int, Codable, Comparable, Sendable, CaseIterable {
    /// The colony is dead. Not dying — dead, with nothing left that can rear a
    /// queen or hold a cluster.
    ///
    /// This is deliberately distinct from `critical`. A critical colony is one
    /// the player might still save, and every interface affordance should push
    /// them to try. A collapsed one cannot be saved, and showing it as
    /// "Critical" for ever was the game's worst dead end: the numbers simply
    /// stopped moving and nothing said why or what to do.
    ///
    /// Raw value -1 rather than renumbering the others, so saves written before
    /// this case existed still decode.
    case collapsed = -1
    case critical = 0
    case struggling
    case steady
    case thriving

    public static func < (lhs: ColonyStatus, rhs: ColonyStatus) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var displayName: String {
        switch self {
        case .collapsed: return "Collapsed"
        case .critical: return "Critical"
        case .struggling: return "Struggling"
        case .steady: return "Steady"
        case .thriving: return "Thriving"
        }
    }

    /// Whether there is still a colony to play. Everything the player can do
    /// is gated on this.
    public var isAlive: Bool { self != .collapsed }

    /// SF Symbol name, so both apps show the same icon for the same state.
    public var symbolName: String {
        switch self {
        case .collapsed: return "xmark.circle.fill"
        case .critical: return "exclamationmark.triangle.fill"
        case .struggling: return "exclamationmark.circle"
        case .steady: return "equal.circle"
        case .thriving: return "arrow.up.circle.fill"
        }
    }
}

extension ColonyStatus {

    /// The judgement, as a function of the finished state.
    ///
    /// It was a private method on the snapshot until the day-by-day record
    /// needed the same verdict: `HistorySystem` sees only the world and the
    /// tick, and a second copy of these thresholds written into a system would
    /// have drifted from this one within a release. The snapshot now asks the
    /// same question the record does.
    public static func evaluate(
        hive: Hive,
        season: Season,
        config: SimulationConfig
    ) -> ColonyStatus {
        if hive.isCollapsed { return .collapsed }

        if hive.hasLayingWorkers { return .critical }
        if !hive.isQueenright && !hive.canStillRearAQueen && !hive.comb.hasQueenCells {
            return .critical
        }
        if hive.adultWorkerCount < config.minimumViablePopulation { return .critical }
        if hive.resources.edibleEnergy < config.layingEnergyThreshold { return .critical }

        if !hive.isQueenright { return .struggling }
        if hive.pathogens.totalPressure > 0.5 { return .struggling }
        if hive.averageVitality < 0.6 { return .struggling }
        if season == .autumn && !hive.isWinterReady { return .struggling }
        if season == .winter && hive.isShortForWinter { return .struggling }

        if hive.broodCount > 0, hive.isWinterReady || season != .autumn,
           hive.averageVitality > 0.85 {
            return .thriving
        }

        return .steady
    }
}

// MARK: - Alerts

public struct ColonyAlert: Identifiable, Codable, Equatable, Sendable {

    public enum Kind: String, Codable, Sendable {
        case queenless
        case queenFailing
        case layingWorkers
        case starving
        case winterStoresLow
        case disease
        case underAttack
        case tooCold
        case tooHot
        case noForage
        case crowded
        case swarmPreparing
        case foragersIdle
    }

    public var id: String { kind.rawValue }

    public let kind: Kind
    public let severity: SimEvent.Severity
    public let title: String
    public let detail: String
    /// What the player can actually do about it, if anything.
    public let suggestion: String?

    public init(
        kind: Kind,
        severity: SimEvent.Severity,
        title: String,
        detail: String,
        suggestion: String? = nil
    ) {
        self.kind = kind
        self.severity = severity
        self.title = title
        self.detail = detail
        self.suggestion = suggestion
    }
}

// MARK: - Sections

public struct PopulationSummary: Codable, Equatable, Sendable {
    public let total: Int
    public let adults: Int
    public let brood: Int
    public let workers: Int
    public let drones: Int
    public let eggs: Int
    public let larvae: Int
    public let pupae: Int
    public let winterBees: Int
    /// Effective workforce per job, so the interface can draw the job breakdown
    /// the design doc's HiveHealthView calls for.
    public let jobs: [WorkerJob: Int]
    public let averageVitality: Double
}

public struct StoresSummary: Codable, Equatable, Sendable {
    public let resources: [ResourceKind: Double]
    public let edibleEnergy: Double
    public let winterRequirement: Double
    /// 0...1, clamped. The single number that decides whether the colony sees
    /// spring, and the one the watch complication shows in autumn.
    public let winterReadiness: Double
    public let isWinterReady: Bool
}

/// One cell with something developing in it.
///
/// The engine keeps bees, not cells, but a brood bee *is* a cell: she is in
/// one, she cannot leave it, and she will be in it until she emerges. So this
/// is the one place the nest can be described cell by cell without inventing
/// anything — which is what the comb needed in order to be worth touching.
public struct BroodCell: Codable, Equatable, Sendable {

    public let kind: BeeKind
    public let stage: DevelopmentStage

    /// Days she has been at this stage.
    public let daysInStage: Int

    /// Days before she moves to the next one — hatching, being capped, or
    /// chewing her way out.
    public let daysRemainingInStage: Int

    /// Days until an adult walks out of the cell, at the colony's current
    /// brood-development upgrade. Resolved here rather than in the interface
    /// because the upgrade is engine state and `BeeDevelopment` is the only
    /// thing that should be doing this arithmetic.
    public let daysToEmergence: Int

    public init(
        kind: BeeKind,
        stage: DevelopmentStage,
        daysInStage: Int,
        daysRemainingInStage: Int,
        daysToEmergence: Int
    ) {
        self.kind = kind
        self.stage = stage
        self.daysInStage = daysInStage
        self.daysRemainingInStage = daysRemainingInStage
        self.daysToEmergence = daysToEmergence
    }
}

/// A queen cell and how far along it is.
///
/// `NestSummary.queenCells` carries only the purposes, which is all the
/// dashboard ever wanted. A cell the player can put a finger on wants the rest
/// of it: when she emerges is the whole difference between a warning and a
/// report.
public struct QueenCellProgress: Codable, Equatable, Sendable {

    public let purpose: QueenCell.Purpose
    public let daysDeveloped: Int
    public let daysToEmergence: Int

    public init(purpose: QueenCell.Purpose, daysDeveloped: Int, daysToEmergence: Int) {
        self.purpose = purpose
        self.daysDeveloped = daysDeveloped
        self.daysToEmergence = daysToEmergence
    }
}

public struct NestSummary: Codable, Equatable, Sendable {
    public let siteType: HiveLocationType
    public let builtCells: Int
    public let capacity: Int
    public let freeCells: Int
    public let combOccupancy: Double
    public let temperatureCelsius: Double
    public let humidity: Double
    public let propolisEnvelope: Double
    public let queenCells: [QueenCell.Purpose]

    /// Cells of room the *site* could still be given. Zero where it has none
    /// to give — a colony in a cliff face has nowhere to go.
    public let combExtensionRemaining: Int

    /// Every cell of brood, in the order the hive holds its bees.
    ///
    /// Deliberately an array rather than the counts `PopulationSummary`
    /// already carries: `CombLayout` draws one hexagon per entry, and a player
    /// holding a finger on one of them is owed the age of the larva actually
    /// in it rather than the average of all of them.
    public let brood: [BroodCell]

    /// The queen cells, with their ages. Parallel to `queenCells`, which keeps
    /// the shorter shape the other screens read.
    public let queenCellProgress: [QueenCellProgress]

    /// Written out rather than left to the memberwise initialiser so that the
    /// two arrays above could be added without touching any existing caller.
    public init(
        siteType: HiveLocationType,
        builtCells: Int,
        capacity: Int,
        freeCells: Int,
        combOccupancy: Double,
        temperatureCelsius: Double,
        humidity: Double,
        propolisEnvelope: Double,
        queenCells: [QueenCell.Purpose],
        combExtensionRemaining: Int,
        brood: [BroodCell] = [],
        queenCellProgress: [QueenCellProgress] = []
    ) {
        self.siteType = siteType
        self.builtCells = builtCells
        self.capacity = capacity
        self.freeCells = freeCells
        self.combOccupancy = combOccupancy
        self.temperatureCelsius = temperatureCelsius
        self.humidity = humidity
        self.propolisEnvelope = propolisEnvelope
        self.queenCells = queenCells
        self.combExtensionRemaining = combExtensionRemaining
        self.brood = brood
        self.queenCellProgress = queenCellProgress
    }

    /// Whether the site itself can be opened up any further.
    ///
    /// Deliberately not called `canAddComb`: `Simulation.canAddComb` is a
    /// different and broader question — whether comb can be added *at all*,
    /// which is also true of a colony that simply has cavity it has not drawn
    /// out yet. Two different meanings under one name is how an interface ends
    /// up quietly right in one place and quietly wrong in another.
    public var siteCanBeExtended: Bool { combExtensionRemaining > 0 }
}

public struct HealthSummary: Codable, Equatable, Sendable {
    public let infections: [Pathogen: Double]
    public let dominantInfection: Pathogen?
    public let totalPressure: Double
    public let recentAttacks: [Predator]
}

public struct QueenSummary: Codable, Equatable, Sendable {

    public enum State: String, Codable, Sendable {
        case laying
        case virgin
        case droneLayer
        case absent
        case layingWorkers

        public var displayName: String {
            switch self {
            case .laying: return "Laying"
            case .virgin: return "Virgin"
            case .droneLayer: return "Drone Layer"
            case .absent: return "No Queen"
            case .layingWorkers: return "Laying Workers"
            }
        }
    }

    public let state: State
    public let ageDays: Int
    public let vitality: Double
    public let patrilines: Int
    public let geneticDiversity: Double
    public let hygienicBehaviour: Double
    public let daysQueenless: Int
    public let queenPheromone: Double
}

public struct PatchSummary: Identifiable, Codable, Equatable, Sendable {
    public let id: EntityID
    public let photoLocalIdentifier: String
    public let speciesName: String
    public let isIdentified: Bool
    public let rarity: FlowerRarity
    public let distanceMetres: Double
    /// Whether the bees can work it *right now*: in season, still there, and
    /// not stripped. This is the flag the garden colours by.
    public let isInBloom: Bool
    public let isWithinRange: Bool
    /// 0...1 of its standing capacity.
    public let remainingFraction: Double
    public let foragersWorkingIt: Int
    public let discoveredAt: Date

    /// How much of the stand is left, from 1 down to 0, as the photograph ages
    /// out. Shown so the player can see a patch going before it is gone, and
    /// knows to photograph a replacement.
    public let vigour: Double

    /// Where the plant sits botanically, to whatever rank was reached.
    public let taxon: Taxon?
    public var family: BotanicalFamily? { taxon?.family }
    public var rank: TaxonomicRank? { taxon?.rank }
    public var scientificName: String? { taxon?.scientificName }

    /// Whether a honey bee can reach this flower's nectar at all.
    public let nectarIsOutOfReach: Bool

    /// Where it came from, and who sent it.
    public let origin: PatchOrigin
    public let sharedBy: String?

    /// Which cell of the garden it stands in, when it stands anywhere.
    ///
    /// Nil for a patch registered before the world existed, or one a caller
    /// placed by distance alone. The map draws from this; the garden list does
    /// not need it.
    public let cell: HexCoordinate?

    /// When the stand stops being at its best, on the player's own clock.
    ///
    /// A real instant and not a count of hive days, because the player does
    /// not live in hive days: sixty of them is five of theirs, and fewer if
    /// some are winter's. Nil once it has started to fade, and for a patch
    /// saved before fading existed, which never does.
    public let bestUntil: Date?

    /// When there will be nothing left of it. Nil once it has gone, and for
    /// a patch that never fades.
    public let goneBy: Date?

    /// How much of its whole life is left, from 1 on the day it was
    /// photographed to 0 on the day it goes. Nil for a patch that never fades.
    public let lifeLeft: Double?

    public init(
        id: EntityID, photoLocalIdentifier: String, speciesName: String,
        isIdentified: Bool, rarity: FlowerRarity,
        distanceMetres: Double, isInBloom: Bool, isWithinRange: Bool,
        remainingFraction: Double, foragersWorkingIt: Int, discoveredAt: Date,
        vigour: Double, origin: PatchOrigin, sharedBy: String?,
        taxon: Taxon?, nectarIsOutOfReach: Bool,
        cell: HexCoordinate? = nil,
        bestUntil: Date? = nil, goneBy: Date? = nil, lifeLeft: Double? = nil
    ) {
        self.id = id
        self.photoLocalIdentifier = photoLocalIdentifier
        self.speciesName = speciesName
        self.isIdentified = isIdentified
        self.rarity = rarity
        self.distanceMetres = distanceMetres
        self.isInBloom = isInBloom
        self.isWithinRange = isWithinRange
        self.remainingFraction = remainingFraction
        self.foragersWorkingIt = foragersWorkingIt
        self.discoveredAt = discoveredAt
        self.vigour = vigour
        self.origin = origin
        self.sharedBy = sharedBy
        self.taxon = taxon
        self.nectarIsOutOfReach = nectarIsOutOfReach
        self.cell = cell
        self.bestUntil = bestUntil
        self.goneBy = goneBy
        self.lifeLeft = lifeLeft
    }

    public var isShared: Bool { origin == .shared }

    /// Past its best but not yet gone. The cue to go out again.
    public var isFading: Bool { vigour < 0.999 && vigour > 0 }

    /// The stand is no longer there.
    public var hasFaded: Bool { vigour <= 0 }
}

/// One cell of the garden, and whatever is planted in it.
///
/// The interface draws the garden straight off a list of these: the cells come
/// in ring order, so a `Canvas` can walk them without knowing what a hex is,
/// and the empty ones are in the list as well as the full ones because an
/// empty cell is a place to plant rather than an absence.
public struct GardenCell: Codable, Equatable, Sendable, Identifiable {
    public let cell: HexCoordinate
    /// The patch standing here, or nil for bare ground.
    public let patchID: EntityID?
    /// Which ring of the garden it is in: 1 at 200 m, 2 at 400, and so on.
    public let ring: Int
    /// How far the bees fly to it.
    public let distanceMetres: Double

    public init(cell: HexCoordinate, patchID: EntityID?) {
        self.cell = cell
        self.patchID = patchID
        self.ring = HexCoordinate.origin.distance(to: cell)
        self.distanceMetres = cell.metresFromOrigin
    }

    public var id: HexCoordinate { cell }
    public var isEmpty: Bool { patchID == nil }
}

/// How far away a place on the map is, in words.
///
/// In the package so the site chooser, the map card and VoiceOver all say the
/// same thing. Kilometres to one place past a kilometre, because every site
/// is a multiple of a parish away and "1.4 km" is the number a player will
/// learn to read; metres below that.
public enum MapDistance {

    public static func text(metres: Double) -> String {
        guard metres >= 1_000 else { return "\(Int(metres.rounded())) m" }
        let tenths = (metres / 100).rounded() / 10
        return tenths == tenths.rounded()
            ? "\(Int(tenths)) km"
            : "\(tenths) km"
    }

    /// "1.4 km to the north-east", or just the distance when there is no
    /// direction to give.
    public static func text(metres: Double, direction: String?) -> String {
        guard let direction else { return text(metres: metres) }
        return "\(text(metres: metres)) to the \(direction)"
    }
}

/// A cavity on ground the colony knows, and whatever the map records there.
///
/// One list of these draws every nest mark on the map: an empty cavity, a
/// colony the player left, a swarm that settled, the comb of one that died.
public struct MapSite: Codable, Equatable, Sendable, Identifiable {

    public let chunk: ChunkCoordinate
    /// Where to draw it. Every cavity is at the centre of its parish.
    public let cell: HexCoordinate
    public let siteType: HiveLocationType
    public let feature: SiteFeature?
    public let placeName: String
    public let biome: Biome
    public let distanceMetres: Double
    public let direction: String?

    /// A colony living there, or nil for an empty cavity.
    public let colony: MapColony?
    /// Drawn comb left in an empty one.
    public let combLeft: Int
    /// Why it is empty, when a colony the map recorded used to be there.
    public let past: WildColony.Origin?

    public var id: ChunkCoordinate { chunk }
    public var title: String { feature?.title ?? siteType.displayName }
    public var isFree: Bool { colony == nil }

    public init(
        chunk: ChunkCoordinate,
        siteType: HiveLocationType,
        feature: SiteFeature?,
        placeName: String,
        biome: Biome,
        colony: MapColony?,
        combLeft: Int,
        past: WildColony.Origin?
    ) {
        self.chunk = chunk
        self.cell = chunk.centre
        self.siteType = siteType
        self.feature = feature
        self.placeName = placeName
        self.biome = biome
        self.distanceMetres = chunk.centre.metresFromOrigin
        self.direction = HexCoordinate.origin.direction(to: chunk.centre)
        self.colony = colony
        self.combLeft = combLeft
        self.past = past
    }
}

/// A colony the player is not living in, as the map shows it.
public struct MapColony: Codable, Equatable, Sendable, Identifiable {

    public let id: Int
    public let state: WildColonyState
    public let origin: WildColony.Origin
    /// The last queen the player knew there.
    public let queenTitle: String?
    public let generation: Int
    /// Seasons it has lived through since it went on the map.
    public let seasons: Int

    public init(_ colony: WildColony) {
        self.id = colony.id
        self.state = colony.state
        self.origin = colony.origin
        self.queenTitle = colony.queenTitle
        self.generation = colony.generation
        self.seasons = colony.seasons
    }

    /// One line for a list or a callout.
    public var summary: String {
        let who: String
        switch origin {
        case .stayedBehind: who = "The colony you left"
        case .swarm: who = "A swarm you let go"
        case .wildSwarm: who = "A swarm from a colony of yours"
        case .died, .abandoned: who = "A colony"
        }
        let age = seasons == 0
            ? "this season"
            : seasons == 1 ? "a season ago" : "\(seasons) seasons ago"
        switch state {
        case .thriving: return "\(who), \(age). Flying hard."
        case .quiet: return "\(who), \(age). Alive, and quiet."
        case .gone: return "\(who). Gone."
        }
    }
}

/// A swarm a colony on the map has thrown, as the interface shows it.
public struct MapSwarm: Codable, Equatable, Sendable {

    /// The parish it is hanging in, which is the one it left.
    public let chunk: ChunkCoordinate
    public let placeName: String
    public let distanceMetres: Double
    public let direction: String?
    /// The day it left, by the colony's clock. What tells one swarm from
    /// the next.
    public let day: Int
    /// How long before it goes to find a cavity of its own.
    public let daysLeft: Int
    public let workers: Int
    /// The queen the player last knew in the colony it came from.
    public let queenTitle: String?
    /// How the colony it left came to be on the map.
    public let parent: WildColony.Origin?

    public init(
        chunk: ChunkCoordinate,
        placeName: String,
        day: Int,
        daysLeft: Int,
        workers: Int,
        queenTitle: String?,
        parent: WildColony.Origin?
    ) {
        self.chunk = chunk
        self.placeName = placeName
        self.distanceMetres = chunk.centre.metresFromOrigin
        self.direction = HexCoordinate.origin.direction(to: chunk.centre)
        self.day = day
        self.daysLeft = max(0, daysLeft)
        self.workers = workers
        self.queenTitle = queenTitle
        self.parent = parent
    }

    /// Whose swarm it is, for a heading's second line.
    public var source: String {
        switch parent {
        case .stayedBehind: return "From the colony you left at \(placeName)"
        case .swarm: return "From the swarm you let go, at \(placeName)"
        case .wildSwarm, .died, .abandoned, nil: return "From the colony at \(placeName)"
        }
    }
}

/// The world around the nest, as much of it as Phase 1 draws.
///
/// The home chunk and the six around it, and the garden. Everything here is
/// either read off `Terrain` or regenerated from its seed, so the snapshot
/// carries no state of its own — and the interface does no hex arithmetic,
/// which is the point: one implementation of the geometry, in the package,
/// where it can be tested without a Mac.
public struct TerrainSummary: Codable, Equatable, Sendable {

    /// Where the colony lives.
    public let home: Chunk

    /// The six around it, in the fixed clockwise order — east first.
    ///
    /// Kept beside `discovered` rather than folded into it because the six are
    /// what a colony always has and the map's first draw depends on them being
    /// there. They are the first seven entries of `discovered` as well.
    public let neighbours: [Chunk]

    /// Everything the colony knows, in the order it came to know it: the home
    /// chunk, its six, and whatever the foragers and the scouts have added
    /// since. The map can show more than seven now.
    public let discovered: [Chunk]

    /// Ground the dancers have pointed at and nobody has been to — an
    /// undiscovered chunk touching a discovered one, within flying range.
    ///
    /// Coordinates rather than `Chunk`s, and that is the point: a rumour is
    /// not a drawn parish. The interface knows where it is and nothing else
    /// about it, which is what "rumoured" means.
    public let rumoured: [ChunkCoordinate]

    /// Whether a scouting party is in the field, and how long until it is
    /// back.
    public let scoutsOut: Bool
    public let scoutsDaysRemaining: Int?

    /// How many rings of the garden are open.
    public let gardenRings: Int

    /// Every open cell, innermost ring first and clockwise within each ring.
    public let garden: [GardenCell]

    /// What the nest is in, when the ground decided it.
    public let nestFeature: SiteFeature?

    /// How far the nest has moved from where this map began, in parishes.
    /// Every coordinate here is measured from the nest, so this is what
    /// turns one into a name for a place that survives a move.
    public let origin: ChunkCoordinate

    /// Every cavity on known ground other than the nest's own, in the order
    /// the ground came to be known.
    public let sites: [MapSite]

    /// The colonies among them, for anything that only wants those.
    public var colonies: [MapSite] { sites.filter { $0.colony != nil } }

    /// A swarm one of them has thrown, while it is still hanging. Optional,
    /// so a summary written before there were such swarms still reads.
    public let wildSwarm: MapSwarm?

    /// Ground a photograph brought, on the map the colony knows.
    public let finds: [MapFind]

    /// The animals this ground is known for that are about today, the
    /// likeliest first. Not everything that could turn up: the ones the
    /// ground makes more likely than they would be anywhere.
    public let roamers: [Roamer]

    public init(
        home: Chunk,
        neighbours: [Chunk],
        gardenRings: Int,
        garden: [GardenCell],
        discovered: [Chunk] = [],
        rumoured: [ChunkCoordinate] = [],
        scoutsOut: Bool = false,
        scoutsDaysRemaining: Int? = nil,
        nestFeature: SiteFeature? = nil,
        sites: [MapSite] = [],
        origin: ChunkCoordinate = .origin,
        wildSwarm: MapSwarm? = nil,
        finds: [MapFind] = [],
        roamers: [Roamer] = []
    ) {
        self.finds = finds
        self.roamers = roamers
        self.wildSwarm = wildSwarm
        self.nestFeature = nestFeature
        self.sites = sites
        self.origin = origin
        self.home = home
        self.neighbours = neighbours
        self.gardenRings = gardenRings
        self.garden = garden
        self.discovered = discovered.isEmpty ? [home] + neighbours : discovered
        self.rumoured = rumoured
        self.scoutsOut = scoutsOut
        self.scoutsDaysRemaining = scoutsDaysRemaining
    }

    /// The drawn chunk a cell falls in, when the colony has been there.
    ///
    /// Searched over `discovered` rather than generated, so a cell in ground
    /// nobody has reached comes back nil instead of quietly revealing a parish
    /// the bees have never seen.
    /// The find that put a parish on the map, if a photograph did.
    public func find(at chunk: ChunkCoordinate) -> MapFind? {
        finds.first { $0.chunk == chunk }
    }

    public func chunk(containing cell: HexCoordinate) -> Chunk? {
        let coordinate = ChunkCoordinate.containing(cell)
        return discovered.first { $0.coordinate == coordinate }
    }

    /// Cells with nothing in them, for a prompt that wants to say there is
    /// room.
    public var emptyCells: [GardenCell] { garden.filter(\.isEmpty) }

    /// The name the player sees for the ground the nest is on.
    public var homeName: String { home.name }
    public var homeBiome: Biome { home.biome }
}

// MARK: - Snapshot

public struct ColonySnapshot: Codable, Equatable, Sendable {

    public let day: Int
    /// The day as it is written for a person. `day` counts from zero, and some
    /// screens added one while others did not, so the same morning could be
    /// day 586 on the dashboard and day 587 in History.
    public var displayDay: Int { day + 1 }
    public let season: Season
    public let hourOfDay: Int
    public let weather: Weather

    public let status: ColonyStatus
    public let headline: String

    public let population: PopulationSummary
    public let stores: StoresSummary
    public let nest: NestSummary
    public let health: HealthSummary
    public let queen: QueenSummary
    /// The player's flowers: the garden, and what people have sent them.
    ///
    /// Not the country. `wildPatches` is that, and the two are kept apart
    /// because almost everything that asks for "the patches" means the
    /// player's — the garden grid, the collection, the field guide, the
    /// archive. See `Simulation.patches`.
    public let patches: [PatchSummary]

    /// What grows wild on ground the colony has found, for the map to draw and
    /// for the bloom prompt to point at.
    public let wildPatches: [PatchSummary]

    public let alerts: [ColonyAlert]

    /// The country around the nest, or nil for a colony that has none — a save
    /// not yet migrated, or a simulation built without one.
    public let terrain: TerrainSummary?

    /// Whether the bees are out working right now — the thing a player glancing
    /// at the app most wants to know.
    public let isForaging: Bool
    public let dailyNectarIntake: Double

    /// What ended the colony, in a sentence, or `nil` while it is alive.
    ///
    /// A player who comes back to a dead colony is owed an explanation. The
    /// simulation always knows which of a handful of things happened, and
    /// "Critical, 0 bees" is not an answer to the only question they have.
    public let epitaph: String?

    // MARK: Decisions in front of the player

    public let posture: HivePosture
    public let postureDaysRemaining: Int?

    /// How roused the colony is, 0...1.
    ///
    /// Alarm pheromone, which now drives defence, foraging and how many
    /// defenders die stinging. Exposed because it is also the most legible
    /// thing the colony does that a player cannot otherwise see: it spikes
    /// when something comes to the entrance and is gone within the day.
    public let alarm: Double
    public let activeThreat: ActiveThreat?
    public let pendingSwarm: PendingSwarm?
    /// A swarm has left and the player has not yet chosen whether to follow.
    public let departedSwarm: DepartedSwarmSummary?
    public let entranceSealed: Bool
    /// Whether the autumn entrance decision is open right now.
    public let entranceDecisionOpen: Bool

    /// Days until the next spring begins.
    ///
    /// The horizon the colony is provisioning against, and in winter the only
    /// number that is really moving. Winter runs at double speed, so this is
    /// also the number that tells a player how long the quiet part lasts.
    public let daysUntilSpring: Int

    /// Whether the colony has anywhere at all to put more comb — undrawn
    /// cavity, or room the site can still be given.
    public let canAddComb: Bool

    /// Whether it could pay for it. Wax is made from honey at seven to one, so
    /// a colony in a dearth cannot be given comb however much room there is.
    public let canAffordComb: Bool

    /// How many cells the next "open the nest up" would actually draw, so the
    /// interface can say what it is offering instead of estimating.
    public let combOnOffer: Int

    /// Whether this is the moment "open the nest up" is for: the comb fills
    /// the cavity *and* the cells in it are occupied. Either alone is
    /// ordinary — a colony always has more cavity than comb early on, and
    /// always fills the comb it has during a flow.
    ///
    /// Measured over 200 colonies, adding comb on this cue is worth two
    /// points of two-year survival, and adding it whenever the colony looks
    /// crowded costs four. So the swarm card, the notifications and the watch
    /// ask this rather than offering it for the whole swarm window, and the
    /// news and the spoken status say "the nest is full" on it; it is written
    /// once here because it used to be written out in three places.
    ///
    /// The cue, not the means: whether the site has room and the colony the
    /// honey are `canAddComb` and `canAffordComb`, and an offer needs all
    /// three. Computed rather than stored, so a snapshot encoded before it
    /// existed decodes without it.
    public var addCombIsOnCue: Bool {
        nest.combOccupancy >= 0.9 && nest.builtCells >= nest.capacity
    }

    /// Whether the colony could be divided on purpose: a laying queen to send,
    /// enough bees that both halves are still colonies afterwards, and a queen
    /// cell far enough along to leave behind.
    public let canSplit: Bool

    /// How many days until a division becomes possible, when it is only the
    /// queen cells that are not ready yet.
    ///
    /// So the interface can say "in two days" rather than showing nothing and
    /// leaving the player to work out why the option comes and goes.
    public let daysUntilSplitPossible: Int?

    // MARK: Record

    public let lineage: Lineage
    public let almanac: Almanac
    public let honeyTaken: Double
    public let harvestableHoney: Double

    /// How much of the banked honey would actually go back in if the colony
    /// were fed now: what the player has taken, capped by the comb there is
    /// to store it in.
    public let feedOnOffer: Double

    /// How far below the winter requirement the stores are, zero when they are
    /// not. The same number the `winterStoresLow` alert is written from, so a
    /// card can say it without redoing the arithmetic.
    public let storesShortfall: Double

    /// Whether the feeding decision is open: the colony is short of what it
    /// needs to overwinter, and there is honey banked to give it.
    public let feedDecisionOpen: Bool

    /// Whether "send scouts" is in front of the player: a flow is on, there is
    /// rumoured ground, and nobody is already out.
    public let scoutDecisionOpen: Bool

    /// Whether a scouting party is in the field, and how long until it is
    /// back. Repeated from `terrain` so a card that has only the snapshot does
    /// not have to reach through an optional for it, the same way
    /// `feedOnOffer` sits beside `stores`.
    public let scoutsOut: Bool
    public let scoutsDaysRemaining: Int?
}

/// What left, without the bees themselves.
public struct DepartedSwarmSummary: Codable, Equatable, Sendable {
    public let day: Int
    public let beeCount: Int
    public let honeyCarried: Double
    public let queenTitle: String

    /// How its scouts are choosing a home, and how far they have got. Nil
    /// for a swarm whose debate was never held. See `SwarmDebate`.
    public let debate: SwarmDebate?
    /// Rounds danced so far: `SwarmDebate.rounds(since:day:hour:)` at the
    /// moment the snapshot was taken.
    public let debateRounds: Int

    public init(
        day: Int, beeCount: Int, honeyCarried: Double, queenTitle: String,
        debate: SwarmDebate? = nil, debateRounds: Int = 0
    ) {
        self.day = day
        self.beeCount = beeCount
        self.honeyCarried = honeyCarried
        self.queenTitle = queenTitle
        self.debate = debate
        self.debateRounds = debateRounds
    }
}

/// Ground a photograph put on the map, as the map shows it.
public struct MapFind: Codable, Equatable, Sendable, Identifiable {
    /// Measured from the nest, like everything else the map draws.
    public let chunk: ChunkCoordinate
    public let biome: Biome
    public let placeName: String
    /// What was photographed.
    public let flower: String
    public let day: Int

    public var id: ChunkCoordinate { chunk }

    public init(chunk: ChunkCoordinate, biome: Biome, placeName: String, flower: String, day: Int) {
        self.chunk = chunk
        self.biome = biome
        self.placeName = placeName
        self.flower = flower
        self.day = day
    }
}

/// An animal that is about today, and where it comes from.
public struct Roamer: Codable, Equatable, Sendable, Identifiable {

    public enum Reason: String, Codable, Sendable {
        /// It lives on the ground the nest is on.
        case home
        /// It comes to the nest from ground within its range.
        case ranging
        /// It hunts where the foragers are working.
        case foraging
    }

    public let predator: Predator
    public let reason: Reason
    /// The ground it is from.
    public let biome: Biome
    /// The parish, when it is not the nest's own.
    public let placeName: String?
    /// What its daily chance is multiplied by.
    public let multiplier: Double

    public var id: Predator { predator }

    public init(
        predator: Predator, reason: Reason, biome: Biome, placeName: String?, multiplier: Double
    ) {
        self.predator = predator
        self.reason = reason
        self.biome = biome
        self.placeName = placeName
        self.multiplier = multiplier
    }

    /// "Skunk, from Long Prairie".
    public var line: String {
        switch reason {
        // The animal in lower case: this is read in the middle of a
        // sentence, after "About today:". The place keeps its capitals.
        case .home: return predator.nameInASentence
        case .ranging: return "\(predator.nameInASentence) from \(placeName ?? "the " + biome.displayName.lowercased())"
        case .foraging: return "\(predator.nameInASentence) on the \(biome.displayName.lowercased())"
        }
    }
}

// MARK: - Building

extension Simulation {

    /// Renders the current state for display.
    public func snapshot() -> ColonySnapshot {
        let hive = world.hive
        let season = self.season

        return ColonySnapshot(
            day: clock.day,
            season: season,
            hourOfDay: clock.hourOfDay,
            weather: world.weather,
            status: colonyStatus(),
            headline: headline(),
            population: populationSummary(),
            stores: storesSummary(),
            nest: nestSummary(),
            health: healthSummary(),
            queen: queenSummary(),
            patches: patchSummaries(patches),
            wildPatches: patchSummaries(wildPatches),
            alerts: alerts(),
            terrain: terrainSummary(),
            isForaging: clock.isDaylight
                && world.weather.isFlyingWeather
                && hive.count(performing: .foragingBee) > 0,
            dailyNectarIntake: world.recentNectarIntake.last ?? world.todayNectarIntake,
            epitaph: epitaph(),
            posture: world.posture,
            postureDaysRemaining: world.postureUntilDay.map { max(0, $0 - clock.day) },
            alarm: hive.pheromones.alarm,
            activeThreat: world.activeThreat,
            pendingSwarm: world.pendingSwarm,
            departedSwarm: world.lastSwarm.map { swarm in
                DepartedSwarmSummary(
                    day: swarm.day,
                    beeCount: swarm.beeCount,
                    honeyCarried: swarm.honeyCarried,
                    queenTitle: swarm.queenNumber
                        .flatMap { number in world.lineage.queens.first { $0.number == number }?.title }
                        ?? "the old queen",
                    debate: swarm.debate,
                    debateRounds: swarmDebateRounds
                )
            },
            entranceSealed: world.entranceSealed,
            entranceDecisionOpen: season == .autumn && world.entranceDecision == nil && !world.entranceSealed,
            daysUntilSpring: Season.daysUntilSpring(from: clock.day),
            canAddComb: canAddComb,
            canAffordComb: canAffordComb,
            combOnOffer: combOnOffer,
            canSplit: canSplit,
            daysUntilSplitPossible: daysUntilSplitPossible,
            lineage: world.lineage,
            almanac: world.almanac,
            honeyTaken: world.honeyTaken,
            harvestableHoney: harvestableHoney,
            feedOnOffer: feedOnOffer,
            storesShortfall: storesShortfall,
            feedDecisionOpen: feedDecisionOpen,
            scoutDecisionOpen: scoutDecisionOpen,
            scoutsOut: scoutsOut,
            scoutsDaysRemaining: scoutsDaysRemaining
        )
    }

    // MARK: Sections

    private func populationSummary() -> PopulationSummary {
        let hive = world.hive

        var jobs: [WorkerJob: Int] = [:]
        for job in WorkerJob.allCases {
            let count = hive.count(performing: job)
            if count > 0 { jobs[job] = count }
        }

        return PopulationSummary(
            total: hive.population,
            adults: hive.adultCount,
            brood: hive.broodCount,
            workers: hive.count(kind: .worker),
            drones: hive.count(kind: .drone),
            eggs: hive.bees.filter { $0.stage == .egg }.count,
            larvae: hive.bees.filter { $0.stage == .larva }.count,
            pupae: hive.bees.filter { $0.stage == .pupa }.count,
            winterBees: hive.bees.filter { $0.isAdult && $0.physiology == .winter }.count,
            jobs: jobs,
            averageVitality: hive.averageVitality
        )
    }

    private func storesSummary() -> StoresSummary {
        let hive = world.hive
        let requirement = hive.winterStoresRequired

        return StoresSummary(
            resources: hive.resources.stored,
            edibleEnergy: hive.resources.edibleEnergy,
            winterRequirement: requirement,
            winterReadiness: requirement > 0
                ? min(1, hive.resources.edibleEnergy / requirement)
                : 1,
            isWinterReady: hive.isWinterReady
        )
    }

    private func nestSummary() -> NestSummary {
        let hive = world.hive
        return NestSummary(
            siteType: hive.location.type,
            builtCells: hive.comb.builtCells,
            capacity: hive.comb.capacity,
            freeCells: hive.freeCells,
            combOccupancy: hive.combOccupancy,
            temperatureCelsius: hive.temperatureCelsius,
            humidity: hive.humidity,
            propolisEnvelope: hive.propolisEnvelope,
            queenCells: hive.comb.queenCells.map(\.purpose),
            combExtensionRemaining: combExtensionRemaining,
            brood: broodCells(),
            queenCellProgress: hive.comb.queenCells.map { cell in
                QueenCellProgress(
                    purpose: cell.purpose,
                    daysDeveloped: cell.daysDeveloped,
                    daysToEmergence: max(0, QueenCell.daysToEmergence - cell.daysDeveloped)
                )
            }
        )
    }

    /// The brood, cell by cell, in the hive's own order.
    ///
    /// The order is `hive.bees` and nothing else — no sort. `Array.sorted` is
    /// not a stable sort, so sorting brood by age would have shuffled equal
    /// ages differently between two runs of the same seed, and the comb would
    /// have rearranged itself under the player's finger for no reason.
    private func broodCells() -> [BroodCell] {
        let hive = world.hive
        let upgrade = hive.broodUpgrade

        return hive.bees.compactMap { bee in
            guard bee.isBrood else { return nil }

            let required = BeeDevelopment.days(
                for: bee.kind, stage: bee.stage, upgrade: upgrade
            )
            let remainingHere = max(0, required - bee.daysInStage)

            // Everything still ahead of her, stage by stage. `.adult` is not a
            // stage with a duration — `BeeDevelopment.days` returns `Int.max`
            // for it — so the walk stops at its door.
            var toEmergence = remainingHere
            var ahead = bee.stage.next
            while let stage = ahead, stage != .adult {
                toEmergence += BeeDevelopment.days(
                    for: bee.kind, stage: stage, upgrade: upgrade
                )
                ahead = stage.next
            }

            return BroodCell(
                kind: bee.kind,
                stage: bee.stage,
                daysInStage: bee.daysInStage,
                daysRemainingInStage: remainingHere,
                daysToEmergence: toEmergence
            )
        }
    }

    private func healthSummary() -> HealthSummary {
        let hive = world.hive
        return HealthSummary(
            infections: hive.pathogens.active,
            dominantInfection: hive.pathogens.dominant?.pathogen,
            totalPressure: hive.pathogens.totalPressure,
            recentAttacks: world.attackHistory
                .filter { clock.day - $0.day <= 14 }
                .map(\.predator)
        )
    }

    private func queenSummary() -> QueenSummary {
        let hive = world.hive

        let state: QueenSummary.State
        if hive.hasLayingWorkers {
            state = .layingWorkers
        } else if !hive.isQueenright {
            state = .absent
        } else if !hive.queenIsMated {
            state = .virgin
        } else if !hive.genetics.isProperlyMated {
            state = .droneLayer
        } else {
            state = .laying
        }

        return QueenSummary(
            state: state,
            ageDays: hive.queen?.daysInStage ?? 0,
            vitality: hive.queen?.vitality ?? 0,
            patrilines: hive.genetics.patrilines,
            geneticDiversity: hive.genetics.geneticDiversity,
            hygienicBehaviour: hive.genetics.hygienicBehaviour,
            daysQueenless: hive.daysQueenless,
            queenPheromone: hive.pheromones.queenMandibular
        )
    }

    private func patchSummaries(_ patches: [FlowerPatch]) -> [PatchSummary] {
        let season = self.season
        let day = clock.day
        let config = self.config

        // When each of the coming days begins, in the player's time. Walked
        // once for all of them, since winter's days are shorter than the
        // rest and the clock is the only thing that knows by how much.
        let life = max(1, config.patchFreshDays + config.patchFadeDays)
        let fades = patches.contains { $0.registeredOnDay != nil }
        var dayBegins: [Date] = []
        if fades {
            dayBegins.reserveCapacity(life + 2)
            var tick = (day + 1) * SimClock.ticksPerDay
            var instant = clock.date(atTick: tick)
            for _ in 0...(life + 1) {
                dayBegins.append(instant)
                for index in tick..<(tick + SimClock.ticksPerDay) {
                    instant = instant.addingTimeInterval(clock.seconds(forTick: index))
                }
                tick += SimClock.ticksPerDay
            }
        }
        /// The start of a day some days from now; nil if it is not ahead.
        func begins(dayAfter days: Int) -> Date? {
            guard days >= 1, days - 1 < dayBegins.count else { return nil }
            return dayBegins[days - 1]
        }

        return patches.map { patch in
            let capacity = patch.nectarCapacity + patch.pollenCapacity
            let remaining = patch.remainingNectar + patch.remainingPollen
            let vigour = patch.vigour(onDay: day, config: config)
            // It is at its best through the last fresh day, and gone on the
            // first day its vigour is nothing.
            let age = patch.registeredOnDay.map { day - $0 }
            let bestUntil = age.flatMap { begins(dayAfter: config.patchFreshDays + 1 - $0) }
            let goneBy = age.flatMap { begins(dayAfter: life - $0) }
            let lifeLeft = age.map { min(1, max(0, Double(life - $0) / Double(life))) }

            return PatchSummary(
                id: patch.id,
                photoLocalIdentifier: patch.photoLocalIdentifier,
                speciesName: patch.resolvedSpecies.commonName,
                isIdentified: patch.isIdentified,
                rarity: patch.resolvedSpecies.rarity,
                distanceMetres: patch.distanceMetres,
                isInBloom: patch.isInBloom(during: season) && vigour > 0,
                isWithinRange: patch.isWithinRange,
                remainingFraction: capacity > 0 ? remaining / capacity : 0,
                foragersWorkingIt: patch.recruitedForagers,
                discoveredAt: patch.discoveredAt,
                vigour: vigour,
                origin: patch.origin,
                sharedBy: patch.sharedBy,
                taxon: patch.species?.taxon,
                nectarIsOutOfReach: patch.resolvedSpecies.nectarIsOutOfReach,
                cell: patch.cell,
                bestUntil: bestUntil,
                goneBy: vigour > 0 ? goneBy : nil,
                lifeLeft: lifeLeft
            )
        }
        // Best forage first: that is the order a player wants to scan.
        .sorted { lhs, rhs in
            if lhs.isInBloom != rhs.isInBloom { return lhs.isInBloom }
            return lhs.remainingFraction > rhs.remainingFraction
        }
    }

    /// The world around the nest, drawn.
    ///
    /// Regenerated on every snapshot rather than cached, which is affordable:
    /// seven chunks is seven hashes apiece and the snapshot is rebuilt twenty
    /// times a minute at worst. Caching it would mean deciding when it went
    /// stale, and a map that is one ring behind the garden is worse than a
    /// little arithmetic.
    private func terrainSummary() -> TerrainSummary? {
        guard let terrain = world.terrain else { return nil }

        // Which patch is standing where. Built as a dictionary for the lookup
        // and never iterated — the order comes from the ring walk below, so
        // hash order cannot reach the output.
        let day = clock.day
        let config = self.config
        var occupants: [HexCoordinate: EntityID] = [:]
        // The player's flowers only: a wild stand is not planted in the
        // garden, and drawing one there made a cell look taken.
        for patch in world.patches where !patch.isWild {
            guard let cell = patch.cell,
                  !patch.hasFaded(onDay: day, config: config)
            else { continue }
            occupants[cell] = patch.id
        }

        return TerrainSummary(
            home: terrain.homeChunk,
            neighbours: terrain.neighbouringChunks,
            gardenRings: terrain.gardenRings,
            garden: terrain.gardenCells.map { GardenCell(cell: $0, patchID: occupants[$0]) },
            discovered: terrain.discoveredChunks,
            rumoured: terrain.rumoured,
            scoutsOut: scoutsOut,
            scoutsDaysRemaining: scoutsDaysRemaining,
            nestFeature: terrain.nestFeature,
            sites: mapSites(terrain),
            origin: terrain.origin,
            wildSwarm: terrain.swarmOnOffer.map { swarm in
                MapSwarm(
                    chunk: swarm.chunk,
                    placeName: terrain.generator.chunk(at: swarm.chunk).name,
                    day: swarm.day,
                    daysLeft: config.swarmLingerDays - (day - swarm.day),
                    workers: swarm.workers,
                    queenTitle: swarm.queenTitle,
                    parent: terrain.wildColonies.first { $0.id == swarm.colonyID }?.origin
                )
            },
            finds: mapFinds(terrain),
            roamers: roamers(terrain)
        )
    }

    /// Photographed ground the colony still knows, oldest first.
    private func mapFinds(_ terrain: Terrain) -> [MapFind] {
        guard !terrain.finds.isEmpty else { return [] }
        let generator = terrain.generator
        return terrain.finds.compactMap { find in
            // Kept in the country's coordinates; drawn in the nest's.
            let chunk = ChunkCoordinate(
                q: find.place.q - terrain.origin.q, r: find.place.r - terrain.origin.r
            )
            guard terrain.hasDiscovered(chunk), !find.flower.isEmpty else { return nil }
            return MapFind(
                chunk: chunk, biome: find.biome,
                placeName: generator.chunk(at: chunk).name,
                flower: find.flower, day: find.day
            )
        }
    }

    /// The animals the ground makes likelier than they would be anywhere,
    /// in season, the likeliest first and the roster's own order after that.
    private func roamers(_ terrain: Terrain) -> [Roamer] {
        guard let wildlife = Wildlife(world) else { return [] }
        let generator = terrain.generator
        let season = self.season

        var found: [(offset: Int, roamer: Roamer)] = []
        for (offset, predator) in Predator.allCases.enumerated() {
            guard predator.activeSeasons.contains(season) else { continue }
            let multiplier = wildlife.multiplier(for: predator)
            // An animal that is merely everywhere is not news about the
            // ground. One the ground is known for is.
            guard multiplier >= 0.9, let biome = wildlife.source(of: predator) else { continue }

            let reason: Roamer.Reason
            var place: String?
            if predator.attackStyle == .field, !wildlife.foraging.isEmpty {
                reason = biome == wildlife.home ? .home : .foraging
            } else if biome == wildlife.home {
                reason = .home
            } else {
                reason = .ranging
                place = wildlife.ranging(predator).map { generator.chunk(at: $0.from.chunk).name }
            }
            found.append((offset, Roamer(
                predator: predator, reason: reason, biome: biome,
                placeName: place, multiplier: multiplier
            )))
        }
        return found
            .sorted {
                $0.roamer.multiplier != $1.roamer.multiplier
                    ? $0.roamer.multiplier > $1.roamer.multiplier : $0.offset < $1.offset
            }
            .map(\.roamer)
    }

    /// Every cavity on known ground but the nest's own.
    ///
    /// A site is a hash and a biome lookup, and the map is at most a hundred
    /// and thirty parishes after years of scouting, so this is regenerated
    /// with the rest of the summary rather than cached.
    private func mapSites(_ terrain: Terrain) -> [MapSite] {
        let generator = terrain.generator
        return terrain.discovered.compactMap { coordinate in
            guard coordinate != .origin, let cavity = terrain.cavity(at: coordinate) else {
                return nil
            }
            let chunk = generator.chunk(at: coordinate)
            return MapSite(
                chunk: coordinate,
                siteType: cavity.type,
                feature: cavity.feature,
                placeName: chunk.name,
                biome: chunk.biome,
                colony: cavity.occupant.map(MapColony.init),
                combLeft: cavity.combLeft,
                past: terrain.colony(at: coordinate)?.origin
            )
        }
    }

    // MARK: Judgement

    private func colonyStatus() -> ColonyStatus {
        ColonyStatus.evaluate(hive: world.hive, season: season, config: config)
    }

    /// One sentence describing what the colony is doing. Written for a glance,
    /// which on the watch may be all the player ever reads.
    private func headline() -> String {
        let hive = world.hive

        if hive.isCollapsed { return "The colony is gone." }
        if hive.hasLayingWorkers { return "Laying workers — the colony is failing." }
        if !hive.isQueenright {
            return hive.comb.hasQueenCells
                ? "Queenless, raising a new queen."
                : "Queenless, with no replacement under way."
        }
        if !hive.queenIsMated { return "A virgin queen is waiting to fly." }
        if !hive.genetics.isProperlyMated { return "The queen is laying only drones." }

        if season == .winter { return winterHeadline() }
        if !world.weather.isFlyingWeather {
            return "Grounded by the weather — no foraging today."
        }
        if world.patches.isEmpty { return ColonySnapshot.ForageHeadline.noneFound }

        let bloomingPatches = world.patches.filter {
            $0.isInBloom(during: season)
                && !$0.isDepleted
                && !$0.hasFaded(onDay: clock.day, config: config)
        }
        if bloomingPatches.isEmpty {
            // Distinguish "wrong time of year" from "your flowers are gone",
            // because only one of them is something the player can fix today.
            let anyStanding = world.patches.contains {
                !$0.hasFaded(onDay: clock.day, config: config)
            }
            return anyStanding
                ? ColonySnapshot.ForageHeadline.nothingInBloom
                : ColonySnapshot.ForageHeadline.goneOver
        }

        if world.isInFlow(config) { return "The nectar is flowing." }
        if world.isInDearth(config) { return "A dearth — little is coming in." }
        if hive.comb.queenCells.contains(where: { $0.purpose == .swarm }) {
            return "Preparing to swarm."
        }

        // Not "steadily" under a Struggling badge. The alerts say why.
        switch colonyStatus() {
        case .struggling, .critical: return "Foraging, but not keeping up."
        default: return "Foraging steadily."
        }
    }

    /// What the cluster is doing, which changes four times over the winter.
    ///
    /// This was the single sentence "Clustered for winter." for ninety
    /// simulated days — a quarter of the year, and at double speed still the
    /// best part of a real week, during which the one line the game offers a
    /// player who opens it never changed. Winter is not a pause in a colony's
    /// life; it is the part of it that everything else was for, and there are
    /// four quite different things going on in it.
    private func winterHeadline() -> String {
        let hive = world.hive
        let progress = Season.progress(clock.day)
        let untilSpring = Season.daysUntilSpring(from: clock.day)

        // Being short is the only thing worth saying, if it is true.
        if hive.isShortForWinter {
            return "Clustered, and short of stores with \(untilSpring.counted("day")) to spring."
        }

        if progress < 0.25 {
            return "Clustered against the cold. The cluster shivers to keep "
                + "its centre at thirty-five degrees."
        }
        if progress < Season.winterDormancyEnds {
            return "The deep of it. \(untilSpring.counted("day")) to spring, and every "
                + "one of them paid for out of the larder."
        }
        if hive.broodCount == 0 {
            return "The turn of the year. The queen will begin laying again "
                + "before there is anything to forage."
        }
        return "Brood again, weeks before the first flower. These are the "
            + "bees that will meet the spring."
    }

    /// Why the colony ended.
    ///
    /// Ordered most specific first, because several of these are true at once
    /// by the time a colony is finished — a starved colony ends up queenless
    /// too — and the player wants the thing that actually did it rather than
    /// the last domino.
    private func epitaph() -> String? {
        let hive = world.hive
        guard hive.isCollapsed else { return nil }

        if hive.hasLayingWorkers {
            return "Left queenless too long, the workers began laying. Only "
                + "drones can come from an unfertilised egg, so there was no "
                + "way back."
        }
        if hive.isQueenright, hive.queenIsMated, !hive.genetics.isProperlyMated {
            return "The queen ran out of sperm and could lay only drones. "
                + "Without worker eggs the colony could not raise a "
                + "replacement."
        }
        if !hive.isQueenright {
            return "The colony lost its queen with no eggs young enough to "
                + "raise another."
        }
        if hive.resources.edibleEnergy <= 0.01 {
            return season == .winter
                ? "The stores ran out before spring and the cluster starved."
                : "The colony starved: nothing was coming in and the stores "
                    + "were gone."
        }
        if hive.pathogens.totalPressure > 0.5 {
            return "Disease took the colony faster than it could rear "
                + "replacements."
        }
        return "The colony dwindled away."
    }

    private func alerts() -> [ColonyAlert] {
        let hive = world.hive
        var alerts: [ColonyAlert] = []

        if hive.hasLayingWorkers {
            alerts.append(ColonyAlert(
                kind: .layingWorkers,
                severity: .critical,
                title: "Laying Workers",
                detail: "Workers have begun laying unfertilised eggs. The colony can only produce drones now.",
                suggestion: "This colony cannot recover on its own."
            ))
        } else if !hive.isQueenright {
            alerts.append(ColonyAlert(
                kind: .queenless,
                severity: .critical,
                title: "No Queen",
                detail: hive.comb.hasQueenCells
                    ? "Queenless for \(hive.daysQueenless.counted("day")), with \(hive.comb.queenCells.count) queen cells under way."
                    : "Queenless for \(hive.daysQueenless.counted("day")), with no replacement being raised.",
                suggestion: hive.canStillRearAQueen
                    ? "There is still young brood to raise a queen from."
                    : "There is no young brood left to raise a queen from."
            ))
        } else if !hive.genetics.isProperlyMated {
            alerts.append(ColonyAlert(
                kind: .queenFailing,
                severity: .critical,
                title: "Drone-Laying Queen",
                detail: "The queen never mated properly and lays only drones.",
                suggestion: "The colony will try to supersede her come spring."
            ))
        }

        if hive.resources.edibleEnergy < config.layingEnergyThreshold * 2 {
            alerts.append(ColonyAlert(
                kind: .starving,
                severity: .critical,
                title: "Starving",
                detail: "Stores are nearly gone.",
                suggestion: "Photograph flowers close to the hive."
            ))
        }

        if season == .autumn, !hive.isWinterReady {
            alerts.append(ColonyAlert(
                kind: .winterStoresLow,
                severity: .warning,
                title: "Winter Stores Short",
                // By weight, as stores are said everywhere (`ColonyScale`).
                detail: "\(storesShortfall.asWeight) short of the "
                    + "\(hive.winterStoresRequired.asWeight) needed to overwinter.",
                // Flowers first, because photographing them is the game. But a
                // player who took a crop has something better than a late
                // bloom, and the alert is the only place that says so.
                suggestion: canFeed
                    ? "You have \(world.honeyTaken.asWeight) put by. Giving some back is worth "
                        + "more than anything still in flower."
                    : "Late-blooming flowers are worth far more than their yield suggests."
            ))
        }

        if let (pathogen, level) = hive.pathogens.dominant, level > 0.25 {
            alerts.append(ColonyAlert(
                kind: .disease,
                severity: level > config.criticalInfectionLevel ? .critical : .warning,
                title: pathogen.displayName,
                detail: String(format: "Infection at %.0f%%.", level * 100),
                suggestion: pathogen.respondsToHygiene
                    ? "Hygienic bees will work at clearing it."
                    : nil
            ))
        }

        let recentAttacks = world.attackHistory.filter { clock.day - $0.day <= 7 }
        if recentAttacks.count >= 2 {
            alerts.append(ColonyAlert(
                kind: .underAttack,
                severity: .warning,
                title: "Under Attack",
                detail: "\(recentAttacks.count) raids in the past week.",
                suggestion: "A better-defended site would hold them off."
            ))
        }

        if hive.broodCount > 0 {
            let deviation = hive.temperatureCelsius - config.targetTemperature
            if deviation < -config.safeTemperatureBand {
                alerts.append(ColonyAlert(
                    kind: .tooCold,
                    severity: .warning,
                    title: "Brood Nest Too Cold",
                    detail: String(format: "%.1f°C, against a target of %.0f°C.",
                                   hive.temperatureCelsius, config.targetTemperature),
                    suggestion: "The colony burns honey to keep warm; it may be short of fuel."
                ))
            } else if deviation > config.safeTemperatureBand {
                alerts.append(ColonyAlert(
                    kind: .tooHot,
                    severity: .warning,
                    title: "Brood Nest Too Hot",
                    detail: String(format: "%.1f°C, against a target of %.0f°C.",
                                   hive.temperatureCelsius, config.targetTemperature),
                    suggestion: "Fanning bees need water to cool the nest."
                ))
            }
        }

        let bloomingPatches = world.patches.filter {
            $0.isInBloom(during: season)
                && !$0.isDepleted
                && $0.isWithinRange
                && !$0.hasFaded(onDay: clock.day, config: config)
        }
        if bloomingPatches.isEmpty, season != .winter, hive.count(performing: .foragingBee) > 0 {
            alerts.append(ColonyAlert(
                kind: .noForage,
                severity: .warning,
                title: "Nothing to Forage",
                detail: !world.patches.contains(where: { !$0.isWild })
                    ? "You have not photographed any flowers yet."
                    : "Nothing you have found is in bloom and in range right now.",
                suggestion: "Photograph flowers that bloom in \(season.displayName.lowercased())."
            ))
        }

        if hive.comb.queenCells.contains(where: { $0.purpose == .swarm }) {
            alerts.append(ColonyAlert(
                kind: .swarmPreparing,
                severity: .warning,
                title: "Preparing to Swarm",
                detail: "The nest is crowded and the colony is raising swarm cells.",
                suggestion: "Around half the workforce will leave with the old queen."
            ))
        } else if hive.combOccupancy > 0.9 {
            alerts.append(ColonyAlert(
                kind: .crowded,
                severity: .notable,
                title: "Nest Is Full",
                detail: "Almost every cell is occupied.",
                suggestion: suggestionForFullNest()
            ))
        }

        return alerts.sorted { $0.severity > $1.severity }
    }

    /// What to say to a player whose nest is full.
    ///
    /// Three different situations, and only one of them is a dead end. There
    /// is no point telling somebody a larger site would help when the site
    /// they have can simply be opened up.
    private func suggestionForFullNest() -> String {
        if world.hive.comb.canExpand {
            return "The colony will draw more comb during a flow."
        }
        if canAddComb {
            return "The comb has filled the cavity. Open the nest up and they "
                + "will draw more; leave it and they will divide instead."
        }
        return "The cavity is full and there is no more of it. A larger site "
            + "would let them grow, or divide the colony before it divides "
            + "itself."
    }
}


// MARK: - Reading the record

public extension ColonySnapshot {

    /// Which year of the colony's life this is, counting from one.
    var year: Int { day / Season.daysPerYear + 1 }

    /// The year's account, for the interface to render.
    ///
    /// A convenience over `almanac.review(year:lineage:)`, because both halves
    /// it needs are already on the snapshot and a view should not have to know
    /// that it takes two of them.
    func review(year: Int) -> YearInReview {
        almanac.review(year: year, lineage: lineage)
    }

    /// The year worth reading right now.
    ///
    /// Winter is the last season of a year, so in winter the year on the page
    /// is the one just lived — which is the point. The record is what winter
    /// is for.
    var yearWorthReading: Int { year }

    /// Whether there is enough in the record to be worth offering.
    var hasSomethingToRead: Bool { !review(year: year).isEmpty }
}

// MARK: - Headlines about forage

public extension ColonySnapshot {

    /// The sentences the headline falls back on when the only thing to say is
    /// that there is nothing to work.
    ///
    /// They are right for the dashboard, where the player is looking at the
    /// colony and the garden is one tab away. They are wrong for a
    /// notification: flowers go over every season, a rested garden is not an
    /// emergency, and a morning report that leads with it every morning is a
    /// morning report that gets switched off. Named here so the layer that
    /// writes notifications can tell which headline it has been handed
    /// without matching on prose somebody may reword.
    enum ForageHeadline {
        public static let noneFound = "No flowers found yet. Photograph some."
        public static let nothingInBloom = "Nothing in bloom nearby."
        public static let goneOver = "The flowers you found have gone over. Photograph more."

        static let all: Set<String> = [noneFound, nothingInBloom, goneOver]
    }

    /// Whether the headline is one of the forage sentences rather than
    /// something about the colony.
    var headlineIsAboutForage: Bool {
        ForageHeadline.all.contains(headline)
    }
}
