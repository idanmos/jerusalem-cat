import Foundation
import simd

/// Home at every spot of the first court, whichever way he stands and wherever the kitten comes from: the eye never passes through a wall, both faces are turned to it,
/// and no word lies over them on a phone, on its side, or on an iPad.
/// It cannot see what only the model knows, such as leaves and washing, nor a person who walks through the picture.
func home(_ place: Place, _ file: String) throws -> Bool {
    let life = try Life(Data(contentsOf: URL(fileURLWithPath: file).deletingLastPathComponent().appendingPathComponent("Life.json")), place: place)
    let shapes: [(name: String, aspect: Float, free: HomeScene.Free)] = [
        ("phone", 0.46, .init(middle: [0, -0.3], half: [0.95, 0.5])), ("small phone", 0.56, .init(middle: [0, -0.45], half: [0.95, 0.42])),
        ("on its side", 2.17, .init(middle: [0.44, 0.05], half: [0.44, 0.85])), ("on its side, Hebrew", 2.17, .init(middle: [-0.44, 0.05], half: [0.44, 0.85])), ("iPad", 0.7, .init(middle: [0, -0.2], half: [0.95, 0.7]))]
    var visits = 0, untried = 0, walls = 0, hidden = 0, turnedAway = 0, covered: [String: Int] = [:], alone = 0, late = 0, far: [Float: Int] = [:], sharpest: Float = 0, eyes: [String] = [], round = [Int](repeating: 0, count: 7), slowest = 0.0, bad = [0, 0, 0]
    let many = CommandLine.arguments.count > 4 ? 6 : 4     // a fifth word: more spots, and what went wrong at each
    place.setSupports(life.loose.things)
    for gx in -many...many { for gz in -many...many {
        let p = V2(life.start.x, life.start.z) + V2(Float(gx), Float(gz)) * 2.35 / Float(many), on = V3(p.x, place.walkingFloor(p, below: place.ground(p) + 0.6), p.y)   // on the chair as well
        guard Courtyard.inside(on, life.start), place.open(p, wide: 0.16), !life.loose.things.contains(where: { let far = simd_length(V2($0.at.x, $0.at.z) - p) - $0.reach; return far < 0.14 && !($0.supportHeight != nil && far < -0.04) }) else { continue }
        for turned in 0..<8 { for count in 1...3 {
            var hero = Walker(place: place, on: on, yaw: Float(turned) * .pi / 4 + 0.2), camera = FollowCamera(behind: hero)
            for _ in 0..<40 { camera.update(0.05, hero) }
            let from = HomeScene.View(position: camera.position, target: camera.target, field: 62), a = (Float(turned * 5 + count) * 0.8, Float(0.5))
            let began = Date()
            var scene = HomeScene(hero, life, from: camera.position, light: [sin(a.0), a.1, cos(a.0)], staged: count), before = from.position, wall = false
            slowest = max(slowest, Date().timeIntervalSince(began)); round[Int(abs(turn(from: camera.yaw, to: scene.spot.bearing)) * 5.99 / .pi)] += 1
            visits += 1; far[scene.spot.far, default: 0] += 1
            for i in 1...(6 * 30) {
                scene.update(1 / 30, &hero, life.kittens)
                let s = min(1, Float(i) / 30 / scene.takes), v = scene.view(0.46, shapes[0].free, from: from, over: s * s * (3 - 2 * s), around: hero.position)
                if place.blocked(v.position) { wall = true }
                sharpest = max(sharpest, simd_length(v.position - before) * 30); before = v.position
            }
            let sum = walls + hidden + turnedAway + late + alone + untried + covered.values.reduce(0, +)
            defer { if walls + hidden + turnedAway + late + alone + untried + covered.values.reduce(0, +) > sum { bad[count - 1] += 1 } }
            walls += wall ? 1 : 0
            if many > 4 { let g = scene.guests.map { "\(simd_length($0.seat - V2($0.cat.position.x, $0.cat.position.z)))\($0.cat.sits ? "" : " STANDS")" }; if wall || !scene.tried || scene.guests.contains(where: { !$0.cat.sits }) { print("at", p, "yaw", turned, "kittens", count, wall ? "WALL" : "", scene.tried ? "" : "UNTRIED", "far", scene.spot.far, "bearing", scene.spot.bearing, "camera", camera.yaw, g) } }
            untried += scene.tried ? 0 : 1
            let look = scene.view(0.46, shapes[0].free)
            eyes.append("\(p.x) \(p.y) \(look.position.x) \(look.position.y) \(look.position.z) \(hero.position.x) \(hero.position.y + 0.36) \(hero.position.z) " + scene.guests.map { "\($0.cat.head.x) \($0.cat.head.y) \($0.cat.head.z)" }.joined(separator: " "))
            func away(_ at: V3, _ yaw: Float) -> Float { abs(turn(from: yaw, to: atan2(at.x - look.position.x, at.z - look.position.z))) }
            if away(hero.position, hero.yaw) > 1 || scene.guests.contains(where: { away($0.cat.position, $0.cat.yaw) > 1 }) { turnedAway += 1 }       // a neck turns that far, 1.1
            if !([hero.position + [0, 0.36, 0]] + scene.guests.map(\.cat.head)).allSatisfy({ HomeScene.sees(place, look.position, $0, []) }) { hidden += 1 }
            if scene.guests.contains(where: { !$0.cat.sits }) { late += 1 }
            if scene.guests.contains(where: { simd_length($0.cat.position - hero.position) < 0.28 || place.blocked($0.cat.position + [0, 0.12, 0]) }) { alone += 1 }
            for shape in shapes {
                let v = scene.view(shape.aspect, shape.free), tall = tan(v.field * .pi / 360), ahead = simd_normalize(v.target - v.position), side = simd_normalize(simd_cross(ahead, [0, 1, 0])), up = simd_cross(side, ahead)
                let all = [hero.position + [0, 0.42, 0], hero.position] + scene.guests.flatMap { [$0.cat.position + V3(0, 0.22, 0), $0.cat.position] }
                if all.contains(where: { q in
                    let d = q - v.position, z = simd_dot(d, ahead), at = V2(simd_dot(d, side) / (z * tall * shape.aspect), -simd_dot(d, up) / (z * tall)) - shape.free.middle
                    return z < 0.1 || abs(at.x) > shape.free.half.x + 0.02 || abs(at.y) > shape.free.half.y + 0.02
                }) { covered[shape.name, default: 0] += 1; if many > 4 { print("covered", shape.name, "at", p, "yaw", turned, "kittens", count, "far", scene.spot.far, "field", v.field) } }
            }
        } }
    } }
    if let out = CommandLine.arguments.dropFirst(3).first { try eyes.joined(separator: "\n").write(toFile: out + "/home.eyes", atomically: true, encoding: .utf8) }
    print("home: \(visits) visits, no free spot \(untried), through a wall \(walls), a face hidden \(hidden) or turned away \(turnedAway), not sitting in time \(late), kitten in him or in a wall \(alone)")
    print("under the words or out of the picture: \(covered.sorted { $0.key < $1.key }), metres to the eye: \(far.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }), fastest \(sharpest) m/s, round them in steps of 30 degrees \(round), \(Int(slowest * 1000)) ms to choose")
    print("visits with a fault: \(bad) with one, two and three kittens")
    guard try wayHome(place, file) else { return false }
    return visits > 100 && bad[0] == 0 && (bad[1] + bad[2]) * 200 < visits     // with one kitten nothing at all
}

/// And once as it is played: a call, the kitten on the roof, down into the court with the kitten in his steps, and going on afterwards.
private func wayHome(_ place: Place, _ file: String) throws -> Bool {
    var life = try Life(Data(contentsOf: URL(fileURLWithPath: file).deletingLastPathComponent().appendingPathComponent("Life.json")), place: place)
    let dt: Float = 1 / 60
    guard let k = life.rooftopKitten else { return false }
    let roof = life.kittens[k].walker.position
    var hero = Walker(place: place, on: roof + [1, 0, 0], yaw: .pi / 2), camera = FollowCamera(behind: hero), frames = 0, high = false
    _ = life.press(Walker(place: place, on: life.start, yaw: 0))
    while life.courtyard.phase != .home, frames < 60 * 60 {
        let to = life.kittens[k].found ? life.start : life.kittens[k].walker.position, d = V2(to.x - hero.position.x, to.z - hero.position.z), l = simd_length(d)
        life.update(dt, hero: &hero, wish: l > 0.3 ? d / l : .zero, press: hero.position.y > 5 && life.kittens[k].found && frames % 40 == 0, held: true)
        camera.update(dt, hero); frames += 1; high = high || hero.position.y > 5
    }
    guard high, life.courtyard.phase == .home else { print("no way home: he is at \(hero.position), \(life.courtyard.phase)"); return false }
    let from = Float(frames) * dt
    for _ in 0..<30 { life.update(dt, hero: &hero, wish: .zero, press: false, held: false); camera.update(dt, hero) }
    var scene = HomeScene(hero, life, from: camera.position, light: [0.5, 0.6, 0.6])
    for _ in 0..<(6 * 60) { life.update(dt, hero: &hero, wish: .zero, press: false, held: false); scene.update(dt, &hero, life.kittens) }
    let sat = scene.guests.map { $0.index == k && $0.cat.sits && HomeScene.sees(place, scene.view(0.46, HomeScene.Free(middle: [0, -0.3], half: [0.95, 0.5])).position, $0.cat.head, []) }
    scene.part()
    var left = scene.guests.first?.cat.position ?? .zero, leap: Float = 0
    for _ in 0..<60 { life.update(dt, hero: &hero, wish: .zero, press: false, held: false); scene.update(dt, &hero, life.kittens); if let g = scene.guests.first { leap = max(leap, simd_length(g.cat.position - left) / dt); left = g.cat.position } }
    leap = max(leap, simd_length(life.kittens[k].walker.position - left) / dt)
    print("as it is played: home after \(from) s with kitten \(k), it sits beside him and is seen \(sat), goes back into itself at \(leap) m/s at most, left over \(scene.guests.count)")
    return sat == [true] && scene.guests.isEmpty && leap < 6
}
