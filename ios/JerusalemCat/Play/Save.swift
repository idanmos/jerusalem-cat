import Foundation

/// What is kept between visits, in one small file. Places are named by their numbers in the web game, which never change.
struct Save: Codable, Equatable {
    struct Place: Codable, Equatable {
        var time: Double?                        // the best run, in seconds
        var kittens = 0                          // one bit for each of the three
        var lanterns = 0, poms = 0, golden = false
        var found: Int { (0..<3).filter { kittens >> $0 & 1 > 0 }.count }
    }
    enum Steering: String, Codable { case stick, swipe, tilt }

    var places: [Int: Place] = [:]
    var steering = Steering.stick
    var muted = false, taught: Set<Steering> = []
    var view: FollowCamera.View?                 // of the free roaming; nil in older files, and until one is chosen

    var known: [Int]?                            // how often each of the neighbours in the free roaming has met the cat; nil in older files

    /// The order of a visit to the city. A place keeps its number for good, and only this order changes.
    static let order = [4, 0, 1, 9, 2, 7, 5, 8, 3, 10, 6, 11]
    /// where to go next: the first place that the cat has not come home from yet
    var next: Int { Self.order.first { places[$0]?.time == nil } ?? Self.order[0] }
    var kittens: Int { places.values.reduce(0) { $0 + $1.found } }

    /// The cat is home: keeps the best of this run and of those before. Answers whether it was the first, and whether the fastest.
    mutating func home(_ place: Int, _ score: Score) -> (first: Bool, best: Bool) {
        guard let time = score.home else { return (false, false) }
        var p = places[place] ?? Place()
        let old = p.time
        p.time = min(old ?? time, time)
        p.kittens |= score.kittens; p.golden = p.golden || score.golden
        p.lanterns = max(p.lanterns, score.lanterns); p.poms = max(p.poms, score.poms)
        places[place] = p
        return (old == nil, old.map { time < $0 } ?? true)
    }

    // MARK: the file

    static let file = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("save.json")
    /// A file that cannot be read is put aside, not written over.
    /// `first`: how the cat is steered as long as nothing was chosen
    static func load(_ file: URL = file, first: Steering = .stick) -> Save {
        guard let data = try? Data(contentsOf: file) else { var new = Save(); new.steering = first; return new }
        if let save = try? JSONDecoder().decode(Save.self, from: data) { return save }
        try? data.write(to: file.appendingPathExtension("broken"))
        return Save()
    }
    func store(_ file: URL = file) throws { try JSONEncoder().encode(self).write(to: file, options: .atomic) }
}
