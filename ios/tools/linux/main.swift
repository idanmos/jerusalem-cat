// A player without eyes: plays the real movement, camera and pose code of the app on Linux and counts what goes wrong.
//   play <Nahlaot.json> <seconds> <seed>              the counts
//   play <Nahlaot.json> shot <name> <out folder>      a scene for preview.cpp: the bones, the camera
import Foundation
import simd
let place = try Place(try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
var seed: UInt64 = 1
func random() -> Float { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Float((seed >> 33) & 0xffffff) / Float(0xffffff) }
let start = V2(-4, 6)

// walks up to the middle of every wall in reach, climbs it and looks where the cat ends: is every roof one that can be reached?
if CommandLine.arguments[2] == "roofs" {
    struct Map: Decodable { let houses: [Place.House] }
    let map = try JSONDecoder().decode(Map.self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
    var up = 0, high = 0, lost = [String](), reached = Set<Int>(), tried = Set<Int>(), long: Float = 0
    for (i, h) in map.houses.enumerated() { for k in h.p.indices {
        let a = h.p[k], b = h.p[(k + 1) % h.p.count], m = (a + b) / 2, l = simd_length(b - a)
        guard l > 1.5, simd_length(m) < Place.reach - 2 else { continue }
        var n = V2(b.y - a.y, a.x - b.x) / l; if Place.inside(h.p, m + n * 0.05) { n = -n }
        let at = m + n * 0.7
        guard !place.solid([at.x, place.ground(at) + 0.3, at.y]) else { continue }
        var cat = Walker(place: place, at: at, yaw: 0), t: Float = 0, climbed = false
        if h.full - cat.position.y > Walker.tallest { high += 1; continue }
        guard h.full - cat.position.y > 1.4 else { continue }
        tried.insert(i)
        while t < 9 { cat.move(1 / 60, wish: -n, press: cat.wall != nil && cat.state == .ground && !climbed, held: true); t += 1 / 60; if cat.state == .climb { climbed = true }; if climbed, cat.state == .ground { break } }
        long = max(long, t)
        if climbed, cat.position.y > h.top - 0.4 { up += 1; reached.insert(i) } else { lost.append("house \(i) wall \(k) \(at) top \(h.top) rim \(h.rim) ended \(cat.position) \(cat.state)") }
    } }
    print("walls climbed to the roof \(up), not \(lost.count), too high \(high) | houses reached \(reached.count) of \(tried.count) | longest \(long) s")
    lost.prefix(12).forEach { print($0) }
    exit(0)
}
if CommandLine.arguments[2] == "shot" {
    let name = CommandLine.arguments[3]
    // where, which way, how the thumb points, for how long, and when to jump  (0: as soon as it is at a wall)
    let shots: [String: (V2, Float, V2, Float, Float, V2)] = [
        "alley": (start, 0, [0, -0.45], 1.9, -1, [0, 0]), "run": (start, 0, [0, -1], 2.2, -1, [140, 10]), "sit": ([-4, -4], 2.4, [0, 0], 7, -1, [330, 0]),
        "jump": (start, 0, [0, -1], 1.72, 1.4, [230, -20]), "court": ([-1, -14], 0, [0.3, -0.5], 1.4, -1, [-60, 20]), "roof": (start, 0, [-0.7, -0.1], 3.9, 0, [-40, 60]), "climb": (start, 0, [-1, -0.1], 2.3, 0, [-70, 0]),
    ]
    let (at, yaw, wish, long, jump, look) = shots[name]!
    var cat = Walker(place: place, at: at, yaw: yaw), pose = CatPose(), camera = FollowCamera(behind: cat), t: Float = 0
    while t < long { let p = jump == 0 ? cat.wall != nil && t < 3 && cat.state == .ground : jump > 0 && abs(t - jump) < 0.009; cat.move(1 / 60, wish: wish, press: p, held: true); if t > long - 1 { camera.drag(look / 60) }; camera.update(1 / 60, cat); pose.update(1 / 60, cat); t += 1 / 60 }
    var text = "\(camera.position.x) \(camera.position.y) \(camera.position.z) \(camera.target.x) \(camera.target.y) \(camera.target.z)\n"
    for m in [pose.body] + pose.skin { for c in [m.columns.0, m.columns.1, m.columns.2, m.columns.3] { text += "\(c.x) \(c.y) \(c.z) \(c.w) " }; text += "\n" }
    try text.write(toFile: CommandLine.arguments[4] + "/\(name).pose", atomically: true, encoding: .utf8)
    print(name, "cat", cat.position, "camera", camera.position, cat.state)
} else if CommandLine.arguments[2] == "paws" { // straight down the alley: how much does a paw slide while it stands?
    for wish in [0.25, 0.4, 0.55, 0.75, 1] as [Float] {
        var cat = Walker(place: place, at: start, yaw: 0), pose = CatPose(), slip = [Float](), old = [V3?](repeating: nil, count: 4), low: Float = 1, high: Float = -1, lift: Float = 0
        for i in 0..<260 {
            cat.move(1 / 120, wish: [0, -wish], press: false, held: false); pose.update(1 / 120, cat)
            for (k, (bone, rest, paw)) in [(7, V3(0.31, 0.5, -0.78), V3(0, -0.5, -0.24)), (10, V3(-0.31, 0.5, -0.78), V3(0, -0.5, -0.24)), (14, V3(0.33, 0.2, 1.18), V3(0, -0.2, -0.2)), (18, V3(-0.33, 0.2, 1.18), V3(0, -0.2, -0.2))].enumerated() {
                let s = (pose.body * pose.skin[bone] * float4x4(move: rest)).point(paw), h = s.y - place.floor([s.x, s.z], below: cat.position.y + 0.3)
                if i > 90 { low = min(low, h); lift = max(lift, h); if h < 0.004, let o = old[k] { slip.append(simd_length(V2(s.x - o.x, s.z - o.z)) * 120) } }
                old[k] = h < 0.004 ? s : nil
            }
            high = max(high, pose.body.place.y)
        }
        slip.sort()
        print("thumb \(wish): \(cat.speed) m/s, a standing paw slides \(slip.reduce(0, +) / Float(max(1, slip.count))) m/s (half under \(slip.isEmpty ? 0 : slip[slip.count / 2])), lifted up to \(lift) m, lowest \(low)")
    }
} else {
    let seconds = Float(CommandLine.arguments[2])!; seed = UInt64(CommandLine.arguments[3])! &* 977 &+ 3
    var cat = Walker(place: place, at: start, yaw: 0), pose = CatPose(), camera = FollowCamera(behind: cat), wish = V2.zero
    var under = 0, inwall = 0, camera_in = 0, climbs = 0, jumps = 0, lands = 0, stuck = 0, roofs = 0, bad = 0, quiet = 0, steps = 0, widest: Float = 0, worst: Float = 0, slip: Float = 0, slips = 0, jerk: Float = 0, swing: Float = 0
    var last = cat.position, eye = camera.position, gaze = camera.yaw, soles = [V3?](repeating: nil, count: 4), seen = Set<SIMD2<Int32>>(), spent = 0.0
    let dt: Float = 1 / 60, n = Int(seconds * 60)
    for i in 0..<n {
        if i % 45 == 0 { let a = random() * 6.28, k: Float = random() < 0.85 ? 0.3 + 0.7 * random() : 0; wish = V2(sin(a), cos(a)) * k }
        let press = random() < 0.03
        let from = Date()
        cat.move(dt, wish: wish, press: press, held: random() < 0.7); camera.update(dt, cat); pose.update(dt, cat)
        spent += Date().timeIntervalSince(from)
        let p = cat.position, g = place.ground([p.x, p.z])
        if !(p.x + p.y + p.z + pose.body.place.y + pose.skin[7].place.x + camera.position.y).isFinite { bad += 1; break }
        if p.y < g - 0.2 { under += 1 }
        if cat.state != .climb, place.solid([p.x, p.y + 0.45, p.z]) { inwall += 1 }
        if place.solid(camera.position) { camera_in += 1 }
        for e in cat.events { switch e { case .climb: climbs += 1; case .jump: jumps += 1; case .land: lands += 1; case .top: break } }
        if p.y > g + 2.5, cat.state == .ground { roofs += 1 }
        if simd_length(p - last) > 0.3 { print("pop at", i, last, "->", p, cat.state, "floor", place.floor([last.x, last.z], below: last.y + 0.3), "wall", cat.wall as Any) }
        widest = max(widest, simd_length(V2(p.x, p.z))); worst = max(worst, simd_length(p - last))
        if simd_length(wish) > 0.4, simd_length(p - last) < 0.0008, cat.state != .climb { quiet += 1 } else { quiet = 0 }
        if quiet == 150 { stuck += 1 }
        jerk = max(jerk, simd_length(camera.position - eye)); swing = max(swing, abs(turn(from: gaze, to: camera.yaw)))
        steps += pose.steps.count
        last = p; eye = camera.position; gaze = camera.yaw; seen.insert([Int32(p.x / 4), Int32(p.z / 4)])
        // how far a paw on the ground slides in a picture, at a walk
        for (k, (bone, paw)) in [(7, V3(0, -0.5, -0.24)), (10, V3(0, -0.5, -0.24)), (14, V3(0, -0.2, -0.2)), (18, V3(0, -0.2, -0.2))].enumerated() {
            let s = (pose.body * pose.skin[bone] * float4x4(move: [[0.31, 0.5, -0.78], [-0.31, 0.5, -0.78], [0.33, 0.2, 1.18], [-0.33, 0.2, 1.18]][k])).point(paw)
            if cat.state == .ground, cat.speed > 0.3, s.y < place.floor([s.x, s.z], below: p.y + 0.3) + 0.006, let old = soles[k], old.y < place.floor([old.x, old.z], below: p.y + 0.3) + 0.006 { slip += simd_length(V2(s.x - old.x, s.z - old.z)); slips += 1 }
            soles[k] = s
        }
    }
    print("under \(under) inwall \(inwall) nan \(bad) stuck \(stuck) cameraInWall \(camera_in) | climbs \(climbs) jumps \(jumps) lands \(lands) steps \(steps) roofs \(roofs / 60)s places \(seen.count) far \(widest) biggest step \(worst) camera step \(jerk) turn \(swing) | paw slides \(slip / Float(max(slips, 1)) * 60) m/s | \(spent / Double(n) * 1e6) us a picture")
}
