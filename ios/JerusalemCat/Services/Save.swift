import Foundation

/// What is kept between visits, in one small file. Places are named by their numbers in the web game, which never change.
struct Save: Codable, Equatable {
    struct Place: Codable, Equatable {
        var time: Double?                        // the best run, in seconds
        var kittens = 0                          // one bit for each of the three
        var lanterns = 0, poms = 0, golden = false
        var found: Int { (0..<3).filter { kittens >> $0 & 1 > 0 }.count }
        init() {}
        init(from decoder: Decoder) throws {
            let box = try decoder.container(keyedBy: CodingKeys.self)
            time = try box.decodeIfPresent(Double.self, forKey: .time)
            kittens = try box.decodeIfPresent(Int.self, forKey: .kittens) ?? 0
            lanterns = try box.decodeIfPresent(Int.self, forKey: .lanterns) ?? 0
            poms = try box.decodeIfPresent(Int.self, forKey: .poms) ?? 0
            golden = try box.decodeIfPresent(Bool.self, forKey: .golden) ?? false
        }
    }
    enum Steering: String, Codable { case stick, swipe, tilt }
    /// How the free roaming is held, and what is drawn over it.
    struct Controls: Codable, Equatable {
        enum Way: String, Codable, CaseIterable { case one, two, tilt }
        var way = Way.two
        var size = 1                             // of the buttons: small, medium, large
        var left = false                         // the stick under the right thumb
        var quiet = false                        // the buttons fade until a touch
        var marks = true                         // paws on the steps, and the arrow to what comes next
        /// Feel taps and purring. Off for new and existing saves.
        var vibration = false
        /// Turn behind the cat while moving. Off for new and existing saves.
        var autoTurn = false
        var numbers = false                      // pictures a second, for tests
        init() {}
        init(from decoder: Decoder) throws {
            let box = try decoder.container(keyedBy: CodingKeys.self)
            way = (try? box.decode(Way.self, forKey: .way)) ?? .two
            size = min(2, max(0, try box.decodeIfPresent(Int.self, forKey: .size) ?? 1))
            left = try box.decodeIfPresent(Bool.self, forKey: .left) ?? false
            quiet = try box.decodeIfPresent(Bool.self, forKey: .quiet) ?? false
            marks = try box.decodeIfPresent(Bool.self, forKey: .marks) ?? true
            vibration = try box.decodeIfPresent(Bool.self, forKey: .vibration) ?? false
            autoTurn = try box.decodeIfPresent(Bool.self, forKey: .autoTurn) ?? false
            numbers = try box.decodeIfPresent(Bool.self, forKey: .numbers) ?? false
        }
    }

    /// Short times never unlock full-course rewards or displace long records.
    private(set) var sprintTimes: [Int: Double] = [:]
    /// The old market record covered only 20% and remains in sprintTimes for compatibility.
    private var marketBasketTime: Double?

    /// - Parameter number: Course identifier.
    /// - Returns: Best time recorded under the current finish rules.
    func sprintBest(_ number: Int) -> Double? {
        number == Sprint.market ? marketBasketTime : sprintTimes[number]
    }

    var places: [Int: Place] = [:]
    var steering = Steering.stick
    var muted = false, taught: Set<Steering> = []
    var view: FollowCamera.View?                 // of the free roaming; nil in older files, and until one is chosen

    var known: [Int]?                            // how often each of the neighbours in the free roaming has met the cat; nil in older files
    var album: Album.Roaming?                    // what the free roaming found, and its small secrets; nil in older files
    var controls: Controls?                      // nil in older files, and until something is changed

    init() {}
    /// Every field read if present, else its default: a file from an older build, or one
    /// field short, still opens with everything else kept.
    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        marketBasketTime = try box.decodeIfPresent(Double.self, forKey: .marketBasketTime)
        sprintTimes = try box.decodeIfPresent([Int: Double].self, forKey: .sprintTimes) ?? [:]
        places = try box.decodeIfPresent([Int: Place].self, forKey: .places) ?? [:]
        steering = try box.decodeIfPresent(Steering.self, forKey: .steering) ?? .stick
        muted = try box.decodeIfPresent(Bool.self, forKey: .muted) ?? false
        taught = try box.decodeIfPresent(Set<Steering>.self, forKey: .taught) ?? []
        view = try box.decodeIfPresent(FollowCamera.View.self, forKey: .view)
        known = try box.decodeIfPresent([Int].self, forKey: .known)
        album = try box.decodeIfPresent(Album.Roaming.self, forKey: .album)
        controls = try? box.decodeIfPresent(Controls.self, forKey: .controls)
    }

    /// The order of a visit to the city. A place keeps its number for good, and only this order changes.
    static let order = [4, 0, 1, 9, 2, 7, 5, 8, 3, 10, 6, 11]
    /// where to go next: the first place that the cat has not come home from yet
    var next: Int { Self.order.first { places[$0]?.time == nil } ?? Self.order[0] }
    var kittens: Int { places.values.reduce(0) { $0 + $1.found } }

    /// The cat is home: keeps the best of this run and of those before. Answers whether it was the first, and whether the fastest.
    mutating func home(_ place: Int, _ score: Score) -> (first: Bool, best: Bool) {
        guard let time = score.home else { return (false, false) }
        if let sprint = score.sprint {
            guard sprint.number == place else { return (false, false) }
            let previous = sprintBest(place)
            let fastest = min(previous ?? time, time)
            if place == Sprint.market { marketBasketTime = fastest }
            else { sprintTimes[place] = fastest }
            return (previous == nil, previous.map { time < $0 } ?? true)
        }
        var p = places[place] ?? Place()
        let old = p.time
        p.time = min(old ?? time, time)
        p.kittens |= score.kittens; p.golden = p.golden || score.golden
        p.lanterns = max(p.lanterns, score.lanterns); p.poms = max(p.poms, score.poms)
        places[place] = p
        return (old == nil, old.map { time < $0 } ?? true)
    }

    // MARK: the album

    /// A small secret of the free roaming is found. Answers whether it was the first time,
    /// so a word can be shown once and never again.
    mutating func found(_ secret: String) -> Bool {
        var roaming = album ?? Album.Roaming()
        let first = roaming.secrets.insert(secret).inserted
        album = roaming
        return first
    }
    @discardableResult
    mutating func recordCourtyard(_ seconds: Double) -> Bool {
        guard seconds.isFinite, seconds > 0 else { return false }
        var visit = album ?? Album.Roaming()
        guard seconds < (visit.courtyardBest ?? .infinity) else { return false }
        visit.courtyardBest = seconds
        visit.secrets.insert(Courtyard.secret)
        album = visit
        return true
    }

    func has(_ secret: String) -> Bool { album?.secrets.contains(secret) ?? false }
    var secretsFound: Int { Album.secrets.filter { has($0.id) }.count }

    /// The cat stands in a secret's corner: keeps every one it finds there, and answers
    /// the ones that are new. Call it as the cat wanders, or on a pause.
    mutating func foundNear(_ at: V3) -> [Album.Secret] { Album.nearby(at).filter { found($0.id) } }

    /// What a visit to the free roaming brought, kept with what earlier visits brought:
    /// kittens and corners by their bits, pomegranates by the most in one visit. Answers
    /// the deed secrets that this visit finished, each of them once.
    /// `spots` is one bit for each corner that was used; pass 0 until the roaming says.
    mutating func keepRoaming(kittens: Int, golden: Bool, poms: Int, spots: Int = 0, known: [Int] = []) -> [Album.Secret] {
        var roaming = album ?? Album.Roaming()
        roaming.kittens |= kittens
        roaming.golden = roaming.golden || golden
        roaming.poms = max(roaming.poms, poms)
        roaming.spots |= spots
        album = roaming
        return Album.earned(roaming, known: known).filter { found($0.id) }
    }

    // MARK: the file

    static let file = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("save.json")
    /// A file that cannot be read is put aside, not written over.
    /// `first`: how the cat is steered as long as nothing was chosen
    static func load(_ file: URL = file, first: Steering = .stick) -> Save {
        guard let data = try? Data(contentsOf: file) else { var new = Save(); new.steering = first; return new }
        if let save = try? JSONDecoder().decode(Save.self, from: data) { return save }
        try? data.write(to: file.appendingPathExtension("broken"))
        var new = Save(); new.steering = first; return new
    }
    func store(_ file: URL = file) throws { try JSONEncoder().encode(self).write(to: file, options: .atomic) }
}
