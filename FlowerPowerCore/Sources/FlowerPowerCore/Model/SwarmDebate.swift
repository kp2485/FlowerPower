//
//  SwarmDebate.swift
//  FlowerPowerCore
//
//  How a swarm chooses where to live.
//
//  A swarm does not have a leader and its queen has no say. It hangs in a
//  cluster a few metres from the nest it left while a few hundred of its
//  oldest bees — three to five in a hundred — go looking for a cavity. A
//  scout that finds one inspects it, comes back, and dances on the surface of
//  the cluster as a forager dances for flowers: the same waggle run, the same
//  angle to the sun and the same seconds for distance, but pointing at a
//  hole in a tree. How long she dances depends on how good she judged it. A
//  scout back from a first-rate cavity dances a hundred circuits and goes
//  back for more; one back from a poor one dances a dozen and stops.
//
//  Other scouts follow a dance, fly out, judge the place for themselves and
//  dance in turn. Every scout dances fewer circuits each time she returns and
//  then stops altogether, so support for a site fades unless new scouts keep
//  being won to it, and they are won fastest to the sites being danced for
//  hardest. Scouts for one site also butt the dancers for another and pipe at
//  them, which stops them sooner. Nobody compares two sites; hardly any scout
//  visits more than one. The comparison is done by the arithmetic.
//
//  It ends at the cavity, not on the swarm. When enough scouts are at one
//  site at the same moment — a quorum, a few dozen — they go back and start
//  piping, the cluster warms its flight muscles, and the whole swarm lifts
//  off and is steered there.
//
//  This is Lindauer (1955) and then Thomas Seeley and colleagues over thirty
//  years: Seeley & Morse (1978) for what scouts want in a cavity, Seeley &
//  Buhrman (1999, 2001) for the debate, Seeley & Visscher (2004) for the
//  quorum, Seeley et al. (2012) for the stop signal. *Honeybee Democracy*
//  (2010) is the whole of it in one book.
//
//  What is here is that process run forward once, deterministically, when the
//  swarm leaves, and kept, so the player can watch it happen over the
//  following days. Three things about it are the game's and not the bees':
//
//  **The clock.** A real debate takes from a few hours to three days, nearly
//  all of them in flying hours. Here a round is one hour of the hive's day
//  and there are ten to a day, so a debate takes about two hive days, which
//  is four hours of the player's.
//
//  **The numbers.** The rates below were set so that debates last that long
//  and the best cavity on offer wins about seven times in ten, with one
//  nearly as good winning most of the rest — which is how Seeley & Buhrman's
//  swarms did, four in five choosing the best of five boxes. They are not
//  measured rates.
//
//  **The cavities.** Scouts are known to want about forty litres, a small
//  entrance low in the cavity and facing south, several metres off the
//  ground, dry, and with old comb in it if there is any. The engine knows a
//  cavity's room, how easily it is held, how warm it is, how exposed it is to
//  what walks, and what comb was left; `quality` is those five.
//

import Foundation

public struct SwarmDebate: Codable, Equatable, Sendable {

    /// One cavity the scouts could have found.
    public struct Candidate: Codable, Equatable, Sendable, Identifiable {

        public let chunk: ChunkCoordinate
        public let siteType: HiveLocationType
        public let feature: SiteFeature?
        public let placeName: String
        public let distanceMetres: Double

        /// What a scout makes of it, nought to one.
        public let quality: Double

        /// The round the first scout came back from it, or nil if none did.
        public let foundInRound: Int?

        /// Scouts dancing for it at the end of each round, in real bees.
        public let dancers: [Int]

        public var id: ChunkCoordinate { chunk }
        public var title: String { feature?.title ?? siteType.displayName }

        /// How many were dancing for it after a number of rounds.
        public func dancers(after rounds: Int) -> Int {
            guard rounds > 0, !dancers.isEmpty else { return 0 }
            return dancers[min(rounds, dancers.count) - 1]
        }
    }

    /// The scouts, in real bees.
    public let scouts: Int

    /// How many at one cavity settles it, in real bees.
    public let quorum: Int

    /// Every cavity in reach, in the order they were given.
    public let candidates: [Candidate]

    /// The round the quorum was reached in, counted from one. Nil for a
    /// swarm that never agreed.
    public let decidedInRound: Int?

    /// Where they chose.
    public let chosen: ChunkCoordinate?

    // MARK: The clock

    /// Hours a day scouts fly.
    public static let roundsPerDay = 10

    /// The hour of the hive's day the first of them leaves.
    public static let firstHour = 8

    /// How long a swarm will go on trying. Past this it has failed to agree,
    /// which real swarms occasionally do: they hang where they are until
    /// their honey runs out, or build comb in the open.
    public static let mostRounds = 60

    /// How many rounds have been danced by a moment in the hive's time.
    ///
    /// - Parameters:
    ///   - leftOn: the day the swarm left.
    ///   - day: today.
    ///   - hour: the hour of today, nought to twenty-three.
    public static func rounds(since leftOn: Int, day: Int, hour: Int) -> Int {
        let days = max(0, day - leftOn)
        let today = min(max(hour - firstHour, 0), roundsPerDay)
        return days * roundsPerDay + today
    }

    // MARK: What scouts want

    /// A cavity as a scout judges it, nought to one.
    ///
    /// Room first, because too small a cavity is the one thing a scout will
    /// not forgive: a colony that cannot store a winter's honey is dead by
    /// spring. Then how small the entrance is, which is the engine's
    /// defensibility; then warmth and dryness; then height off the ground,
    /// which is how exposed it is to what walks; and old comb last, which is
    /// a head start worth weeks.
    public static func quality(of type: HiveLocationType, combLeft: Int) -> Double {
        let largest = Double(HiveLocationType.allCases.map(\.maximumCells).max() ?? 1)
        let room = Double(type.maximumCells) / largest
        let held = type.defensibility
        let warm = type.insulation
        let high = 1 - min(1, type.groundPredatorExposure)
        let comb = min(1, Double(combLeft) / 150)
        return 0.32 * room + 0.24 * held + 0.20 * warm + 0.14 * high + 0.10 * comb
    }

    // MARK: The debate

    /// What the debate is given about a cavity.
    public struct Site: Equatable, Sendable {
        public let chunk: ChunkCoordinate
        public let siteType: HiveLocationType
        public let feature: SiteFeature?
        public let placeName: String
        public let distanceMetres: Double
        public let combLeft: Int

        public init(
            chunk: ChunkCoordinate, siteType: HiveLocationType, feature: SiteFeature?,
            placeName: String, distanceMetres: Double, combLeft: Int
        ) {
            self.chunk = chunk
            self.siteType = siteType
            self.feature = feature
            self.placeName = placeName
            self.distanceMetres = distanceMetres
            self.combLeft = combLeft
        }
    }

    /// Runs a debate from beginning to end.
    ///
    /// Its own stream of draws, from the seed given and nothing else, so that
    /// holding a debate takes nothing from the colony's dice: a year with a
    /// swarm in it plays out exactly as it did before swarms argued.
    ///
    /// - Parameters:
    ///   - sites: every cavity in reach. The order is kept.
    ///   - swarmBees: how many left, in the engine's bees.
    ///   - seed: what makes this swarm's debate its own.
    public init(sites: [Site], swarmBees: Int, seed: UInt64) {
        // Four scouts in a hundred, and never so few that there is no debate.
        let scouts = max(60, Int((Double(swarmBees * ColonyScale.beesPerBee) * 0.04).rounded()))
        let quorum = max(15, Int((Double(scouts) * Self.quorumShare).rounded()))
        var draws = Draws(seed: seed)

        let qualities = sites.map { Self.quality(of: $0.siteType, combLeft: $0.combLeft) }
        var dancing = [Double](repeating: 0, count: sites.count)
        var found = [Int?](repeating: nil, count: sites.count)
        var history = [[Int]](repeating: [], count: sites.count)
        var decided: Int?
        var winner: Int?

        var round = 0
        while round < Self.mostRounds, decided == nil, !sites.isEmpty {
            round += 1
            let uncommitted = max(0, Double(scouts) - dancing.reduce(0, +))
            let total = dancing.reduce(0, +)

            // Somebody finds it. Nearer cavities sooner: a scout searches
            // outward from the cluster.
            for index in sites.indices where found[index] == nil {
                let chance = Self.findChance * exp(-sites[index].distanceMetres / Self.findReach)
                if draws.unit() < chance {
                    found[index] = round
                    dancing[index] += 1 + 2 * draws.unit()
                }
            }

            var next = dancing
            for index in sites.indices where dancing[index] > 0 {
                let quality = qualities[index]
                let noise = 0.8 + 0.4 * draws.unit()
                // Won to it: by how many are dancing, how hard — twice over,
                // since a better site is danced for longer and by scouts who
                // go back more often — and how many are left to be won.
                let won = Self.recruitment * dancing[index] * quality * quality
                    * (uncommitted / Double(scouts)) * noise
                // Dancing fewer circuits each trip and then none.
                let retired = dancing[index] * Self.retirement * (1 - quality)
                // Stopped by scouts from somewhere else.
                let stopped = Self.stopSignal * dancing[index]
                    * (total - dancing[index]) / Double(scouts)
                next[index] = max(0, dancing[index] + won - retired - stopped)
            }
            dancing = next

            for index in sites.indices {
                history[index].append(Int(dancing[index].rounded()))
            }

            // First past the quorum, and the first in the list if two are.
            var best: Int?
            for index in sites.indices where dancing[index] >= Double(quorum) {
                if best == nil || dancing[index] > dancing[best!] { best = index }
            }
            if let best {
                decided = round
                winner = best
            }
        }

        self.scouts = scouts
        self.quorum = quorum
        self.decidedInRound = decided
        self.chosen = winner.map { sites[$0].chunk }
        self.candidates = sites.indices.map { index in
            Candidate(
                chunk: sites[index].chunk,
                siteType: sites[index].siteType,
                feature: sites[index].feature,
                placeName: sites[index].placeName,
                distanceMetres: sites[index].distanceMetres,
                quality: qualities[index],
                foundInRound: found[index],
                dancers: history[index]
            )
        }
    }

    // The rates. See the note at the top: set, not measured.
    static let quorumShare = 0.30
    static let findChance = 0.45
    static let findReach = 2_500.0
    static let recruitment = 0.80
    static let retirement = 0.70
    static let stopSignal = 0.60

    // MARK: Reading it

    /// How many rounds were danced in all.
    public var roundsDanced: Int { candidates.map(\.dancers.count).max() ?? 0 }

    /// Whether it was over by a number of rounds.
    public func isDecided(after rounds: Int) -> Bool {
        decidedInRound.map { rounds >= $0 } ?? false
    }

    /// Whether it ended with no agreement.
    public func hasFailed(after rounds: Int) -> Bool {
        decidedInRound == nil && rounds >= Self.mostRounds
    }

    /// The candidate they chose.
    public var winner: Candidate? {
        chosen.flatMap { chunk in candidates.first { $0.chunk == chunk } }
    }

    /// Who is ahead after a number of rounds, most dancers first, the list's
    /// own order settling a tie. Cavities nobody has found yet are left out.
    public func standing(after rounds: Int) -> [(candidate: Candidate, dancers: Int)] {
        let shown = min(rounds, decidedInRound ?? rounds)
        return candidates.enumerated()
            .filter { ($0.element.foundInRound ?? .max) <= shown }
            .map { (offset: $0.offset, candidate: $0.element, dancers: $0.element.dancers(after: shown)) }
            .sorted { $0.dancers != $1.dancers ? $0.dancers > $1.dancers : $0.offset < $1.offset }
            .map { ($0.candidate, $0.dancers) }
    }

    /// The best cavity on the list by the scouts' own measure, for saying
    /// afterwards whether they found it.
    public var best: Candidate? {
        candidates.enumerated()
            .max { $0.element.quality != $1.element.quality
                ? $0.element.quality < $1.element.quality : $0.offset > $1.offset }?
            .element
    }

    // MARK: Draws

    /// SplitMix64: a stream from one number, the same on every machine.
    struct Draws {
        var state: UInt64

        init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }

        /// Nought up to but not including one.
        mutating func unit() -> Double {
            Double(next() >> 11) / Double(1 << 53)
        }
    }
}
