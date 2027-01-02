// A player without eyes: plays the real movement, camera and pose code of the app on Linux and counts what goes wrong.
//   play <Nahlaot.json> <seconds> <seed>              the counts
//   play <Nahlaot.json> shot <name> <out folder>      a scene for preview.cpp: the bones, the camera
import Foundation
import simd
// the map screen's camera: main <City.json> map <out folder>
// the width of the picture through its height: a phone, a phone on its side, an iPad, an iPad on its side
/// An optional final screen name selects the projection for recorded races.
let cameraShape = ["lying": 852.0 / 393, "pad": 0.75, "padlying": 4.0 / 3][CommandLine.arguments.last ?? ""]
let shape = cameraShape ?? 0.46
if CommandLine.arguments.count > 3, CommandLine.arguments[2] == "map" {
    let city = try JSONDecoder().decode(City.self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
    let tall: Float = 852, wide = tall * Float(shape)
    for mirrored in [false, true] {
        var view = CityCamera(city.roaming, far: 40, aspect: wide / tall)
        view.mirrored = mirrored
        view.frameWalk(city)
        for _ in 0..<240 { view.update(1 / 60, held: false) }
        for point in City.marketWalk {
            guard let pin = view.seen(city.streetPoint(point)),
                  (0.05...0.95).contains(pin.x), (0.1...0.7).contains(pin.y) else {
                print("FAIL walk projection", mirrored, point)
                exit(1)
            }
        }
    }
    for n in [4, 7, 1] {
        let home = city.courses.first { $0.number == n }!
        var c = CityCamera(home.at, far: 34, aspect: wide / tall)
        c.go(to: home.at); for _ in 0..<240 { c.update(1 / 60, held: false) }
        let pins = city.courses.compactMap { p in c.seen(p.at).map { "\(p.number) \($0.x * wide) \($0.y * tall) \(Save.order.firstIndex(of: p.number)! + 1)" } }
        let paw = c.seen(city.roaming)!, e = c.position, t = c.target
        try "\(e.x) \(e.y) \(e.z) \(t.x) \(t.y) \(t.z)".write(toFile: CommandLine.arguments[3] + "/map\(n).pose", atomically: true, encoding: .utf8)
        try (pins + ["-1 \(paw.x * wide) \(paw.y * tall) 0"]).joined(separator: "\n").write(toFile: CommandLine.arguments[3] + "/map\(n).pins", atomically: true, encoding: .utf8)
        // a finger that moves 100 points takes the city along, and two fingers leave what is between them in place
        let before = c.seen(home.at)!; c.pan(V2(100, 60) / tall); for _ in 0..<120 { c.update(1 / 60, held: true) }
        let moved = (c.seen(home.at)! - before) * V2(wide, tall), at = c.seen(home.at)!, off = V2((at.x - 0.5) * wide / tall, at.y - 0.5)
        c.zoom(1.5, from: off); for _ in 0..<120 { c.update(1 / 60, held: true) }
        print("place \(n): middle \(before), a finger of 100, 60 moved it \(moved), two fingers moved it \((c.seen(home.at)! - at) * V2(wide, tall)), far \(c.far)")
    }
    exit(0)
}
// steering by leaning, while the phone is turned: main x lean
@MainActor func keys() { // a finger, a keyboard and a controller together
    var bad = 0, playing = true, said: [String] = [], used: [Device.From] = []
    let hands = Hands(), device = Device(hands)
    func check(_ what: String, _ yes: Bool) { if !yes { bad += 1; print("BAD ", what) } }
    func key(_ k: Device.Key, _ down: Bool, _ code: Int? = nil) { device.press(code ?? k.hashValue, k, .keyboard, down) }
    device.playing = { playing }
    device.onGo = { said.append("\($0)") }; device.onAct = { said.append("act") }; device.onPause = { said.append("pause") }; device.onUse = { used.append($0) }

    hands.finger.stick = [0, -1]
    key(.right, true, 1); check("both lead", hands.stick.x > 0.6 && hands.stick.y < -0.6)
    key(.right, true, 2); key(.right, false, 1); check("D still held", hands.stick.x > 0.6)
    key(.right, false, 2); check("the finger stays", hands.stick == [0, -1])
    hands.finger.stick = .zero; check("used once", used == [.keyboard] && hands.byDevice)
    key(.left, true); key(.right, true); check("both ways are none", hands.stick == .zero); key(.left, false); key(.right, false)

    hands.finger.jump = true; key(.jump, true); check("a press", hands.takePress() && !hands.takePress())
    key(.jump, false); check("the finger still jumps", hands.jumping); hands.finger.jump = false; check("no more", !hands.jumping)
    key(.jump, true); key(.jump, false); check("a short press counts", hands.takePress() && !hands.jumping)

    device.lean([Stick.dead * 0.8, Stick.dead * 0.4]); check("the dead middle", hands.stick == .zero)
    device.lean([0.2, 0]); check("starts softly", hands.stick.x > 0 && hands.stick.x < 0.08); device.lean([1, 0]); check("whole", hands.stick.x == 1); device.lean(.zero); check("now a controller", used == [.keyboard, .controller])
    device.turn([1, 0]); var turned: Float = 0; for _ in 0..<60 { turned += hands.takeDrag(1 / 60).x }
    var slow: Float = 0; for _ in 0..<30 { slow += hands.takeDrag(1 / 30).x }
    check("a held stick turns, the same at any pace", turned > 300 && abs(turned - slow) < 1); device.turn(.zero); check("and stops", hands.takeDrag(1) == .zero)

    device.strokes = true
    key(.left, true); check("one lane", hands.takeStrokes() == [[-1, 0]] && hands.stick == .zero); key(.left, true); check("held is not twice", hands.takeStrokes().isEmpty); key(.left, false)
    device.lean([0.9, 0]); device.lean([1, 0]); device.lean([0.5, 0]); check("a stick is one lane too", hands.takeStrokes() == [[1, 0]]); device.lean(.zero); device.lean([0.9, 0]); check("and again", hands.takeStrokes().count == 1); device.lean(.zero)
    key(.down, true); check("down", hands.down); key(.down, false); check("up again", !hands.down)
    // the remote of a television: a thumb strokes it and presses it
    device.lean([-0.3, 0], .remote); device.lean([-0.8, 0.1], .remote); device.lean([-1, 0], .remote); check("a stroke on the remote is one lane", hands.takeStrokes() == [[-1, 0]] && used.last == .remote)
    device.press(-30, .jump, .remote, true); check("a press jumps, the thumb still aside", hands.takePress() && hands.jumping && hands.takeStrokes().isEmpty); device.press(-30, .jump, .remote, false); device.lean(.zero, .remote)
    device.lean([0, 0.8], .remote); check("down on the remote", hands.down); device.forget(.remote); check("a remote that is gone holds nothing", !hands.down && !hands.jumping)
    key(.up, true); check("up jumps", hands.takePress() && hands.jumping); key(.up, false); check("and lets go", !hands.jumping)
    device.strokes = false

    device.lean([1, 0]); key(.left, true); device.forget(.controller); check("the controller is gone, the key is not", hands.stick == [-1, 0]); device.forget(.keyboard); check("nothing held", hands.stick == .zero)
    said = []; key(.pause, true); key(.pause, false); key(.act, true); key(.act, false); check("pause and act", said == ["pause", "act"])
    key(.right, true); playing = false; said = []
    key(.right, false); key(.down, true); key(.down, false); key(.up, true); key(.up, false); key(.jump, true); key(.jump, false); key(.pause, true); key(.pause, false)
    check("a menu", said == ["on", "back", "choose", "leave"] && hands.stick == .zero && !hands.takePress())
    said = []; device.lean([0, 1]); device.lean([0, 0.9]); device.lean(.zero); check("a stick in a menu is one step", said == ["on"])
    device.mirrored = true; said = []; key(.left, true); check("Hebrew", said == ["on"]); key(.left, false)
    print(bad == 0 ? "PASS keys" : "FAIL keys"); exit(bad == 0 ? 0 : 1)
}
if CommandLine.arguments.count > 2, CommandLine.arguments[2] == "keys" { MainActor.assumeIsolated { keys() } }
if CommandLine.arguments.count > 2, CommandLine.arguments[2] == "lean" {
    // from upright to the side in 0.7 s; the picture turns half way; then level, and a lean of 12 degrees to the right after 2.5 s
    for (name, way) in [("top to the left", 1.0), ("top to the right", -1.0)] {
        var l = Lean(), worst: Float = 0, late: Float = 0, end: Float = 0
        for i in 0..<240 {
            let t = Double(i) / 60, k = min(1, max(0, (t - 1) / 0.7)), lean = t > 2.5 ? min(1, (t - 2.5) / 0.3) * 12.0 : 0
            let a = (k * 90 * way - lean) * .pi / 180, back = 35.0 * .pi / 180 // how far it is turned, counter clockwise; and held 35 degrees back from upright
            let g = SIMD3(-sin(a) * cos(back), -cos(a) * cos(back), -sin(back))
            l.feel(g, spin: k > 0 && k < 1 ? .pi / 2 / 0.7 : 0, at: t, hold: k < 0.5 ? .upright : way > 0 ? .topLeft : .topRight)
            if t < 1 { worst = max(worst, abs(l.aside)) }
            if t > 1.35, t < 2.5 { late = max(late, abs(l.aside), simd_length(l.stick)) }
            end = l.aside
        }
        print(name, "still:", worst, "after the turn:", late, "leaned 12 degrees to the right:", end)
    }
    exit(0)
}
// the birds: main <folder of courses> birds
if CommandLine.arguments.count > 2, CommandLine.arguments[2] == "birds" {
    var bad = 0; func check(_ what: String, _ yes: Bool) { if !yes { bad += 1; print("BAD ", what) } }
    func far(_ a: D3, _ b: D3) -> Double { hypot3(a.x - b.x, a.y - b.y, a.z - b.z) }
    for n in 0..<12 {
        let course = try Course(Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1] + "/\(n).json"))), birds = Birds(course, number: n), same = Birds(course, number: n)
        check("the same birds every time, on \(n)", birds.pigeons.map(\.home) == same.pigeons.map(\.home) && birds.pigeons.map(\.coat) == same.pigeons.map(\.coat)); check("at most twenty", birds.pigeons.count <= 20)
        for (i, a) in birds.pigeons.enumerated() { for b in birds.pigeons[..<i] { check("room for each, on \(n)", far(a.home, b.home) > 1.2) } }
        check("on a roof, on \(n)", birds.pigeons.allSatisfy { b in course.plats.contains { q in let at = q.local(b.home.x, b.home.z); return abs(at.x) <= q.halfX && abs(at.z) <= q.halfZ && abs(q.y + q.slope * at.z - b.home.y) < 0.01 } })
        print("  ", n, birds.pigeons.count, "pigeons")
    }
    for rate in [60.0, 24] { // at any pace
        let dt = 1 / rate; var birds = Birds(try Course(Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1] + "/1.json"))), number: 1), hero = Runner(try Course(Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1] + "/1.json"))))
        var dove = Dove(); dove.update(dt, time: 0, hero: .zero, carries: false, way: [0, 5, 0]); check("the dove is there at once", dove.p.y > 7)
        for _ in 0..<Int(0.35 * 60) { dove.update(1 / 60, time: 0, hero: .zero, carries: true, way: [0, 5, 0]) }; check("and at the cat in a third of a second", far(dove.p, Dove.hold) < 0.5)
        dove.update(dt, time: 0, hero: .zero, carries: false, way: [100, 0, 0]); check("it does not cross the city", dove.p.x > 90)
        let flock = birds.pigeons.filter { $0.flock == 0 }.map(\.home), near = flock[0] + [3, 0, 0], away = D3(near.x + 60, near.y, near.z); var frights = 0, all = 0.0, t = 0.0
        while t < 40 { birds.update(dt, time: t, hero: hero, at: t < 2 ? near : away, kitten: nil); if birds.fright != nil { frights += 1 }; if all == 0, birds.pigeons.filter({ $0.flock == 0 }).allSatisfy({ $0.state == .fly }) { all = t }
            check("the numbers are numbers", birds.pigeons.allSatisfy { $0.p.x.isFinite && $0.p.y.isFinite }); t += dt }
        check("one fright", frights == 1); check("all fly within half a second, not at once: \(all)", all > 0.1 && all < 0.6)
        check("all come home and peck again", birds.pigeons.allSatisfy { $0.state == .peck && far($0.p, $0.home) < 0.9 }); hero = Runner(hero.course)
    }
    print(bad == 0 ? "PASS birds" : "FAIL birds"); exit(bad == 0 ? 0 : 1)
}

// the first lesson: main <folder of courses> lesson <recordings…>
if CommandLine.arguments.count > 3, CommandLine.arguments[2] == "lesson" {
    struct Record: Decodable { let course: Int, how: String, steps: Int, presses: [[Double]] }
    var bad = 0, known: [Save.Steering] = []
    func check(_ what: String, _ yes: Bool) { if !yes { bad += 1; print("BAD ", what) } }
    func cat(_ n: Int) throws -> Runner { Runner(try Course(Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1] + "/\(n).json")))) }
    let still = try cat(1); for _ in 0..<120 where still.state != .ground { still.step(1 / 60, Runner.Wish()) }
    let lesson = Lesson { known.append($0) }

    lesson.start(.swipe, teach: true); lesson.step(0.1); check("only the stick is explained", lesson.now == nil)
    lesson.start(.tilt, teach: true); lesson.step(0.1); check("tilt is not explained", lesson.now == nil)
    lesson.start(.stick, teach: false); lesson.step(0.1); check("one who knows sees nothing", lesson.now == nil)
    lesson.start(.stick, teach: true); lesson.step(0.1); check("the stick begins with a push", lesson.now == .init(way: .stick))
    lesson.lead(ahead: 0.1); check("a small push is not yet", lesson.now != nil); lesson.lead(ahead: 0.5)
    check("ahead is learnt", lesson.now == nil && known == [.stick])
    lesson.start(.stick, teach: true); lesson.step(0.1)
    for _ in 0..<40 { lesson.step(0.1) }; check("not for long", lesson.now == nil && known.count == 2)

    for file in CommandLine.arguments[3...] { // a whole run: the one word shows at the start and goes, nothing slows
        let r = try JSONDecoder().decode(Record.self, from: Data(contentsOf: URL(fileURLWithPath: file)))
        let cat = try cat(r.course), pilot = Pilot(cat), way = Save.Steering(rawValue: r.how)!
        var next = 0, now: [Double] = [], done: Int?, hints: [String] = [], last: Lesson.Hint?
        let lesson = Lesson { check("the same way", $0 == way); done = -1 }
        lesson.start(way, teach: true)
        for t in 0..<r.steps {
            if next < r.presses.count && Int(r.presses[next][0]) == t { now = r.presses[next]; next += 1 }
            if now[5] != 0 { pilot.step(now[5]) }
            if now.count >= 8 { lesson.lead(ahead: now[7]) }
            lesson.step(1 / 60)
            if let hint = lesson.now, hint != last { hints.append("stick at \(t / 60) s") }; last = lesson.now
            var w = pilot.steer(1 / 60, brake: now[4] > 0, push: now.count >= 8 ? .init(side: now[6], ahead: now[7], place: r.how == "tilt") : nil)
            (w.jump, w.press, w.dive) = (now[1] > 0, now[2] > 0, now[3] > 0)
            cat.step(1 / 60, w)
            for e in cat.events { if case .set = e { pilot.restart() } }
            cat.events.removeAll()
            if done == -1 { done = t }
        }
        check("the lesson ends in \(file)", way != .stick || done != nil)
        print("  ", r.course, r.how, "learned after", done.map { "\($0 / 60) s of \(r.steps / 60)" } ?? "never", "hints:", hints.joined(separator: ", "))
    }
    print(bad == 0 ? "PASS lesson" : "FAIL lesson"); exit(bad == 0 ? 0 : 1)
}

// the rules of a course against a recording of the web game: main <folder of courses> run <recordings…>
if CommandLine.arguments.count > 3, CommandLine.arguments[2] == "run" {
    struct Record: Decodable { let course: Int, how: String, steps, every: Int, presses: [[Double]], places: [Double], events: [Mark], score: [[Int]] }
    struct Mark: Decodable, Equatable { let step: Int, name: String; init(_ s: Int, _ n: String) { (step, name) = (s, n) }; init(from d: Decoder) throws { var c = try d.unkeyedContainer(); step = try c.decode(Int.self); name = try c.decode(String.self) } }
    var failed = false
    /// The playable run stops on the first terminal event even when a reference trace continues.
    enum RaceEnd: Equatable {
        case home(Int)
        case out(Int)
    }
    // Clear endpoints, wall in the middle. Check both kinds of obstacle independently.
    let wall = Plat(.stone, x: 0, y: 4, z: 5, halfX: 2, halfZ: 0.1, bottom: 0)
    wall.turn(0.4)
    let polygon = Course.Piece(corners: [[-2,4],[2,4],[2,6],[-2,6]], middle: [0,5], radius: 3)
    let roof = Course.Roof(y: 4, outline: polygon, plat: wall)
    let beam = D3(0, 0, 10)
    let boxHit = CourseCamera.clearFraction([0,1,0], beam, roofs: [], plats: [wall])
    let roofHit = CourseCamera.clearFraction([0,1,0], beam, roofs: [roof], plats: [])
    let above = CourseCamera.clearFraction([0,5,0], beam, roofs: [roof], plats: [wall])
    if !(boxHit > 0.4 && boxHit < 0.45 && abs(roofHit - 0.372) < 1e-6 && above == 1) {
        failed = true; print("FAIL camera segment", boxHit, roofHit, above)
    }
    let recordings = CommandLine.arguments[3...].dropLast(cameraShape == nil ? 0 : 1)
    precondition(!recordings.isEmpty, "Provide at least one race recording")
    for file in recordings {
        let r = try JSONDecoder().decode(Record.self, from: Data(contentsOf: URL(fileURLWithPath: file)))
        let cat = Runner(try Course(Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1] + "/\(r.course).json")))), pilot = Pilot(cat), score = Score(cat.course)
        if file == CommandLine.arguments[3] {
            for event in [Runner.Event.fall, .splash(0)] {
                let testCourse = try Course(Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1] + "/\(r.course).json")))
                let testCat = Runner(testCourse), tally = Score(testCourse)
                testCat.events.append(event)
                tally.step(1 / 60, testCat, Runner.Wish(), fast: 0, eventsFrom: 0)
                for _ in 0..<2 { tally.step(1 / 60, testCat, Runner.Wish(), fast: 0, eventsFrom: testCat.events.count) }
                if tally.hearts != 2 || testCat.events.count != 1 { failed = true; print("FAIL repeated damage") }
            }
        }
        // From the recorded Jaffa approach, steer out, take the bonus and jump back.
        if r.course == 4 && (r.how == "stick" || r.how == "tilt") {
            let tilt = r.how == "tilt"
            let track = try Course(Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1] + "/4.json")))
            let runner = Runner(track), guide = Pilot(runner), short = Score(track)
            short.startSprint(number: 4, runner: runner)
            let jump = tilt ? 347 : 344
            var cursor = 0, back: Int?
            var returned = false, signaled = false
            for frame in 0..<700 {
                while cursor + 1 < r.presses.count && Int(r.presses[cursor + 1][0]) <= frame { cursor += 1 }
                let row = r.presses[cursor]
                let approach = frame < 310
                let side = approach ? (tilt ? row[6] : 0) : (frame < jump + 5 ? 1.0 : 0.0)
                let push = Pilot.Push(side: side, ahead: approach && tilt ? row[7] : 1, place: tilt)
                var wish = guide.steer(1 / 60, brake: false, push: push)
                let rejoining = back.map { ($0...($0 + 30)).contains(frame) } ?? false
                wish.jump = approach ? row[1] > 0 : (jump...(jump + 26)).contains(frame) || rejoining
                wish.press = approach && row[2] > 0
                wish.dive = approach && row[3] > 0
                if approach && !tilt {
                    // Four short takeoffs along the centre before steering toward the prize.
                    wish.jump = (79..<93).contains(frame) || (160..<174).contains(frame) ||
                        (211..<230).contains(frame) || frame >= 281
                    wish.press = [209, 215, 218].contains(frame)
                    wish.dive = false
                }
                runner.step(1 / 60, wish)
                precondition(!runner.gliding && !runner.events.contains { $0.name == "soar" || $0.name == "glide" })
                short.step(1 / 60, runner, wish, fast: 0)
                if frame <= 310 && short.sprint?.detour == .right { signaled = true }
                if runner.state == .carry { break }
                if runner.on?.side == true && back == nil { back = frame + 14 }
                if back != nil && runner.on?.side == false && runner.state == .ground {
                    returned = true
                    break
                }
                runner.events.removeAll()
                short.news.removeAll()
            }
            if !signaled || !returned || !short.golden || short.sprint?.bonus != 5 {
                failed = true
                print("FAIL Jaffa", r.how, signaled, returned, short.golden, short.sprint?.bonus ?? -1)
            } else { print("Jaffa", r.how, "cue, bonus and return passed") }
        }
        // Play the same controls against independent sprint physics and save storage.
        // Also exercise the Jaffa side roof or a voluntary exit near the far end of the market cable.
        let hasAlternate = r.course == Sprint.market || (r.course == 4 && r.how == "swipe")
        for alternate in hasAlternate ? [false, true] : [false] {
            let detour = alternate && r.course == 4
            let earlyExit = alternate && r.course == Sprint.market
            // Basket progress must increase before the full-ride credit can be granted.
            var lastRidePercent = -1
            var jumpedOff = false
            var signaled = false, landed = false, returned = false, carried = false
            let track = try Course(Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1] + "/\(r.course).json")))
            let runner = Runner(track), guide = Pilot(runner), short = Score(track)
            short.startSprint(number: r.course, runner: runner)
            var next = 0, now: [Double] = [], trains = Set<ObjectIdentifier>()
            for frame in 0..<r.steps {
                // Sprint jumps descend earlier than the full recordings with an open cape.
                let offset: Int
                switch (r.course, r.how) {
                case (0, "stick"): offset = 1
                case (0, "swipe"): offset = -2
                case (0, "tilt"): offset = 19
                case (1, "stick"): offset = 7
                case (7, "swipe"): offset = -15
                default: offset = 0
                }
                let tick = max(0, frame + offset)
                while next < r.presses.count, Int(r.presses[next][0]) <= tick { now = r.presses[next]; next += 1 }
                if r.how == "swipe" && (r.course == 1 || r.course == 4) {
                    // Jump from the central lane. On the optional branch steer right, land,
                    // tap to return and resume jumping once back over the main roof.
                    let jumping = detour && frame >= 370
                        ? (419...448).contains(frame) || (462...589).contains(frame) ||
                            (591...594).contains(frame) || (frame >= 654 && (frame - 654) % 70 < 32)
                        : frame % 70 < 32
                    let right = detour && [370, 386, 402].contains(frame)
                    now = [Double(frame), jumping ? 1 : 0, 0, 0, 0, right ? 1 : 0]
                }
                if now[5] != 0 { guide.step(now[5]) }
                var wish = guide.steer(1 / 60, brake: now[4] > 0, push: now.count >= 8 ? .init(side: now[6], ahead: now[7], place: r.how == "tilt") : nil)
                (wish.jump, wish.press, wish.dive) = (now[1] > 0, now[2] > 0, now[3] > 0)
                if earlyExit, runner.state == .line, (runner.rope?.at ?? 0) > 0.8 {
                    wish.jump = true
                    wish.press = true
                    jumpedOff = true
                }
                let fast = runner.state == .ground ? hypot(runner.v.x, runner.v.z) : 0
                runner.step(1 / 60, wish)
                precondition(!runner.gliding && !runner.events.contains { $0.name == "soar" || $0.name == "glide" })
                short.step(1 / 60, runner, wish, fast: fast)
                if case .ride(let percent) = short.sprint?.marketCue {
                    precondition(runner.state == .line && short.sprint?.bonus == 0)
                    precondition((0..<100).contains(percent) && percent >= lastRidePercent)
                    lastRidePercent = percent
                }
                if detour {
                    if frame < 370 && short.sprint?.detour == .right { signaled = true }
                    if runner.on?.side == true && short.sprint?.detour == .rejoin { landed = true }
                    if landed && runner.state == .ground && runner.on?.side == false { returned = true }
                    if runner.state == .carry { carried = true }
                }
                if let train = runner.car?.train { trains.insert(ObjectIdentifier(train)) }
                if short.home != nil || short.lost { break }
                for event in runner.events { if case .set = event { guide.restart() } }
                runner.events.removeAll()
                short.news.removeAll()
            }
            let legacy = r.course == Sprint.market ? #"{"sprintTimes":{"0":9.2,"4":25.1}}"# : "{}"
            var records = try JSONDecoder().decode(Save.self, from: Data(legacy.utf8))
            let first = records.home(r.course, short), tie = records.home(r.course, short)
            let restored = try JSONDecoder().decode(Save.self, from: JSONEncoder().encode(records))
            if !first.first || tie.best || records != restored || records.places.count != 0 ||
                records.sprintBest(r.course) != short.home || short.sprint?.progress != 100 ||
                runner.state != .ground || (r.course == 4 && trains.count != 2) {
                failed = true
                print("FAIL sprint", file, runner.s, trains.count)
            }
            if r.course == Sprint.market, let sprint = short.sprint {
                let credit = earlyExit ? 0 : 2
                if lastRidePercent < (earlyExit ? 80 : 98) || jumpedOff != earlyExit || records.sprintTimes[0] != 9.2 || restored.sprintBest(4) != 25.1 ||
                    sprint.bonus != credit || sprint.marketCue != .land || runner.s < 248 ||
                    abs((short.home ?? 0) + Double(credit) - sprint.elapsed) > 0.0001 {
                    failed = true
                    print("FAIL market crossing", file, runner.s, sprint.elapsed, sprint.bonus)
                }
            }
            if detour, let sprint = short.sprint {
                if !signaled || !landed || !returned || carried || !short.golden || sprint.bonus != 5 ||
                    abs((short.home ?? 0) + 5 - sprint.elapsed) > 0.0001 {
                    failed = true
                    print("FAIL detour", signaled, landed, returned, carried, sprint.bonus)
                }
                print("Detour", sprint.elapsed, short.home ?? 0)
            }
            print("Sprint", r.course, r.how, short.home ?? -1, trains.count)
        }
        // Include the pickup from the first frame, even before the dove grips the scarf.
        var rescueFrames = 0, obstructed = 0
        // Count the dove center in the top 18 percent during scarf contact.
        var attached = 0, highDove = 0, highest = 0.0
        var terminal: RaceEnd?
        // Use the same visual correction and guide targets as Run.show, including post-rescue landings.
        var flock = Birds(cat.course, number: r.course), offset = D3.zero, crossings = 0
        let kits = cat.course.items.filter { $0.kind == .kit }
        var sums: [[Int]] = [], camera = CourseCamera(cat, pilot, aspect: shape), eye = camera.position, look = camera.target, jump = 0.0, swing = 0.0, away = 0, edge = 0.0
        var next = 0, now: [Double] = [], events: [Mark] = [], worst = 0.0, where_ = 0, first: Int?
        let from = Date()
        for t in 0..<r.steps {
            let fresh = next < r.presses.count && Int(r.presses[next][0]) == t
            if fresh { now = r.presses[next]; next += 1 }
            if now[5] != 0 { pilot.step(now[5]) }
            var w = pilot.steer(1 / 60, brake: now[4] > 0, push: now.count >= 8 ? .init(side: now[6], ahead: now[7], place: r.how == "tilt") : nil)
            (w.jump, w.press, w.dive) = (now[1] > 0, now[2] > 0, now[3] > 0)
            let fast = cat.state == .ground ? hypot(cat.v.x, cat.v.z) : 0
            let last = cat.p, speed = hypot3(cat.v.x, cat.v.y, cat.v.z)
            cat.step(1 / 60, w)
            offset = CourseCat.ease(offset, from: last, to: cat, speed: speed, 1 / 60)
            score.step(1 / 60, cat, w, fast: fast)
            // Match Run.play while continuing to compare every recorded physics sample.
            if terminal == nil {
                if score.lost { terminal = .out(t) }
                else if score.home != nil { terminal = .home(t) }
            }
            let sum = [score.poms, score.flow, score.hearts, score.lanterns, score.kittens, score.golden ? 1 : 0, score.home == nil ? 0 : 1]
            if sums.last.map({ Array($0.dropFirst()) }) != sum { sums.append([t] + sum) }
            for e in cat.events { if case .land(let v, _) = e { camera.land(v) }; if case .glide = e { camera.glide(lane: pilot.lane) } }
            camera.update(1 / 60, cat, pilot, shown: cat.p + offset)
            let visible = cat.p + offset
            if cat.state == .carry {
                let center = visible + [0, 0.5, 0]
                rescueFrames += 1
                if CourseCamera.clearFraction(center, camera.position - center, roofs: cat.course.roofs, plats: cat.course.plats) < 1 {
                    obstructed += 1
                }
            }
            if cat.events.contains(where: { $0.name == "set" }), offset != .zero {
                failed = true
                print("FAIL rescue release", file, t, offset)
            }
            let nearKit = kits.first { !$0.got && hypot($0.at.x - cat.p.x, $0.at.z - cat.p.z) < 15 }?.at
            flock.update(1 / 60, time: Double(t) / 60, hero: cat, at: cat.p + offset, kitten: nearKit)
            if cat.rescueGrip == 1 {
                let y = camera.seen(flock.dove.p, aspect: shape)?.y ?? .infinity
                attached += 1
                if y > 0.64 { highDove += 1 }
                highest = max(highest, y)
            }
            // A one-unit corridor protects the cat silhouette. Scarf contact during a rescue is intentional.
            let ray = cat.p + offset + [0, 0.5, 0] - camera.position
            let guide = flock.dove.p - camera.position
            let depth = (guide * ray).sum() / max(0.0001, (ray * ray).sum())
            if cat.state != .carry, depth > 0, depth < 1 {
                let gap = guide - ray * depth
                if (gap * gap).sum() < 1 { crossings += 1 }
            }
            if let at = camera.seen(visible + [0, 0.4, 0], aspect: shape) { edge = max(edge, abs(at.x), abs(at.y)); if max(abs(at.x), abs(at.y)) > 0.95 { away += 1 } } else { away += 1 }
            if cat.state != .carry, !cat.events.contains(where: { $0.name == "set" }) { jump = max(jump, hypot3(camera.position.x - eye.x, camera.position.y - eye.y, camera.position.z - eye.z)); swing = max(swing, hypot3(camera.target.x - look.x, camera.target.y - look.y, camera.target.z - look.z)) }; eye = camera.position; look = camera.target
            for e in cat.events { events.append(Mark(t, e.name)); if case .set = e { pilot.restart() } }
            cat.events.removeAll()
            if t % r.every == 0 {
                let k = t / r.every * 3, d = hypot3(cat.p.x - r.places[k], cat.p.y - r.places[k + 1], cat.p.z - r.places[k + 2])
                if d > worst { (worst, where_) = (d, t) }
                if d > 0.01, first == nil { first = t }
            }
        }
        // Loss is decided on return to the roof. A heart restored before then still counts.
        let lastRescue = r.events.first { mark in
            mark.name == "set" && r.score.last(where: { $0[0] < mark.step })?[3] == 0
        }
        let finish = r.score.first { $0.last == 1 }?.first
        let expected: RaceEnd?
        if let rescue = lastRescue, rescue.step <= (finish ?? Int.max) {
            expected = .out(rescue.step)
        } else {
            expected = finish.map(RaceEnd.home)
        }
        if terminal == nil || terminal != expected {
            failed = true
            print("FAIL race ending", file, String(describing: terminal), String(describing: expected))
        } else if let terminal {
            print("Playable", r.course, r.how, terminal)
        }
        if obstructed > 0 || (rescueFrames == 0 && r.events.contains(where: { $0.name == "set" })) {
            failed = true
            print("FAIL rescue visibility", file, obstructed, rescueFrames)
        }
        if attached > 0 {
            print("Headroom", r.course, r.how, attached, highDove, highest)
            if cameraShape == nil && highest > 0.90 {
                failed = true
                print("FAIL portrait dove framing", file, highest)
            }
        }
        if rescueFrames > 0 { print("Rescue", r.course, r.how, rescueFrames, obstructed) }
        if crossings > 0 {
            failed = true
            print("FAIL guide in front of cat", r.course, r.how, crossings)
        }
        let same = events == r.events, even = sums == r.score, ok = worst < 0.01 && same && even
        if !ok { failed = true; for (a, b) in zip(events, r.events) where a != b { print("  first other event: here", a, "there", b); break } }
        if !even { for (a, b) in zip(sums, r.score) where a != b { print("  first other score: here", a, "there", b); break } }
        print(ok ? "same " : "OTHER", r.course, r.how, "\(r.steps / 60) s, furthest \(worst) m at step \(where_), over 1 cm from \(first.map(String.init) ?? "never"), events \(events.count) of \(r.events.count) \(same ? "in the same order" : ""), score \(sums.last!.dropFirst().map(String.init).joined(separator: " ")) after \(sums.count) changes \(even ? "the same" : "OTHER"), camera: cat out of the picture \(away), nearest the edge \(edge), most in a step, but when carried back, \(jump) \(swing) m, \(Date().timeIntervalSince(from) / Double(r.steps) * 1e6) us a step")
    }
    // what is saved comes back the same, and a broken file is kept aside
    let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    var record = Save.Place()
    record.time = 61.5; record.kittens = 5; record.lanterns = 12; record.poms = 317; record.golden = true
    var save = Save(); save.places[1] = record; save.steering = .tilt; save.taught = [.stick]
    try save.store(file)
    let back = Save.load(file) == save && save.next == 4 && save.places[1]!.found == 2
    try Data("{".utf8).write(to: file)
    let calm = Save.load(file) == Save() && FileManager.default.fileExists(atPath: file.path + ".broken")
    try? FileManager.default.removeItem(at: file)
    try? FileManager.default.removeItem(at: file.appendingPathExtension("broken"))
    print(back && calm ? "the save comes back the same" : "THE SAVE IS OTHER"); if !(back && calm) { failed = true }
    exit(failed ? 1 : 0)
}
// what is drawn of a course while a recording is played: counts what jumps, and writes scenes for preview.cpp
// how gentle a thumb that swings from side to side looks: main <folder of courses> thumb <recording with the stick>
if CommandLine.arguments.count > 3, CommandLine.arguments[2] == "thumb" {
    struct Record: Decodable { let course: Int, steps: Int, presses: [[Double]] }
    let args = CommandLine.arguments, r = try JSONDecoder().decode(Record.self, from: Data(contentsOf: URL(fileURLWithPath: args[3]))), course = try Course(Data(contentsOf: URL(fileURLWithPath: args[1] + "/\(r.course).json")))
    for soft in [false, true] {
        let cat = Runner(course), pilot = Pilot(cat); var camera = CourseCamera(cat, pilot, aspect: shape), shown = CourseCat(course), pose = CatPose(), slack = D3.zero, next = 0, now: [Double] = [], thumb = Thumb()
        var turns: [Float] = [], jolts: [Float] = [], sides: [Double] = [], lifts: [Double] = [], yaw: Float = 0, rate: Float = 0, v = D3.zero, eye = D3.zero, rise = 0.0
        for t in 0..<r.steps {
            if next < r.presses.count && Int(r.presses[next][0]) == t { now = r.presses[next]; next += 1 }
            let hand = V2(t / 24 % 2 == 0 ? 0.75 : -0.75, -0.65), push = soft ? thumb.push(hand, 1 / 60) : Thumb.shape(hand)
            var w = pilot.steer(1 / 60, push: push); (w.jump, w.press) = (now[1] > 0, now[2] > 0)
            let at = cat.p, speed = hypot3(cat.v.x, cat.v.y, cat.v.z); cat.step(1 / 60, w); slack = CourseCat.ease(slack, from: at, to: cat, speed: speed, 1 / 60)
            for e in cat.events { if case .land(let v, _) = e { camera.land(v) }; if case .set = e { pilot.restart() } }
            camera.update(1 / 60, cat, pilot, shown: cat.p + slack); shown.follow(cat, slack: slack, sitting: false, soft ? 1 / 60 : 10); pose.update(1 / 60, shown); cat.events.removeAll()
            let f = V3(-pose.body.columns.2.x, 0, -pose.body.columns.2.z), y = atan2(f.x, f.z), k = (y - yaw).remainder(dividingBy: 2 * .pi) * 60, up = (camera.position.y - eye.y) * 60
            if t > 30, cat.state == .ground { turns.append(abs(k) * 57.3); jolts.append(abs(k - rate) * 60 * 57.3); sides.append(hypot(cat.v.x - v.x, cat.v.z - v.z) * 60); lifts.append(abs(up - rise) * 60) }
            (yaw, rate, v, eye, rise) = (y, k, cat.v, camera.position, up)
        }
        func most(_ a: [Float]) -> String { let s = a.sorted(); return String(format: "%.0f, at most %.0f", s[s.count * 95 / 100], s.last!) }
        print(soft ? "now:   " : "before:", "the body turns \(most(turns)) degrees a second, its turn changes by \(most(jolts)) a second a second, the cat is pushed by \(most(sides.map { Float($0) })) m/s2, the picture's height by \(most(lifts.map { Float($0) })) m/s2")
    }
    exit(0)
}
// main <folder of courses> herds <number> [folder] : the gazelles alone and with a cat that comes by; with a folder also pictures of them, each second of a flight
if CommandLine.arguments.count > 3, CommandLine.arguments[2] == "herds" {
    let args = CommandLine.arguments, course = try Course(Data(contentsOf: URL(fileURLWithPath: args[1] + "/\(args[3]).json")))
    let wild = try JSONDecoder().decode(Wild.self, from: Data(contentsOf: URL(fileURLWithPath: args[1] + "/\(args[3])life.json")))
    var herds = Herds(wild, course)
    let g = herds.all[0], far = D3(g.p.x + 40, g.p.y, g.p.z), dt = 1.0 / 60
    var high = 0.0, fast = 0.0, jump = 0.0, wet = 0, close = 9.0, starts: [Double] = [], steep = 0.0
    func look(_ t: Double) {
        guard args.count > 4 else { return }
        let g = herds.all[0], eye = D3(g.p.x + 5.5, g.p.y + 1.7, g.p.z + 4)
        var o = "\(eye.x) \(max(eye.y, course.height(eye.x, eye.z) + 1)) \(eye.z) \(g.p.x) \(g.p.y + 0.4) \(g.p.z)\n"
        o += wildLines(herds, WaterBirds(wild), near: eye)
        try? o.write(toFile: args[4] + "/herd\(Int((t * 10).rounded())).pose", atomically: true, encoding: .utf8)
    }
    for t in 0..<60 * 150 {
        let s = Double(t) * dt, now = herds.all[0].p, hero = s > 60 && s < 62.1 ? D3(now.x + 9, now.y, now.z) : far, was = herds.all.map(\.p) // it comes near after a minute; places, not the gazelles themselves, so the step is measured against where each one was
        herds.update(Senses(dt: dt, time: s, cat: hero, catRuns: s >= 62), course)
        if herds.start != nil { starts.append((s * 10).rounded() / 10) }
        for (a, b) in zip(was, herds.all) {
            let v = hypot(b.p.x - a.x, b.p.z - a.z) / dt
            (high, fast, jump, steep) = (max(high, b.up), max(fast, v), max(jump, abs(b.p.y - a.y)), max(steep, abs(b.seen.pitch)))
            if course.water(b.p.x, b.p.z) != nil { wet += 1 }
        }
        if s > 63, s < 66 { for i in 0..<herds.all.count { for j in 0..<i where herds.all[i].herd == herds.all[j].herd { close = min(close, hypot(herds.all[i].p.x - herds.all[j].p.x, herds.all[i].p.z - herds.all[j].p.z)) } } }
        if [5, 61.5, 62.8, 63.2, 63.6, 64, 64.4].contains(where: { abs($0 - s) < dt / 2 }) { look(s) }
    }
    print("\(herds.all.count) gazelles, herds start at \(starts) s, the fastest runs \(fast) m/s, the highest leap \(high) m, at most \(jump) m up or down in a picture, in water \(wet), the closest two \(close) m, slope \(steep)")
    let ok = starts.contains { $0 >= 62 && $0 < 62.2 } && fast > 9 && fast < 14 && high > 0.3 && high < 1 && wet == 0 && close > 0.3
    print(ok ? "PASS" : "FAIL"); exit(ok ? 0 : 1)
}
/// The lines by which the previewer draws the wild animals around a place
func wildLines(_ herds: Herds, _ lakes: WaterBirds, near eye: D3) -> String {
    var o = ""
    for a in herds.all where hypot(a.p.x - eye.x, a.p.z - eye.z) < 140 { let l = a.seen; o += "gazelle \(a.kind.rawValue) \(l.p.x) \(l.p.y) \(l.p.z) \(l.yaw) \(l.pitch) \(l.size) \(l.pose.x) \(l.pose.y) \(l.pose.z) \(l.pose.w)\n" }
    func piece(_ name: String, _ m: float4x4) { o += "bird \(name) "; for c in [m.columns.0, m.columns.1, m.columns.2, m.columns.3] { o += "\(c.x) \(c.y) \(c.z) \(c.w) " }; o += "\n" }
    for b in lakes.all where b.seen.seen && hypot(b.p.x - eye.x, b.p.z - eye.z) < 70 {
        let l = b.seen, n = b.kind.rawValue
        piece(n, l.body); piece(n + ".head", l.head)
        if let up = l.wing { for (side, name) in [(1, ".wing.right"), (-1, ".wing.left")] as [(Float, String)] { piece(n + name, l.body * float4x4(simd_quatf(angle: side * Float(0.35 + up * 0.8), axis: [0, 0, 1]), at: [side * 0.05, 0.06, -0.04])) } }
    }
    return o
}
// main <folder of courses> lakes <number> [folder] : the water birds, left alone for a minute, then with a cat that runs by the first of them
if CommandLine.arguments.count > 3, CommandLine.arguments[2] == "lakes" {
    let args = CommandLine.arguments, course = try Course(Data(contentsOf: URL(fileURLWithPath: args[1] + "/\(args[3]).json")))
    let wild = try JSONDecoder().decode(Wild.self, from: Data(contentsOf: URL(fileURLWithPath: args[1] + "/\(args[3])life.json")))
    var lakes = WaterBirds(wild), dives = Set<Int>(), dry = 0, fled = 0, fast = 0.0, close = 9.0
    let dt = 1.0 / 60
    for t in 0..<60 * 90 {
        let s = Double(t) * dt, q = lakes.all[0].p, was = lakes.all
        lakes.update(Senses(dt: dt, time: s, cat: s < 60 ? D3(q.x + 30, q.y, q.z) : D3(q.x + max(0.5, 9 - (s - 60) * 4), q.y + 1, q.z), catRuns: s >= 60 && s < 64), course)
        if lakes.fright != nil { fled += 1 }
        for (i, b) in lakes.all.enumerated() { if !b.seen.seen { dives.insert(i) }; if course.water(b.p.x, b.p.z) == nil { dry += 1 }; fast = max(fast, hypot(b.p.x - was[i].p.x, b.p.z - was[i].p.z) / dt) }
        if args.count > 4, [8, 61.6].contains(where: { abs($0 - s) < dt / 2 }) {
            let q = lakes.all[0].p, eye = D3(q.x + 1.7, q.y + 0.85, q.z + 1.5)
            try ("\(eye.x) \(eye.y) \(eye.z) \(q.x) \(q.y) \(q.z)\n" + wildLines(Herds(wild, course), lakes, near: eye)).write(toFile: args[4] + "/lake\(Int(s)).pose", atomically: true, encoding: .utf8)
        }
        if s > 40, s < 41 { for i in 0..<lakes.all.count { for j in 0..<i { close = min(close, hypot(lakes.all[i].p.x - lakes.all[j].p.x, lakes.all[i].p.z - lakes.all[j].p.z)) } } }
    }
    print("\(lakes.all.count) birds on \(wild.ponds.count) lakes, \(dives.count) of them dived, frights \(fled), the fastest \(fast) m/s, on dry land \(dry), the closest two \(close) m")
    let ok = dives.count > 4 && fled > 0 && fast > 3 && fast < 6 && dry == 0
    print(ok ? "PASS" : "FAIL"); exit(ok ? 0 : 1)
}
// main <folder of courses> zoo <number> : five minutes of the animals in their yards, with a cat that runs by the first of them
if CommandLine.arguments.count > 3, CommandLine.arguments[2] == "zoo" {
    let args = CommandLine.arguments, course = try Course(Data(contentsOf: URL(fileURLWithPath: args[1] + "/\(args[3]).json")))
    let yards = try JSONDecoder().decode([Beasts.Yard].self, from: Data(contentsOf: URL(fileURLWithPath: args[1] + "/\(args[3])yards.json")))
    var zoo = Beasts(yards, course), out = 0, jump = 0.0, looked = Set<Int>(), walked = [Double](repeating: 0, count: zoo.all.count), close: [Beasts.Kind: Double] = [:], bad = 0
    for t in 0..<60 * 300 {
        let s = Double(t) / 60, y = yards[Int(s / 40) % yards.count], was = zoo.all.map(\.legs.p)
        zoo.update(Senses(dt: 1 / 60, time: s, cat: [y.x + y.r + 6, 3, y.z], catRuns: s.truncatingRemainder(dividingBy: 40) > 30), course)
        for (i, b) in zoo.all.enumerated() {
            let d = hypot(b.legs.p.x - was[i].x, b.legs.p.z - was[i].z); walked[i] += d; jump = max(jump, d)
            if hypot(b.legs.p.x - b.yard.x, b.legs.p.z - b.yard.z) > b.yard.r - 1 { out += 1 }
            if b.mind.state == .look { looked.insert(i) }
            if !b.legs.p.x.isFinite || !b.legs.p.y.isFinite { bad += 1 }
            if t % 60 == 0 { for c in zoo.all[(i + 1)...] where c.kind == b.kind { close[b.kind] = min(close[b.kind] ?? 99, hypot(b.legs.p.x - c.legs.p.x, b.legs.p.z - c.legs.p.z)) } }
        }
    }
    print("\(zoo.all.count) animals of \(yards.map(\.n).reduce(0, +)), \(looked.count) looked at the cat, walked \(Int(walked.min()!)) to \(Int(walked.max()!)) m, longest step \(jump), outside their yard \(out), nan \(bad), closest \(close.map { "\($0.key.rawValue) \(($0.value * 10).rounded() / 10)" }.joined(separator: ", "))")
    exit(out == 0 && bad == 0 && jump < 0.2 ? 0 : 1) // one that is far away thinks every eighth picture
}
// main <folder of courses> walks <number> : ten minutes of the people on the paths of a park, with a cat that comes by twice
if CommandLine.arguments.count > 3, CommandLine.arguments[2] == "walks" {
    let args = CommandLine.arguments
    var tight = 0, all = Passers(try Data(contentsOf: URL(fileURLWithPath: args[1] + "/\(args[3])walks.json")), count: 32)!, bad = 0, jump: Float = 0, off: Float = 0, far = [Float](repeating: 0, count: 32), waved = Set<Int>(), close: Float = 9, spent = 0.0
    for t in 0..<60 * 600 {
        let was = all.figures, s = Float(t) / 60, cat = was[0].position + V3(s > 100 && s < 110 || s > 300 && s < 310 ? 6 : 70, 5, 0), from = Date()
        all.update(1 / 60, time: s, cat: cat); spent += Date().timeIntervalSince(from)
        for (i, f) in all.figures.enumerated() {
            let d = simd_length(f.position - was[i].position); far[i] += d; jump = max(jump, d)
            if !f.position.x.isFinite || !f.yaw.isFinite { bad += 1 }
            if f.wave > 0.8 { waved.insert(i) }
            off = max(off, all.paths.map { p in p.points.map { simd_length($0 - f.position) }.min()! }.min()!)
            if t % 60 == 0 { for o in all.figures[(i + 1)...] { let l = simd_length(o.position - f.position); close = min(close, l); if l < 0.4 { tight += 1 } } }
        }
    }
    let walked = far.prefix(all.figures.count)
    print("\(all.figures.count) people on \(all.paths.count) paths, walked \(Int(walked.min()!)) to \(Int(walked.max()!)) m in ten minutes, the longest step \(jump) m a picture, furthest from a point of a path \(off) m, the closest two \(close) m (nearer than 0.4 m in \(tight) looks), waved \(waved.count), nan \(bad), \(spent / 36000 * 1e6) us a picture")
    exit(bad == 0 && jump < 0.12 && off < 2.4 ? 0 : 1)
}
// main <folder of courses> view <recording> <out folder> [seconds…]; the last scene is the end of the way
if CommandLine.arguments.count > 4, CommandLine.arguments[2] == "view" {
    struct Record: Decodable { let course: Int, how: String, steps: Int, presses: [[Double]] }
    let args = CommandLine.arguments, r = try JSONDecoder().decode(Record.self, from: Data(contentsOf: URL(fileURLWithPath: args[3])))
    let course = try Course(Data(contentsOf: URL(fileURLWithPath: args[1] + "/\(r.course).json"))), cat = Runner(course), pilot = Pilot(cat), score = Score(course)
    let kits = course.items.filter { $0.kind == .kit }.map { Kit($0, course: course) }
    var camera = CourseCamera(cat, pilot, aspect: shape), shown = CourseCat(course), pose = CatPose(), cape = Cape(cut: .shoulder), widest: Float = 0, steps = Steps(), slack = D3.zero, next = 0, now: [Double] = [], times = args.dropFirst(5).compactMap { Double($0) }, shot = 0
    var clothViolations = 0
    // Outer scarf vertices 9080, 9876 and 10616 from cat.body, in decimetres with neck weights.
    let seamSamples: [(column: Int, rest: V3, neck: Float)] = [
        (0, [-0.3333, 2.8412, -1.2708], 219.0 / 255),
        (Cape.across / 2, [0, 2.9962, -1.2152], 138.0 / 255),
        (Cape.across, [0.3333, 2.8558, -1.2935], 219.0 / 255)
    ]
    var seamGap: Float = 0
    var shownKits = (0, 0, 0), bad = 0, leap: Float = 0, lift: Float = 0, kitLeap: Float = 0, behind = 0.0, last = V3.zero, lastKits = [V3](repeating: .zero, count: kits.count), spent = 0.0, sunk = 0
    var birds = Birds(course, number: r.course), frights: [String] = []
    var living = (try? Data(contentsOf: URL(fileURLWithPath: args[1] + "/\(r.course)life.json"))).flatMap { try? JSONDecoder().decode(Wild.self, from: $0) }.map { (Herds($0, course), WaterBirds($0)) }, stampedes: [String] = []
    var passers = (try? Data(contentsOf: URL(fileURLWithPath: args[1] + "/\(r.course)walks.json"))).flatMap { Passers($0, count: 32) }
    var zoo = (try? Data(contentsOf: URL(fileURLWithPath: args[1] + "/\(r.course)yards.json"))).flatMap { try? JSONDecoder().decode([Beasts.Yard].self, from: $0) }.map { Beasts($0, course) }
    let roofs = RoofFloor(course); var loose = RoofFloor.things(course, number: r.course), fell = 0, knocks = 0, slowest = 0.0, pushed = [Double]()
    func write(_ eye: D3, _ look: D3) throws {
        var o = "\(eye.x) \(eye.y) \(eye.z) \(look.x) \(look.y) \(look.z)\n"
        for (coat, p) in [(0, pose)] + kits.filter({ hypot($0.cat.position.x - shown.position.x, $0.cat.position.z - shown.position.z) < 14 }).map({ ([2, 4, 3][$0.number % 3], $0.pose) }) {
            o += "cat \(coat) \(p.lid)\n"
            for m in [p.body] + p.skin { for c in [m.columns.0, m.columns.1, m.columns.2, m.columns.3] { o += "\(c.x) \(c.y) \(c.z) \(c.w) " }; o += "\n" }
        }
        if !cape.points.isEmpty { o += "cape \(cape.points.count) \(Cape.indices.count)\n"; for p in cape.points { o += "\(p.place.x) \(p.place.y) \(p.place.z) \(p.normal.x) \(p.normal.y) \(p.normal.z) \(p.uv.x) \(p.uv.y)\n" }; o += Cape.indices.map(String.init).joined(separator: " ") + "\n" }
        for i in course.items where !i.got && (i.kind == .pom || i.kind == .secret) && hypot(i.at.x - eye.x, i.at.z - eye.z) > 2.4 { o += "thing \(i.kind == .pom ? "pom" : "golden") \(i.at.x) \(i.at.y - 0.24) \(i.at.z) \(i.at.x) 0 \(i.kind == .pom ? 4.7 : 6)\n" }
        for (i, q) in course.plats.filter({ $0.kind == .tramp }).enumerated() { o += "thing awning\(i) \(q.x) \(q.y) \(q.z) 0 0 1\n" }
        for (n, train) in course.trains.enumerated() { for (i, q) in train.cars.enumerated() where hypot(q.x - eye.x, q.z - eye.z) < 260 { o += "thing car\(n).\(i) \(q.x) \(q.bottom) \(q.z) \(q.yaw) \(-atan(q.slope)) 1\n" } }
        for l in course.ropes { let q = l.point(l.at); o += "thing basket \(q.x) \(q.y + Runner.hang + l.bob) \(q.z) \(atan2(-(l.b.x - l.a.x), -(l.b.z - l.a.z))) 0 1\n" }
        func bird(_ name: String, _ m: float4x4) { o += "bird \(name) "; for c in [m.columns.0, m.columns.1, m.columns.2, m.columns.3] { o += "\(c.x) \(c.y) \(c.z) \(c.w) " }; o += "\n" }
        func bird(_ l: Birds.Look, _ flying: [String], _ standing: [String]) {
            for n in l.wing == nil ? standing : flying { bird(n, l.body) }
            if let legs = l.legs { bird("legs", legs) }
            if let wing = l.wing { bird(wing, l.body); bird(wing, l.body * float4x4(diagonal: [-1, 1, 1, 1])) }
        }
        bird(birds.dove.look, ["dove", birds.dove.carries ? "dove.reach" : "dove.tucked"], [])
        for p in birds.pigeons where hypot(p.p.x - eye.x, p.p.z - eye.z) < 60 { bird(p.look, ["fly.\(p.coat)"], ["stand.\(p.coat)"]) }
        for b in loose.balls where hypot(Double(b.at.x * CourseCat.size) - eye.x, Double(b.at.z * CourseCat.size) - eye.z) < 60 { bird(b.kind.rawValue, float4x4(b.turned, at: b.at * CourseCat.size) * float4x4(scale: V3(repeating: CourseCat.size))) }
        for (i, p) in (passers?.figures ?? []).enumerated() where hypot(Double(p.position.x) - eye.x, Double(p.position.z) - eye.z) < 75 { o += "person body\(i % 8) \(p.position.x) \(p.position.y) \(p.position.z) \(p.yaw) 0 \(p.size) \(p.stride) \(min(1, p.speed / 1.25)) \(p.wave) \(p.head)\n" }
        for b in zoo?.all ?? [] where hypot(b.legs.p.x - eye.x, b.legs.p.z - eye.z) < 170 { let l = b.seenAs; o += "\(b.kind == .gazelle ? "gazelle female" : "beast " + b.kind.rawValue) \(l.p.x) \(l.p.y) \(l.p.z) \(l.yaw) 0 \(l.size) \(l.pose.x) \(l.pose.y) \(l.pose.z) \(l.pose.w)\n" }
        if let l = living { o += wildLines(l.0, l.1, near: eye) }
        try o.write(toFile: args[4] + "/run\(shot).pose", atomically: true, encoding: .utf8); shot += 1
    }
    for t in 0..<r.steps {
        if next < r.presses.count && Int(r.presses[next][0]) == t { now = r.presses[next]; next += 1 }
        if now[5] != 0 { pilot.step(now[5]) }
        var w = pilot.steer(1 / 60, brake: now[4] > 0, push: now.count >= 8 ? .init(side: now[6], ahead: now[7], place: r.how == "tilt") : nil)
        (w.jump, w.press, w.dive) = (now[1] > 0, now[2] > 0, now[3] > 0)
        let fast = cat.state == .ground ? hypot(cat.v.x, cat.v.z) : 0, at = cat.p, speed = hypot3(cat.v.x, cat.v.y, cat.v.z)
        cat.step(1 / 60, w)
        slack = CourseCat.ease(slack, from: at, to: cat, speed: speed, 1 / 60)
        score.step(1 / 60, cat, w, fast: fast)
        for case .kitten(let o, let count) in score.news { kits.first { $0.item === o }?.join(count - 1) }
        steps.update(1 / 60, cat)
        for e in cat.events { if case .land(let v, _) = e { camera.land(v) }; if case .glide = e { camera.glide(lane: pilot.lane) }; if case .set = e { pilot.restart() } }
        camera.update(1 / 60, cat, pilot, shown: cat.p + slack)
        let from = Date()
        shown.follow(cat, slack: slack, sitting: false, 1 / 60)
        pose.capeOpen = cape.tucked
        pose.update(1 / 60, shown)
        shown.updateRaceCape(&cape, pose: pose, gliding: shown.gliding && cat.state == .air, dt: 1 / 60)
        // Check the attachment in life-size metres even when the cape unrolls in a glide.
        for sample in seamSamples {
            let chest = pose.skin[2].point(sample.rest)
            let neck = pose.skin[3].point(sample.rest)
            let scarf = pose.body.point(chest + (neck - chest) * sample.neck)
            let gap = simd_length(cape.points[sample.column].place - scarf) / CourseCat.size
            seamGap = max(seamGap, gap)
            if !gap.isFinite || gap > 0.006 { clothViolations += 1 }
        }
        for vertex in cape.points {
            let reach = simd_length(vertex.place - shown.position * CourseCat.size)
            if !reach.isFinite || reach > 2.4 { clothViolations += 1 }
            widest = max(widest, reach)
        }
        spent += Date().timeIntervalSince(from)
        let rolling = Date(); loose.update(1 / 60, roofs, hero: shown); slowest = max(slowest, -rolling.timeIntervalSinceNow)
        if !loose.hits.isEmpty { knocks += loose.hits.count; if Double(t) / 60 - (pushed.last ?? -9) > 2 { pushed.append(Double(t) / 60) } }
        fell = loose.balls.count { $0.at.y < $0.home.y - 2 || !($0.at.x + $0.at.y).isFinite }
        let view = atan2(camera.position.x - camera.target.x, camera.position.z - camera.target.z)
        for k in kits { k.update(1 / 60, hero: cat, trail: steps, view: view, home: false) }
        birds.update(1 / 60, time: Double(t) / 60, hero: cat, at: cat.p + slack, kitten: kits.first { !$0.item.got && hypot($0.item.at.x - cat.p.x, $0.item.at.z - cat.p.z) < 15 }?.item.at)
        zoo?.update(Senses(dt: 1 / 60, time: Double(t) / 60, cat: cat.p, catRuns: hypot(cat.v.x, cat.v.z) > 2), course)
        passers?.update(1 / 60, time: Float(t) / 60, cat: V3(SIMD3<Float>(cat.p)))
        if living != nil { let s = Senses(dt: 1 / 60, time: Double(t) / 60, cat: cat.p, catRuns: hypot(cat.v.x, cat.v.z) > 3); living!.0.update(s, course); living!.1.update(s, course); if living!.0.start != nil { stampedes.append(String(format: "%.1f", Double(t) / 60)) } }
        if birds.fright != nil { frights.append(String(format: "%.1f", Double(t) / 60)) }
        // the body as it is seen: its middle, in the world
        let seen = pose.body.point(pose.skin[1].point([0, 2.2, 0.2])), set = cat.events.contains { $0.name == "set" }
        if t > 5, cat.state != .carry, !set, simd_length(V2(seen.x - last.x, seen.z - last.z)) > 0.3 { print("  a long step, the rules went \(hypot3(cat.p.x - at.x, cat.p.y - at.y, cat.p.z - at.z)) m, swing \(shown.swing), at \(Double(t) / 60) s: \(cat.state), slack \(slack), \(cat.events.map(\.name))") }
        if t > 5, cat.state != .carry, !set { leap = max(leap, simd_length(V2(seen.x - last.x, seen.z - last.z))); lift = max(lift, abs(seen.y - last.y)) }
        if cat.state == .ground, Double(seen.y) < cat.p.y + 0.15 { sunk += 1 }
        last = seen
        for (i, k) in kits.enumerated() { let p = k.cat.position * CourseCat.size; if k.item.got { let q = camera.seen(D3(p), aspect: shape), may = camera.mayShow(D3(p)); shownKits.0 += may ? 1 : 0; shownKits.1 += 1; if let q, abs(q.x) < 1.05, abs(q.y) < 1.05, !may { shownKits.2 += 1 } }; if k.item.got, t > 5, cat.state != .carry, !set { kitLeap = max(kitLeap, simd_length(p - lastKits[i])); behind = max(behind, hypot(Double(p.x) - cat.p.x, Double(p.z) - cat.p.z)) }; lastKits[i] = p }
        if !(seen.x + pose.skin[24].place.y + kits.reduce(0) { $0 + $1.pose.body.place.y }).isFinite { bad += 1 }
        cat.events.removeAll(); score.news.removeAll()
        if let s = times.first, s < 0 ? cape.open > 0.97 : Double(t) / 60 >= s { times.removeFirst(); try write(camera.position, camera.target) }
    }
    try write(camera.position, camera.target)
    if living != nil { print("herds ran at", stampedes.joined(separator: ", "), "s") }
    print("flocks took fright at", frights.joined(separator: ", "), "s; carried back", cat.falls, "times")
    print("found kittens drawn in \(shownKits.0) of \(shownKits.1), left out while in the picture: \(shownKits.2)")
    print("loose: \(loose.balls.count) things, moved \(loose.balls.count { simd_length($0.at - $0.home) > 0.05 }), \(knocks) knocks, first pushed at \(pushed.map { Int($0) }), fell through \(fell), slowest \(slowest * 1000) ms")
    print("nan \(bad), the body's longest step \(leap) m aside and \(lift) m up or down in a sixtieth of a second, a kitten's \(kitLeap) m, furthest behind \(behind) m, too deep in a roof \(sunk), the cape reaches \(widest) m | \(spent / Double(r.steps) * 1e6) us a picture | home \(score.home ?? 0)")
    print("Maximum seam gap (mm)", seamGap * 1000)
    print("Race cape violations", clothViolations)
    exit(clothViolations == 0 && bad == 0 ? 0 : 1)
}
let place = try Place(try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
// scenarios in files of their own beside this one
let scenarios: [String: (Place, String) throws -> Bool] = ["objects": objects, "kitten": kitten, "camera": camera, "guide": guide, "models": models, "layout": layout, "home": home, "courts": courts, "cars": cars, "feel": feel, "balconies": balconies]
if CommandLine.arguments.count > 2, let scenario = scenarios[CommandLine.arguments[2]] {
    let passed = try scenario(place, CommandLine.arguments[1])
    print(passed ? "PASS" : "FAIL", CommandLine.arguments[2]); exit(passed ? 0 : 1)
}
if CommandLine.arguments.count > 2, CommandLine.arguments[2] == "courtyard" {
    let file = URL(fileURLWithPath: CommandLine.arguments[1]).deletingLastPathComponent().appendingPathComponent("Life.json")
    let facade = CourtyardLedges()
    place.ledges = facade
    // A pedestrian and a cat on opposite streets around the corner at (8.1, 6).
    let lanes = Lanes(place)
    let corner = V2(6.9, 3.3), beyond = V2(10.3, 6.8)
    let hidden = V3(beyond.x, place.ground(beyond), beyond.y)
    let nearby = V3(6.3, place.ground([6.3, 3.3]), 3.3)
    precondition(place.open(corner, wide: 0.27) && place.open(beyond, wide: 0.15), "Blocked test street")
    var resident = Person(at: corner, place: place, size: 1)
    resident.update(1 / 60, place, lanes, hero: hidden, others: [])
    precondition(resident.state == .stand && resident.met == 0, "Saw through the corner")
    for _ in 0..<12 { resident.update(1 / 60, place, lanes, hero: nearby, others: []) }
    precondition(resident.state == .notice && resident.met == 1, "Missed the visible cat")
    for _ in 0..<12 { resident.update(1 / 60, place, lanes, hero: hidden, others: []) }
    precondition(resident.state == .stand && resident.met == 1, "Tracked the cat through a wall")
    let landings = facade.tops.map { CourtyardLedges.center($0) }
    let street = landings[0] + V3(CourtyardLedges.out.x,0,CourtyardLedges.out.y) * 0.73
    for hz in [20, 30, 60, 90, 120] {
        let dt = 1 / Float(hz)
        // Rest on the first landing well past the drag grace period in both orbit modes.
        let outwardYaw = atan2(CourtyardLedges.out.x, CourtyardLedges.out.y)
        let perched = Walker(place: place, on: landings[0], yaw: outwardYaw)
        var attention = CatPose()
        var minimumLid: Float = 1
        var partialBlink = false
        for _ in 0..<(2 * hz) {
            attention.update(dt, perched)
            minimumLid = min(minimumLid, attention.lid)
            if (0.28...0.88).contains(attention.lid) { partialBlink = true }
        }
        precondition(minimumLid < 0.27 && partialBlink && attention.lid > 0.95, "Incomplete blink")
        var manual = FollowCamera(behind: perched, .close)
        manual.drag([60, -8])
        let heading = manual.yaw
        var assisted = manual
        assisted.autoTurn = true
        for _ in 0..<(4 * hz) {
            manual.update(dt, perched)
            assisted.update(dt, perched)
        }
        let drift = abs(turn(from: heading, to: manual.yaw))
        let alignment = abs(turn(from: outwardYaw, to: assisted.yaw))
        if hz == 60 { print("Bench orbit radians: manual drift", drift, "assisted alignment error", alignment) }
        precondition(drift < 0.001 && alignment < 0.01, "Unexpected bench orbit")
        precondition(!place.blocked(manual.position, eye: true) && !place.blocked(assisted.position, eye: true))
        var cat = Walker(place: place, at: V2(street.x,street.z), yaw: 0)
        // Hold towards the wall, then press once per landing. A held button is not a fresh press.
        // A blocked, upright pot should clear the nose even after a forward step.
        var nearPot = Walker(place: place, at: [5.5, 6.8], yaw: 0)
        let pot = nearPot.position + V3(0, 0, -0.39)
        let props = Loose([], things: [.init(.pot, pot)])
        props.separatePlayer(&nearPot)
        precondition(nearPot.position.z - pot.z > 0.44)
        var approach = cat
        let inward = -CourtyardLedges.out
        let initialHeight = cat.position.y
        for _ in 0..<(2 * hz) {
            approach.movePlayer(dt, wish: inward, press: false, held: true, stick: inward)
            precondition(approach.state == .ground && !approach.mounting && abs(approach.position.y - initialHeight) < 0.08)
            precondition(CourtyardLedges.local([approach.position.x, approach.position.z]).y >= facade.tops[0].depth + 0.08)
        }
        var probe = CourtyardLedges.point(1.119, 0.10, facade.tops[0].height)
        place.push(&probe, radius: Walker.radius, step: Walker.step, cat: true)
        precondition(CourtyardLedges.local([probe.x, probe.z]).y >= 0.25)
        cat = approach
        var camera = FollowCamera(behind: cat)
        for (index, goal) in (landings + Array(landings.dropLast().reversed())).enumerated() {
            let aim = simd_normalize(V2(goal.x-cat.position.x, goal.z-cat.position.z))
            let up = index > 0 && index < landings.count
            // Alternate a centered jump and an aimed jump on the way up.
            let wish: V2 = up && index % 2 == 1 ? .zero : aim
            for frame in 0..<hz {
                cat.movePlayer(dt, wish: wish, press: frame == 0, held: false, stick: wish)
                cat.keepOut(of: [])
                camera.update(dt, cat)
                precondition(camera.position.x.isFinite && camera.position.y.isFinite && camera.position.z.isFinite)
                precondition(cat.state != .climb, "Skipped a ledge via wall climb")
                precondition(!place.blocked(cat.position + V3(0,0.15,0)), "Body inside facade")
            }
            precondition(cat.state == .ground && simd_length(cat.position-goal) < 0.025,
                         "Courtyard step \(index) at \(hz) Hz: \(cat.position), expected \(goal)")
            cat.move(dt, wish: .zero, press: false, held: false, playerStick: .zero)
        }
        for _ in 0..<hz {
            cat.move(dt, wish: CourtyardLedges.out, press: false, held: false, playerStick: CourtyardLedges.out)
        }
        precondition(cat.state == .ground && cat.position.y < 0.2)
    }
    var life = try Life(Data(contentsOf: file), place: place)
    guard let target = life.rooftopKitten, target == 1 else { fatalError("Check the target against the authored roof") }
    let roof = life.kittens[target].walker.position
    precondition(roof.y > life.start.y + 6)
    precondition(!Courtyard.inside(life.start + V3(0, 4, 0), life.start))
    let hero = Walker(place: place, on: life.start, yaw: 0)
    precondition(!life.press(hero) && life.courtyard.phase == .looking)
    var trip = life.courtyard
    let outward = trip.cue(from: life.start, yaw: 0, roof: roof, start: life.start)
    precondition(outward?.sector == 2 && outward?.level == 1)
    precondition(trip.cue(from: life.start, yaw: .pi, roof: roof, start: life.start)?.sector == 6)
    var replies = 0
    for i in 0..<480 {
        trip.tick(1.0 / 60)
        if i == 6 { trip.call() }
        if trip.step(1.0 / 60, joined: false, together: true) { replies += 1 }
    }
    precondition(replies == 1 && trip.phase == .looking && abs(trip.elapsed - 8) < 0.001)
    precondition(trip.cue(from: life.start, yaw: 0, roof: roof, start: life.start) == nil)
    trip.call()
    precondition(!trip.step(0.02, joined: true, together: false))
    precondition(trip.cue(from: roof, yaw: 0, roof: roof, start: life.start)?.returning == true)
    precondition(!trip.step(0.5, joined: true, together: true))
    trip.tick(3)
    trip.call()
    precondition(trip.phase == .home && abs(trip.elapsed - 8) < 0.001)
    var save = try JSONDecoder().decode(Save.self, from: Data("{\"album\":{\"kittens\":2}}".utf8))
    precondition(save.album?.courtyardBest == nil)
    precondition(save.recordCourtyard(15))
    precondition(!save.recordCourtyard(25))
    precondition(save.recordCourtyard(12))
    let restored = try JSONDecoder().decode(Save.self, from: JSONEncoder().encode(save))
    precondition(restored.has(Courtyard.secret) && restored.album?.courtyardBest == 12 && restored.album?.kittens == 2)
    print("Courtyard target, call, bearing, return and legacy save passed")
    exit(0)
}
var seed: UInt64 = 1
func random() -> Float { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Float((seed >> 33) & 0xffffff) / Float(0xffffff) }
let start = V2(-4, 6)

// the seam between Nahlaot and the market, walked: play <json> seam. From the middle of Nahlaot
// north over Agrippas Street and in by Etz Hayim Street, with no loading screen: the same Walker,
// the same Place. Waypoints are the seam of tools/export.js, less the middle of Nahlaot (100, 232).
if CommandLine.arguments[2] == "seam" {
    let outbound = City.marketWalk
    // Keep the same walker on the way back, including velocity through the turn.
    let seam = outbound + outbound.dropLast().reversed()
    _ = try prepareCameraWatch(place, CommandLine.arguments[1])
    var passed = Watch.drawn != nil
    for hz in [30, 60, 120] {
        let dt = 1 / Float(hz)
        var cat = Walker(place: place, at: seam[0], yaw: 0), next = 1, t: Float = 0, stuck: Float = 0, deep: Float = 0, sunk: Float = 0
        var eye = FollowCamera(behind: cat, .middle)
        // Exercise a solo kitten and a full group against the same uninterrupted trail.
        var trail = Trail()
        trail.add(dt, cat)
        var groups = [1, 3].map { count in
            (1...count).map { index in
                var kitten = Kitten(place: place, at: cat.position + [0, 0, Float(index) * 0.7])
                kitten.join(trail)
                return kitten
            }
        }
        var widestGaps = [Float](repeating: 0, count: groups.count)
        /// Matches Life.update's ordering and limit on the next kitten's trail.
        func followLeader() {
            trail.add(dt, cat)
            for group in groups.indices {
                var line = [cat.position]
                var until = trail.last
                for index in groups[group].indices {
                    groups[group][index].follow(dt, trail, hero: cat, cats: line, bodies: [], until: until)
                    let kitten = groups[group][index]
                    line.append(kitten.walker.position)
                    if kitten.leads { until = min(until, kitten.at) }
                    widestGaps[group] = max(widestGaps[group], simd_length(kitten.walker.position - cat.position))
                }
            }
        }
        var watch = Watch("market " + String(hz), .middle)
        watch.begin()
        while next < seam.count, t < 900 {
            let p = V2(cat.position.x, cat.position.z), to = seam[next] - p, far = simd_length(to)
            if far < 2.5 { next += 1; continue }
            let wish = to / far
            stuck = cat.speed < 0.4 && cat.state == .ground ? stuck + dt : 0
            cat.move(dt, wish: wish, press: stuck > 1.2, held: false)
            if stuck > 1.2 { stuck = 0 }
            deep = max(deep, place.depth(cat.position + [0, 0.2, 0]))
            sunk = max(sunk, place.floor(V2(cat.position.x, cat.position.z), below: cat.position.y + 0.1) - cat.position.y)
            eye.update(dt, cat)
            watch.see(eye, cat, dt)
            followLeader()
            t += dt
        }
        print("seam: reached \(next - 1) of \(seam.count - 1) waypoints in \(t) s, ended at \(cat.position), deepest in a wall \(deep) m, sunk \(sunk) m, bounds \(place.bounds)")
        watch.say()
        let reached = next == seam.count && deep < 0.01 && sunk < 0.1
        let visible = watch.hidden < watch.seconds * 0.004 && watch.longest < 0.6 && watch.out < watch.seconds * 0.004
        let clear = watch.inside == 0 && watch.under == 0 && watch.swallowed == 0 && watch.cuts == 0
        let soloGap = simd_length(groups[0][0].walker.position - cat.position)
        // Stop at home for two seconds so the rear kitten can finish its last few strides.
        for _ in 0..<(hz * 2) {
            cat.move(dt, wish: .zero, press: false, held: false)
            followLeader()
        }
        var followed = soloGap < 3.2
        for group in groups.indices {
            let finalGap = groups[group].map { simd_length($0.walker.position - cat.position) }.max() ?? .infinity
            let rescues = groups[group].reduce(0) { $0 + $1.fetched }
            print("Followers", groups[group].count, hz, "peak", widestGaps[group], "end", finalGap, "rescues", rescues)
            if rescues != 0 || finalGap >= 3.2 || widestGaps[group] >= 10 { followed = false }
        }
        if !reached || !visible || !clear || !followed {
            for event in watch.hides.prefix(5) { print(event.1) }
            passed = false
        }
    }
    exit(passed ? 0 : 1)
}

// a jump seen from the side, picture by picture: play <json> jump <wish 0...1> <folder> <times...>
if CommandLine.arguments[2] == "jump" {
    let push = Float(CommandLine.arguments[3])!, times = CommandLine.arguments[5...].map { Float($0)! }
    var cat = Walker(place: place, at: [-2, -14], yaw: 0), pose = CatPose(), t: Float = 0, k = 0, high: Float = 0, landed: Float = 0
    for _ in 0..<150 { cat.move(1 / 120, wish: [0, -push], press: false, held: true); pose.update(1 / 120, cat) }
    let from = cat.position
    while t < 1.6 {
        cat.move(1 / 120, wish: [0, -push], press: t == 0, held: t < 0.3); pose.update(1 / 120, cat); t += 1 / 120
        high = max(high, cat.position.y - from.y); if landed == 0, cat.events.contains(where: { if case .land = $0 { return true }; return false }) { landed = t }
        if k < times.count, t >= times[k] {
            let c = cat.position, eye = V3(c.x + 1.5, from.y + 0.65, c.z - 0.5), look = V3(c.x, from.y + 0.5, c.z - 0.05)
            try scene(eye, look, [(0, pose)]).write(toFile: CommandLine.arguments[4] + "/jump\(k).pose", atomically: true, encoding: .utf8); k += 1
        }
    }
    print("high \(high) m, back on the ground after \(landed) s"); exit(0)
}
// a cat at rest, one picture of each: play <json> rest <folder>
if CommandLine.arguments[2] == "rest" {
    let acts: [(String, CatPose.Act, Float)] = [("sit", .init(), 7), ("lick", .init(wash: true), 5), ("wipe", .init(wash: true), 6.15), ("loaf", .init(loaf: true), 9), ("stretch", .init(stretch: true), 7)]
    for (name, act, long) in acts {
        var cat = Walker(place: place, at: [-2, -14], yaw: 0), pose = CatPose(), t: Float = 0
        while t < long { cat.move(1 / 60, wish: .zero, press: false, held: false); pose.update(1 / 60, cat, act: t > 4 || name == "lick" || name == "wipe" ? act : .init()); t += 1 / 60 }
        let c = cat.position, look = c + [0, 0.17, 0.02]
        let joints = (0..<6).map { i -> V3 in (pose.body * pose.skin[19 + i]).point([0, 2.3, 1.55 + Float(i) * 0.44]) - c }, hips = (pose.body * pose.skin[0]).point([0, 2.2, 1]) - c
        print(name, "hips \(hips.y)", "tail", joints.map { "\(($0.x * 100).rounded()) \(($0.y * 100).rounded()) \(($0.z * 100).rounded())" }) // in centimetres: aside, up, back
        for (k, off) in [V3(-1.0, 0.3, -0.75), V3(-0.25, 0.22, -1.3)].enumerated() { try scene(look + off, look, [(0, pose)]).write(toFile: CommandLine.arguments[3] + "/\(name)\(k).pose", atomically: true, encoding: .utf8) }
    }
    exit(0)
}
// the cape in the free roaming: play <json> cape. Held from a roof it opens, on level ground it stays shut, and a second press opens it too
if CommandLine.arguments[2] == "cape" {
    struct Map: Decodable { let houses: [Place.House] }
    let map = try JSONDecoder().decode(Map.self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
    /// runs, jumps at `edge` metres and holds the button; how often the cape opened, how high it stood, and how far and how long it flew
    func fly(_ from: V3, _ way: V2, edge: Float, hold: Bool, again: Bool = false) -> (opened: Int, high: Float, far: Float, long: Float)? {
        var cat = Walker(place: place, on: from, yaw: atan2(-way.x, -way.y)), up: V3?, t: Float = 0, opened = 0, pressed = false
        guard abs(cat.position.y - from.y) < 0.6 else { return nil }
        for _ in 0..<900 {
            let p = cat.position, gone = simd_length(V2(p.x - from.x, p.z - from.z)), press = up == nil && gone > edge, second = again && !pressed && cat.state == .air && cat.velocity.y < 0
            if press { up = p }; if second { pressed = true }
            cat.move(1 / 60, wish: way, press: press && cat.state == .ground || second, held: hold && up != nil); if up != nil { t += 1 / 60 }
            opened += cat.events.count { if case .glide = $0 { true } else { false } }
            if let up, t > 0.2, cat.state != .air { return (opened, up.y - cat.position.y, simd_length(V2(cat.position.x - up.x, cat.position.z - up.z)), t) }
        }
        return nil
    }
    var good = 0, bad = 0, far: Float = 0, plain: Float = 0, long: Float = 0
    for h in map.houses { for k in h.p.indices {
        let a = h.p[k], b = h.p[(k + 1) % h.p.count], m = (a + b) / 2, l = simd_length(b - a); guard l > 3, simd_length(m) < Place.reach - 16 else { continue }
        var n = V2(b.y - a.y, a.x - b.x) / l; if Place.inside(h.p, m + n * 0.05) { n = -n }
        let at = m - n * 2.6; guard Place.inside(h.p, at) else { continue }
        guard let r = fly([at.x, h.top + 0.1, at.y], n, edge: 1.9, hold: true), r.high > 2.5, let s = fly([at.x, h.top + 0.1, at.y], n, edge: 1.9, hold: false) else { continue }
        if r.opened == 1, s.opened == 0 { good += 1 } else { bad += 1 }; far += r.far; plain += s.far; long += r.long
    } }
    let n = Float(max(1, good + bad)); print("from a roof: opened \(good), not \(bad) | held it flies \(far / n) m in \(long / n) s, not held \(plain / n) m")
    let level = place.ground([-2, -14]), hop = fly([-2, level, -14], [0, -1], edge: 1, hold: true)!, two = fly([-2, level, -14], [0, -1], edge: 1, hold: true, again: true)!
    let capePassed = good > 10 && bad == 0 && hop.opened == 0 && two.opened == 1
    print("level ground: held \(hop.opened), a second press \(two.opened) |", capePassed ? "PASS" : "FAIL"); exit(capePassed ? 0 : 1)
}
// pictures of what lives there: play <json> meet <folder>
if CommandLine.arguments[2] == "meet" {
    let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]).deletingLastPathComponent().appendingPathComponent("Life.json")), to = CommandLine.arguments[3]
    func everyone(_ life: Life, _ pose: CatPose) -> [(coat: Int, pose: CatPose)] { [(0, pose)] + life.kittens.enumerated().map { ([2, 4, 3][$0.offset % 3], $0.element.pose) } + life.cats.enumerated().map { ($0.offset % 4 + 1, $0.element.pose) } }
    // each play thing, in use
    for (i, spot) in try Life(data, place: place).antics.spots.enumerated() {
        var life = try Life(data, place: place), cat = Walker(place: place, on: [spot.front.x + sin(spot.yaw) * 0.6, spot.at.y, spot.front.y + cos(spot.yaw) * 0.6], yaw: spot.yaw), pose = CatPose()
        _ = life.press(cat)
        for _ in 0..<(spot.kind == .nap ? 420 : spot.kind == .pot ? 200 : 190) { life.update(1 / 120, hero: &cat, wish: .zero, press: false, held: false); pose.update(1 / 120, cat, act: life.antics.act) }
        let s = sin(spot.yaw + 1.1), c = cos(spot.yaw + 1.1), look = cat.position + V3(0, 0.16, 0)
        try scene(look + V3(s * 0.95, 0.35, c * 0.95), look, everyone(life, pose), life).write(toFile: to + "/meet\(i).pose", atomically: true, encoding: .utf8)
        print(spot.kind, cat.position, life.antics.busy)
    }
    // three kittens found, on the way with them; then people in the street
    let began = Date(); _ = Lanes(place); print("ways worked out in", Date().timeIntervalSince(began) * 1000, "ms")
    var life = try Life(data, place: place), cat = Walker(place: place, on: life.start, yaw: 0), pose = CatPose()
    for k in life.kittens.map(\.walker.position) { cat = Walker(place: place, on: k + [0.2, 0.1, 0.2], yaw: 0); for _ in 0..<60 { life.update(1 / 120, hero: &cat, wish: .zero, press: false, held: false) } }
    cat = Walker(place: place, on: [-4, 0, 4], yaw: 0)
    for i in 0..<520 { life.update(1 / 120, hero: &cat, wish: [0, i < 500 ? -0.62 : 0], press: false, held: false); pose.update(1 / 120, cat, gaze: life.gaze(from: cat.position)) }
    try scene(cat.position + V3(-1.0, 0.5, -1.1), cat.position + V3(0.15, 0.1, 0.55), everyone(life, pose), life).write(toFile: to + "/meet8.pose", atomically: true, encoding: .utf8)
    print("kittens", life.kittens.map(\.walker.position), "hero", cat.position)
    if let p = life.people.min(by: { simd_length($0.position) < simd_length($1.position) }) {
        try scene(p.position + V3(-sin(p.yaw) * 3.2 + 0.8, 1.0, -cos(p.yaw) * 3.2 + 0.6), p.position + [0, 0.95, 0], everyone(life, pose), life).write(toFile: to + "/meet9.pose", atomically: true, encoding: .utf8)
    }
    exit(0)
}
// the whole of it: a player who wanders, jumps, glides and presses the button, among the people, the cats and the kittens
if CommandLine.arguments[2] == "life" {
    let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]).deletingLastPathComponent().appendingPathComponent("Life.json")), long = Float(CommandLine.arguments[3])!
    var life = try Life(data, place: place), cat = Walker(place: place, on: life.start, yaw: 0), pose = CatPose(), wish = V2.zero, count: [String: Int] = [:], t: Float = 0, bad = 0, inside = 0, jerk: Float = 0, spent = 0.0, n = 0, slow = 0.0, fly: Float = 0, catWalk: Float = 0, manWalk: Float = 0, close: Float = 99, top: Float = 0
    let dt: Float = 1 / 60
    // each kitten and play thing once by hand, then wander
    var visits = life.kittens.map(\.walker.position) + [life.golden.at] + life.antics.spots.map { V3($0.front.x, $0.at.y, $0.front.y) + [0.3, 0, 0.3] }, stay: Float = 0
    while t < long {
        if n % 45 == 0 { let a = Float.random(in: 0...6.28); wish = [sin(a), cos(a)] * Float.random(in: 0.3...1) }
        if n % 240 == 0, let p = visits.popLast() { cat = Walker(place: place, on: p + [0, 0.1, 0], yaw: 0); wish = .zero; stay = 3.5 }
        stay -= dt
        if n % 240 == 20 || (stay < 0 && Int.random(in: 0..<300) == 0) { count[life.press(cat) ? "used" : "meow", default: 0] += 1 }
        let old = life.people.map(\.position), oldCats = life.cats.map(\.walker.position), oldKittens = life.kittens.map { ($0.found, $0.walker.position) }
        let from = Date()
        life.update(dt, hero: &cat, wish: stay > 0 ? .zero : wish, press: stay < 0 && Int.random(in: 0..<40) == 0, held: true)
        pose.update(dt, cat, act: life.antics.act, gaze: life.gaze(from: cat.position))
        let took = -from.timeIntervalSinceNow; spent += took; slow = max(slow, took)
        if cat.gliding { fly += dt }
        for e in life.events { let k = "\(e)".prefix { $0 != "(" }; if case .antic(let a) = e { count["\("\(a)".prefix { $0 != "(" })", default: 0] += 1 } else { count[String(k), default: 0] += 1 } }
        for (i, p) in life.people.enumerated() { manWalk += simd_length(p.position - old[i]); if place.solid(p.position + [0, 0.5, 0]) { inside += 1 }; if p.isOut { for q in life.people[(i + 1)...] where q.isOut { close = min(close, simd_length(p.position - q.position)) } }; jerk = max(jerk, simd_length(p.position - old[i])) }
        for (i, c) in life.cats.enumerated() { catWalk += simd_length(c.walker.position - oldCats[i]); if place.solid(c.walker.position + [0, 0.35, 0]) { inside += 1 } }
        for (i, k) in life.kittens.enumerated() where oldKittens[i].0 && k.found && n > 2400 { top = max(top, simd_length(k.walker.position - oldKittens[i].1)) }
        let all = [pose] + life.kittens.map(\.pose) + life.cats.map(\.pose)
        if all.contains(where: { !($0.body.place.y + $0.skin[7].place.x + $0.skin[24].place.y).isFinite }) { bad += 1 }
        t += dt; n += 1
    }
    print("nan \(bad) in walls \(inside) | \(count.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")) | taken \(life.taken) of \(life.poms.count), found \(life.found) | glide \(fly) s, people walked \(manWalk) m, reached \(life.people.reduce(0) { $0 + $1.arrived }) of \(life.lanes.doors.count) doors, never nearer than \(close) m to each other, cats \(catWalk) m | biggest step of a person \(jerk), of a kitten \(top) | \(spent / Double(n) * 1e6) us, worst \(slow * 1e6)")
    exit(0)
}
// up on every bench and off again: play <json> bench <folder>
if ["solid", "solidPlayer"].contains(CommandLine.arguments[2]) { // walks and jumps against everything from sixteen sides: how deep does the body go in
    /// Exercise both the follower and the explicit player jump policy with identical approaches.
    func approach(_ cat: inout Walker, _ wish: V2, press: Bool, stick: V2?) {
        if CommandLine.arguments[2] == "solidPlayer" {
            cat.movePlayer(1 / 60, wish: wish, press: press, held: false, stick: stick ?? wish)
        } else {
            cat.move(1 / 60, wish: wish, press: press, held: false, playerStick: stick)
        }
    }
    var worst: [String: (deep: Float, middle: Float, at: V2)] = [:], runs = 0, stuck = 0, shut: [V3] = [], over: [String: Int] = [:]
    for (at, name) in place.bumps where simd_length(at) < 40 {
        for side in 0..<16 {
            let a = Float(side) * .pi / 8, from = at + V2(sin(a), cos(a)) * 1.6
            guard place.open(from, wide: 0.35) else { continue }
            runs += 1
            var cat = Walker(place: place, at: from, yaw: a), way = -V2(sin(a), cos(a))
            for i in 0..<240 {
                if i == 120 { way = [way.y, -way.x] }            // then along it, and turning on the spot
                if i == 180 { way = -way }
                approach(&cat, way * (side % 3 == 0 ? 0.6 : 1), press: side % 4 == 3 && i % 50 == 20, stick: nil)
                guard cat.state != .climb else { continue }
                let ahead = V3(-sin(cat.yaw), 0, -cos(cat.yaw))
                for (k, along) in [Float(0.29), 0.2, 0, -0.2, -0.28].enumerated() {
                    let deep = place.depth(cat.position + ahead * along + V3(0, 0.26, 0))
                    if deep > 0.05 { over[name, default: 0] += k == 0 ? 1 : 0 }
                    if deep > worst[name]?.deep ?? 0 { worst[name] = (deep, along, at) }
                }
            }
            let a0 = cat.position
            func gets(_ way: V2) -> Bool { var c = cat; for _ in 0..<60 { approach(&c, way, press: false, stick: nil) }; return simd_length(c.position - a0) > 0.25 }
            if !gets(V2(sin(a), cos(a))) { stuck += 1; if !(0..<8).contains(where: { gets(V2(sin(Float($0) * .pi / 4), cos(Float($0) * .pi / 4))) }) { shut.append(a0) } } // a wall may stand that way; caught is who gets away on no side
        }
    }
    print(runs, "walks,", stuck, "could not walk straight away again,", shut.count, "on no side at all", shut)
    for (name, w) in worst.sorted(by: { $0.key < $1.key }) { print(name, "deepest", w.deep, "m at", w.middle, "m along the body, near", w.at, "| pictures with the nose over 5 cm in:", over[name] ?? 0) }
    // the same ways straight on for three seconds: between two things it comes to rest. Pushed to and fro in the last second is a tremble
    var ways = 0, trembles: [String] = []
    for (at, name) in place.bumps where simd_length(at) < 40 { for side in 0..<16 {
        let a = Float(side) * .pi / 8, out = V2(sin(a), cos(a)), from = at + out * 1.6
        guard place.open(from, wide: 0.35) else { continue }
        ways += 1; var cat = Walker(place: place, at: from, yaw: a), last = V3.zero, back = 0, far: Float = 0, wide: Float = 0
        for i in 0..<180 {
            let was = cat.position, yaw = cat.yaw, thumb = -out * (side % 3 == 0 ? 0.6 : 1); approach(&cat, thumb, press: false, stick: thumb)
            let d = V3(cat.position.x - was.x, turn(from: yaw, to: cat.yaw), cat.position.z - was.z), l = simd_length(V2(d.x, d.z))
            if i > 120, cat.state == .ground, (d.x * last.x + d.z * last.z < 0 && l > 0.001) || (d.y * last.y < 0 && min(abs(d.y), abs(last.y)) > 0.008) { back += 1; far = max(far, l); wide = max(wide, abs(d.y)) }
            last = d
        }
        if back > 5, far > 0.002 || wide > 0.02 { trembles.append(String(format: "%@ %.1f, %.1f (%.0f mm, %.0f degrees)", name, at.x, at.y, far * 1000, wide * 57.3)) }
    } }
    print("\(trembles.count) of \(ways) tremble between two things:", trembles.prefix(8).joined(separator: "; "))
    exit(shut.isEmpty && trembles.count < ways / 100 ? 0 : 1)
}
if CommandLine.arguments[2] == "bench" {
    struct Map: Decodable { let solids: [[Float]] }
    let all = try JSONDecoder().decode(Map.self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))).solids.filter { $0.count > 4 }
    let samples = all.filter { $0[3] == 0.2 && $0[4] == 0.42 }, benches = samples.count / 3 // three rounds to a bench
    precondition(benches >= 4 && samples.count == benches * 3)
    var seams = 0
    for a in samples {
        for b in samples {
            let left = V2(a[0], a[2]), right = V2(b[0], b[2])
            guard abs(simd_length(left - right) - 0.5) < 0.01 else { continue }
            let top = a[1] + a[4]
            precondition(abs(place.floor((left + right) / 2, below: top + 0.01) - top) < 0.02)
            seams += 1
        }
    }
    precondition(seams == benches * 4)
    // Approach each plank across both old gaps, with no jump button. Check actual landing.
    var crossings = 0
    for mid in samples {
        let center = V2(mid[0], mid[2])
        let axis = samples.map { V2($0[0], $0[2]) - center }.filter { abs(simd_length($0) - 0.5) < 0.01 }
        guard axis.count == 2 else { continue }
        let tangent = axis[0] / simd_length(axis[0])
        let side = V2(-tangent.y, tangent.x)
        func shut(_ way: V2) -> Int { stride(from: Float(0.2), through: 0.5, by: 0.05).reduce(0) { n, far in n + [Float(0.2), 0.57, 0.7].filter { place.blocked([mid[0] + way.x * far, mid[1] + $0, mid[2] + way.y * far]) }.count } }
        let outward = shut(side) > shut(-side) ? -side : side // its own back, a wall or a planter stands behind it
        for offset in axis {
            let gap = center + offset * 0.5
            for hz in [20, 30, 60, 90, 120] {
                let dt = 1 / Float(hz)
                var walker = Walker(place: place, at: gap + outward * 0.55, yaw: atan2(outward.x, outward.y))
                var started = false
                var settled: V3?
                for _ in 0..<(2 * hz) {
                    walker.move(dt, wish: -outward, press: false, held: false, playerStick: [0,-1])
                    walker.keepOut(of: [])
                    started = started || walker.mounting
                    if started && walker.state == .ground && settled == nil { settled = walker.position }
                    if let landed = settled {
                        precondition(simd_length(walker.position - landed) < 0.01)
                        precondition(abs(simd_dot(V2(landed.x, landed.z) - gap, outward)) < 0.02)
                    }
                }
                precondition(started && walker.state == .ground && abs(walker.position.y - mid[1] - mid[4]) < 0.03)
                let facing = V2(-sin(walker.yaw), -cos(walker.yaw))
                precondition(abs(simd_dot(facing, tangent)) > 0.99)
                let nose = walker.position + V3(facing.x * 0.30, 0.16, facing.y * 0.30)
                precondition(!place.blocked(nose))
                // A deliberate reversal must still leave the plank.
                for _ in 0..<hz {
                    walker.move(dt, wish: outward, press: false, held: false, playerStick: [0,1])
                }
                precondition(walker.position.y < mid[1] + 0.20)
                crossings += 1
            }
        }
    }
    precondition(crossings == benches * 10)
    // Exercise actual input through landing, including a tap after releasing the stick.
    let flat = try Place(Data(#"{"ground":{"x":-2,"z":-2,"step":4,"n":2,"h":[0,0,0,0]},"houses":[],"streets":[],"solids":[]}"#.utf8))
    for kind in [Loose.Thing.Kind.chair, .crate, .tank] {
        let object = Loose.Thing(kind, V3.zero, yaw: -0.6)
        flat.setSupports([object])
        for hz in [20, 30, 60, 90, 120] {
            for i in 0..<16 {
                let angle = Float(i) * .pi / 8
                let outward = V2(sin(angle), cos(angle))
                for tap in [true, false] {
                    let distance: Float = !tap ? 0.60 : kind.fixed ? object.reach + Walker.radius : 0.36 // a tank is solid: the nearest that one stands to it
                    var cat = Walker(place: flat, at: outward * distance, yaw: angle)
                    let dt = 1 / Float(hz)
                    var landed = false
                    var loose = Loose([], things: [object])
                    let stick: V2 = tap ? .zero : [0,-1]
                    for frame in 0..<hz {
                        flat.setSupports(loose.things)
                        cat.move(dt, wish: tap ? .zero : -outward, press: frame == 0 && tap, held: false, playerStick: stick)
                        loose.update(dt, flat, hero: cat, mounting: cat.mounting)
                        if cat.state == .ground && abs(cat.position.y - object.supportHeight!) < 0.01 {
                            landed = true
                            break
                        }
                    }
                    precondition(landed)
                    for _ in 0..<(2 * hz) {
                        flat.setSupports(loose.things)
                        cat.move(dt, wish: tap ? .zero : -outward, press: false, held: false, playerStick: stick)
                        loose.update(dt, flat, hero: cat, mounting: cat.mounting)
                        precondition(simd_length(V2(cat.position.x, cat.position.z)) < 0.01)
                        precondition(flat.supportsPaws(at: V2(cat.position.x, cat.position.z), top: cat.position.y, facing: [-sin(cat.yaw), -cos(cat.yaw)]))
                        precondition(loose.things[0].at == object.at)
                    }
                    precondition(abs(cat.position.y - object.supportHeight!) < 0.01)
                    for _ in 0..<hz { cat.move(dt, wish: outward, press: false, held: false, playerStick: [0,1]) }
                    precondition(cat.position.y < 0.02 && !cat.mounting)
                }
            }
        }
    }
    // A stationary landing is a real breadcrumb. Replay two jumps across frame drops.
    flat.setSupports([])
    let original = try JSONDecoder().decode(Save.Controls.self, from: Data("{}".utf8))
    precondition(!original.autoTurn && !original.vibration)
    var changed = original
    changed.autoTurn = true
    changed.vibration = true
    let restored = try JSONDecoder().decode(Save.Controls.self, from: JSONEncoder().encode(changed))
    precondition(restored == changed)
    for hz in [20, 30, 60, 90, 120, 0] {
        var still = Walker(place: flat, at: .zero, yaw: 0)
        var camera = FollowCamera(behind: still)
        camera.drag([90, 16])
        let heading = camera.yaw
        var trail = Trail()
        var time: Float = 0
        var frame = 0, launches = 0
        var anchor: V3?
        while time < 9 {
            let delta: Float = hz == 0 ? [0.008, 0.016, 0.025, 0.1, 0.012][frame % 5] : 1 / Float(hz)
            let dt = min(delta, 0.05)
            let jump = launches < 2 && time > Float(launches * 2 + 1)
            if jump { launches += 1 }
            still.move(dt, wish: .zero, press: jump, held: false, playerStick: .zero)
            trail.add(dt, still)
            camera.update(dt, still)
            precondition(abs(camera.yaw - heading) < 0.001 && simd_length(camera.position).isFinite)
            if time > 7 {
                if let anchor { precondition(simd_length(camera.position - anchor) < 0.003) }
                anchor = camera.position
            }
            time += dt
            frame += 1
        }
        let landings = (1...trail.last).filter { trail[$0].cat.state == .ground && trail[$0 - 1].cat.state != .ground }
        precondition(landings.count == 2)
        for landing in landings {
            precondition(trail.landing(after: landing - 1) == landing)
        }
    }
    print("PASS saved controls, manual orbit and stationary landings across five rates and drops")
    // Free jump, no assist on takeoff. Add a crate under the descending cat.
    for hz in [20, 30, 60, 90, 120] {
        flat.setSupports([])
        var jumper = Walker(place: flat, at: .zero, yaw: 0)
        var contacts = 0, caught = false
        for frame in 0..<(2 * hz) {
            if jumper.position.y > 0.4 { flat.setSupports([Loose.Thing(.crate, .zero)]) }
            jumper.move(1 / Float(hz), wish: .zero, press: frame == 0, held: true, playerStick: .zero)
            caught = caught || jumper.mounting
            for event in jumper.events { if case .land = event { contacts += 1 } }
        }
        precondition(caught && contacts == 1 && jumper.state == .ground && abs(jumper.position.y - 0.32) < 0.01)
    }
    // Removing a support must cancel the mount, even with the stick held.
    let chair = Loose.Thing(.chair, .zero)
    for removeAt in [3, 40] {
        flat.setSupports([chair])
        var walker = Walker(place: flat, at: [0, 0.6], yaw: 0)
        for frame in 0..<100 {
            if frame == removeAt { flat.setSupports([]) }
            walker.move(1 / 60, wish: [0,-1], press: false, held: false, playerStick: [0,-1])
        }
        precondition(!walker.mounting && walker.state == .ground && walker.position.y < 0.01)
    }
    for kind in Loose.Thing.Kind.allCases {
        let prop = Loose.Thing(kind, V3(-4, place.ground([-4, 6]), 6))
        place.setSupports([prop])
        let base = prop.at
        let expected: Float
        switch kind {
        case .chair: expected = 0.47
        case .crate: expected = 0.32
        case .tank: expected = 0.9
        default: expected = 0
        }
        let actual = place.walkingFloor([base.x, base.z], below: base.y + 1)
        precondition(abs(actual - base.y - expected) < 0.01)
        if expected > 0 {
            var tipped = prop
            tipped.fallen = true
            place.setSupports([tipped])
            precondition(place.walkingFloor([base.x, base.z], below: base.y + 1) < actual)
        }
    }
    place.setSupports([])
    var up = 0, down = 0, tried = 0
    for s in all { // every standable disc: bench, low wall, step, sill, crate; success is its own top, not a fixed height
        let c = V2(s[0], s[2]), top = s[1] + s[4]
        for a in [Float(0), .pi / 2, .pi, 3 * .pi / 2] {
            let n = V2(sin(a), cos(a))
            guard place.open(c + n * 1.3, wide: 0.15), (20...100).allSatisfy({ !place.blocked([c.x + n.x * Float($0) / 100, top + 0.15, c.y + n.y * Float($0) / 100]) }) else { continue } // not over its own back: that takes a jump
            tried += 1; var d = Driver(Walker(place: place, at: c + n * 1.3, yaw: atan2(n.x, n.y))), pose = CatPose() // a thumb on the stick, as a player has
            let on = d.go(c, over: top, for: 5) { simd_length(V2($0.position.x, $0.position.z) - c) <= s[3] + 0.07 && abs($0.position.y - top) < 0.05 && $0.state == .ground }
            for i in 0..<300 { d.step(.zero); pose.update(1 / 60, d.cat, act: .init(loaf: i > 60)) }
            if on, abs(d.cat.position.y - top) < 0.05 { up += 1; if up == 1 { try scene(d.cat.position + V3(n.x * 1.5, 0.35, n.y * 1.5), d.cat.position + [0, 0.05, 0], [(0, pose)]).write(toFile: CommandLine.arguments[3] + "/bench.pose", atomically: true, encoding: .utf8) } }
            else { print("not lying on", c, "top", top, "from", c + n * 1.3, on ? "came up" : "never up", "now at", d.cat.position) }
            var low = top; for _ in 0..<90 { d.step(n); low = min(low, d.cat.position.y) }; if low < top - 0.15 { down += 1 } else { print("not down from", c, "towards", n, "now at", d.cat.position) }
            break // one open side per disc is the proof; the solid test walks every side
        }
    }
    let passed = tried == all.count && tried > 0 && up == tried && down == tried
    print("standable \(all.count), tried \(tried): up and lying there \(up), down again \(down)", passed ? "PASS" : "FAIL")
    exit(passed ? 0 : 1)
}
// up every carrying tree, sit in the fork, down backwards: play <json> tree <folder>
if CommandLine.arguments[2] == "tree" {
    var bad = 0
    for tree in place.trees {
        var done = false
        for a in stride(from: Float(0), to: 2 * .pi, by: .pi / 4) where !done {
            let n = V2(sin(a), cos(a)), from = tree.at + n * (tree.trunk + 0.55)
            guard place.open(from, wide: 0.2) else { continue }
            var cat = Walker(place: place, at: from, yaw: atan2(n.x, n.y))
            var started = false, seatedFrames = 0, requestedDown = false, descended = false
            for _ in 0..<840 {
                let d = tree.at - V2(cat.position.x, cat.position.z), l = max(simd_length(d), 0.01)
                let up = !started && cat.state == .ground && l < tree.trunk + 0.64
                if up { started = true }
                if cat.perched {
                    guard l < tree.seat, abs(cat.position.y - tree.base - tree.fork) < 0.1 else { break }
                    seatedFrames += 1
                } else if seatedFrames > 0 && !requestedDown { break }
                let down = seatedFrames == 61 && !requestedDown
                if down { requestedDown = true }
                let wish: V2 = seatedFrames < 50 || down ? d / l : .zero
                cat.move(1 / 60, wish: wish, press: up || down, held: false, playerStick: wish)
                if requestedDown && cat.state == .climb && cat.velocity.y < 0 { descended = true }
                if descended && cat.state == .ground && cat.position.y < tree.base + 0.3 { done = true; break }
            }
            if done { print("tree at", tree.at, "fork", tree.fork, "sat for one second and climbed down") }
        }
        if !done { print("FAIL tree at", tree.at, "never perched and came down"); bad += 1 }
    }
    print(place.trees.count, "carrying trees", bad == 0 && !place.trees.isEmpty ? "PASS" : "FAIL"); exit(bad == 0 && !place.trees.isEmpty ? 0 : 1)
}
// things that roll: play <json> loose <folder>
if CommandLine.arguments[2] == "loose" {
    var bad = 0; func check(_ name: String, _ ok: Bool, _ note: String) { print(ok ? "PASS" : "FAIL", name, note); if !ok { bad += 1 } }
    for r in Loose.selfTest() { check(r.name, r.ok, r.note) } // pendulum, tip, friction, clay break, laundry peg, awning settle
    let far = Walker(place: place, on: [0, 0, 40], yaw: 0), court = V2(-2, -14), y = place.ground(court)
    // a fall: how high it comes back
    for kind in Loose.Kind.allCases {
        var l = Loose([.init(kind, [court.x, y + 1, court.y])]), low = false, high: Float = 0, t: Float = 0; l.wake(0, [0, 0, 0])
        while t < 6 { l.update(1 / 60, place, hero: far); let b = l.balls[0]; if b.at.y < y + kind.radius + 0.02 { low = true }; if low, t < 1 { high = max(high, b.at.y - y - kind.radius) }; t += 1 / 60 }
        check("\(kind) falls a metre", abs(high - kind.bounce * kind.bounce) < 0.12 && l.balls[0].asleep, "back to \(high) m, asleep \(l.balls[0].asleep)")
    }
    // rolling: no sliding after a while, it slows down as the drag says, and the same at 30 and 120 pictures a second
    var ends = [V3]()
    for rate in [30, 60, 120] as [Float] {
        var l = Loose([.init(.football, [court.x, y, court.y])]), t: Float = 0, slip: Float = 0; l.wake(0, [0, 0, -2])
        while t < 1.2 { l.update(1 / rate, place, hero: far); t += 1 / rate; let b = l.balls[0]; if t > 0.7 { slip = max(slip, simd_length(V2(b.velocity.x - b.spin.z * -0.11, b.velocity.z - b.spin.x * 0.11))) } }
        ends.append(l.balls[0].at); if rate == 60 { check("it rolls", slip < 0.05, "slides \(slip) m/s, now \(simd_length(l.balls[0].velocity)) m/s after \(simd_length(l.balls[0].at - l.balls[0].home)) m") }
    }
    check("any rate", simd_length(ends[0] - ends[2]) < 0.06 && simd_length(ends[1] - ends[2]) < 0.06, "\(ends)")
    // the cat runs through all of it for two minutes
    var life = try Life(Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]).deletingLastPathComponent().appendingPathComponent("Life.json")), place: place), cat = Walker(place: place, at: [-4, 6], yaw: 0), hits = 0, under = 0, walls = 0, way: Float = 0, fast: Float = 0, spent = 0.0, pose = CatPose(), shot = false
    print("lie there:", life.loose.balls.map { "\($0.kind)" })
    for i in 0..<7200 {
        let p = V2(cat.position.x, cat.position.z), goal = life.loose.balls[(i / 240) % life.loose.balls.count].at, d = V2(goal.x, goal.z) - p, old = life.loose.balls.map(\.at)
        life.update(1 / 60, hero: &cat, wish: d / max(0.01, simd_length(d)) * (i % 240 < 200 ? 0.9 : 0), press: false, held: false); pose.update(1 / 60, cat)
        let from = Date(); var copy = life.loose; copy.update(1 / 60, place, hero: cat); spent += -from.timeIntervalSinceNow
        hits += life.loose.hits.count
        for (k, b) in life.loose.balls.enumerated() { let step = simd_length(b.at - old[k]); if step < 5 { way += step }; fast = max(fast, simd_length(b.velocity)); if b.at.y < place.ground([b.at.x, b.at.z]) { under += 1 }; if place.solid(b.at) { walls += 1 } }
        if !shot, i > 30, life.loose.balls.contains(where: { $0.kind == .football && simd_length($0.velocity) > 1.5 && simd_length($0.at - cat.position) < 1 }) { shot = true; try scene(cat.position + [1.5, 0.45, 0.9], cat.position + [0, 0.15, -0.3], [(0, pose)], life).write(toFile: CommandLine.arguments[3] + "/ball.pose", atomically: true, encoding: .utf8) }
    }
    check("two minutes of play", under == 0 && walls == 0 && way > 5, "rolled \(way) m, \(hits) knocks, at most \(fast) m/s, under the ground \(under), in walls \(walls), \(spent / 7200 * 1e6) us a picture")
    let look = V3(-5.5, place.ground([-5.5, 7.9]), 7.9); try scene(look + [1.3, 0.55, -0.9], look, [], Life(Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]).deletingLastPathComponent().appendingPathComponent("Life.json")), place: place)).write(toFile: CommandLine.arguments[3] + "/oranges.pose", atomically: true, encoding: .utf8)
    exit(bad == 0 ? 0 : 1)
}
// people in their streets, each from a few metres ahead, with the cat beside the way: play <json> street <folder>
if CommandLine.arguments[2] == "street" {
    var life = try Life(Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]).deletingLastPathComponent().appendingPathComponent("Life.json")), place: place), hero = Walker(place: place, on: [0, 40, 0], yaw: 0), k = 0
    for i in 0..<24000 where k < 10 {
        life.update(1 / 60, hero: &hero, wish: .zero, press: false, held: false)
        guard i % 900 == 899, let p = life.people.filter({ $0.state == .walk }).randomElement() else { continue }
        let f = V2(-sin(p.yaw), -cos(p.yaw)), side = V2(f.y, -f.x), at = V2(p.position.x, p.position.z), eye = at + f * 4.6 + side * 0.7, by = at + f * 1.9 - side * 0.55
        guard place.open(from: at, to: eye, wide: 0.3), !place.solid([by.x, place.ground(by) + 0.2, by.y]) else { continue }
        var cat = Walker(place: place, at: by, yaw: p.yaw + .pi + 0.4), pose = CatPose()
        for _ in 0..<420 { cat.move(1 / 60, wish: .zero, press: false, held: false); pose.update(1 / 60, cat, gaze: p.position + [0, 1.4, 0]) }
        let low = place.ground(eye)
        try scene([eye.x, low + 1.05, eye.y], [at.x, low + 1.0, at.y], [(0, pose)] + life.cats.enumerated().map { ($0.offset % 4 + 1, $0.element.pose) }, life).write(toFile: CommandLine.arguments[3] + "/s\(k).pose", atomically: true, encoding: .utf8); k += 1
    }
    print(k, "pictures"); exit(0)
}
// walks up to every wall in reach, every half metre, and climbs it: does every climb lead to the roof, and is the cat inside of anything on its way? It cannot prove that a sill is where it is drawn
if CommandLine.arguments[2] == "roofs" {
    struct Map: Decodable { let houses: [Place.House] }
    let map = try JSONDecoder().decode(Map.self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
    var up = 0, high = 0, beneath = 0, lost = [String](), reached = Set<Int>(), tried = Set<Int>(), long: Float = 0, deep: (much: Float, at: V3) = (0, .zero)
    for (i, h) in map.houses.enumerated() { for k in h.p.indices {
        let a = h.p[k], b = h.p[(k + 1) % h.p.count], l = simd_length(b - a)
        guard l > 1.5 else { continue }
        var n = V2(b.y - a.y, a.x - b.x) / l; if Place.inside(h.p, (a + b) / 2 + n * 0.05) { n = -n }
        for along in stride(from: Float(0.5), to: l - 0.4, by: 0.5) {
            let m = a + (b - a) * along / l, at = m + n * 0.7
            guard simd_length(m) < Place.reach - 2, place.open(at, wide: 0.15) else { continue }
            var cat = Walker(place: place, at: at, yaw: 0), t: Float = 0, climbed = false
            if h.full - cat.position.y > Walker.tallest { high += 1; continue }
            guard h.full - cat.position.y > 1.4 else { continue }
            tried.insert(i)
            while t < 9 {
                cat.move(1 / 60, wish: -n, press: cat.wall != nil && cat.state == .ground && !climbed, held: true); t += 1 / 60
                if cat.state == .climb { climbed = true; for up in [Float(0.1), 0.3, 0.5, 0.7] { let much = place.depth(cat.position + [0, up, 0]); if much > deep.much { deep = (much, cat.position) } } }
                if climbed, cat.state == .ground { break }
            }
            let under = V2(cat.position.x, cat.position.z); if !climbed, !place.clear([under.x, place.ground(under), under.y], n, radius: Walker.radius, tall: 0.8, to: h.full - 0.4) { beneath += 1; continue } // a balcony: nobody climbs through it
            long = max(long, t)
            if climbed, cat.position.y > h.top - 0.4 { up += 1; reached.insert(i) } else { lost.append("house \(i) wall \(k) \(at) top \(h.top) rim \(h.rim) ended \(cat.position) \(cat.state)") }
        }
    } }
    let passed = lost.isEmpty && up > 0 && deep.much < 0.05
    print("climbs to the roof \(up), not \(lost.count), too high \(high), beneath a balcony \(beneath) | houses reached \(reached.count) of \(tried.count) | longest \(long) s | at most \(deep.much) m inside something, at \(deep.at)", passed ? "PASS" : "FAIL")
    lost.prefix(12).forEach { print($0) }
    exit(passed ? 0 : 1)
}
/// What preview.cpp draws: the camera, cats (0 is the hero, 1 to 4 the other coats), and what lives in the place.
func scene(_ eye: V3, _ look: V3, _ cats: [(coat: Int, pose: CatPose)], _ life: Life? = nil) -> String {
    var text = "\(eye.x) \(eye.y) \(eye.z) \(look.x) \(look.y) \(look.z)\n"
    for (coat, pose) in cats { text += "cat \(coat) \(pose.lid)\n"; for m in [pose.body] + pose.skin { for c in [m.columns.0, m.columns.1, m.columns.2, m.columns.3] { text += "\(c.x) \(c.y) \(c.z) \(c.w) " }; text += "\n" } }
    guard let life else { return text }
    func thing(_ name: String, _ p: V3, _ yaw: Float = 0, _ tip: Float = 0, _ size: Float = 1) { if simd_length(p - eye) < 30 { text += "thing \(name) \(p.x) \(p.y) \(p.z) \(yaw) \(tip) \(size)\n" } }
    for (i, p) in life.poms.enumerated() where !p.taken { thing("pom", p.at, Float(i)) }
    if !life.golden.taken { thing("golden", life.golden.at + [0, 0.22, 0], 0, 0, 1.8) }
    for (i, s) in life.antics.spots.enumerated() {
        thing("spot\(i)", s.at, s.yaw, 0, s.size); let p = life.antics.place(ofPot: i)
        if s.kind == .pot, !life.antics.pots[i].broken { thing("pot\(i)", s.at + V3(sin(s.yaw) * p.back, p.height, cos(s.yaw) * p.back) * s.size, s.yaw, p.tip, s.size) }
    }
    for b in life.loose.balls where simd_length(b.at - eye) < 30 { let m = float4x4(b.turned), c = [m.columns.0, m.columns.1, m.columns.2, SIMD4(b.at, 1)]; text += "bird \(b.kind.rawValue) " + c.map { "\($0.x) \($0.y) \($0.z) \($0.w)" }.joined(separator: " ") + "\n" }
    for (i, p) in life.people.enumerated() where p.isOut && simd_length(p.position - eye) < 40 { text += "person body\(i) \(p.position.x) \(p.position.y) \(p.position.z) \(p.yaw) 0 \(p.size) \(p.stride) \(min(1, p.speed / 1.25)) \(p.wave) \(p.head)\n" }
    return text
}

if CommandLine.arguments[2] == "shot" {
    let name = CommandLine.arguments[3]
    // where, which way, how the thumb points, for how long, and when to jump  (0: as soon as it is at a wall)
    let shots: [String: (V2, Float, V2, Float, Float, V2)] = [
        "alley": (start, 0, [0, -0.45], 1.9, -1, [0, 0]), "run": (start, 0, [0, -1], 2.2, -1, [140, 10]), "sit": ([-4, -4], 2.4, [0, 0], 7, -1, [330, 0]),
        "jump": (start, 0, [0, -1], 1.72, 1.4, [230, -20]), "court": ([-1, -14], 0, [0.3, -0.5], 1.4, -1, [-60, 20]), "roof": (start, 0, [-0.7, -0.1], 3.9, 0, [-40, 60]), "climb": (start, 0, [-1, -0.1], 2.3, 0, [-70, 0]),
    ]
    let (at, yaw, wish, long, jump, look) = shots[name]!
    var cat = Walker(place: place, at: at, yaw: yaw), pose = CatPose(), camera = FollowCamera(behind: cat, FollowCamera.View(rawValue: ProcessInfo.processInfo.environment["VIEW"] ?? "") ?? .middle), t: Float = 0
    while t < long { let p = jump == 0 ? cat.wall != nil && t < 3 && cat.state == .ground : jump > 0 && abs(t - jump) < 0.009; cat.move(1 / 60, wish: wish, press: p, held: true); if t > long - 1 { camera.drag(look / 60) }; camera.update(1 / 60, cat); pose.update(1 / 60, cat); t += 1 / 60 }
    try scene(camera.position, camera.target, [(0, pose)]).write(toFile: CommandLine.arguments[4] + "/\(name).pose", atomically: true, encoding: .utf8)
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
    var last = cat.position, eye = camera.position, gaze = camera.yaw, soles = [V3?](repeating: nil, count: 4), seen = Set<SIMD2<Int32>>(), spent = 0.0, was: Float = 0
    let dt: Float = 1 / 60, n = Int(seconds * 60)
    for i in 0..<n {
        if i % 45 == 0 { let a = random() * 6.28, k: Float = random() < 0.85 ? 0.3 + 0.7 * random() : 0; wish = V2(sin(a), cos(a)) * k }
        let press = random() < 0.03
        let from = Date()
        cat.move(dt, wish: wish, press: press, held: random() < 0.7); camera.update(dt, cat); pose.update(dt, cat)
        spent += Date().timeIntervalSince(from)
        // what the eye takes for a jolt: farther in one picture than the cat is fast, aside, up, or up at a landing
        if !cat.mounting, !cat.events.contains(where: { if case .land = $0 { return true }; return false }) {
            let d = cat.position - last, flat = simd_length(V2(d.x, d.z)) - max(cat.speed, was) * dt, up = d.y - max(cat.velocity.y, 0) * dt
            if flat > 0.08 { print("JOLT side", flat, i, last, "->", cat.position, cat.state) }
            if up > 0.12 { print("JOLT up", up, i, last, "->", cat.position, cat.state) }
        } else if !cat.mounting, cat.position.y - last.y > 0.12 { print("JOLT landing", cat.position.y - last.y, i, last, "->", cat.position, cat.state) }
        was = cat.speed
        let p = cat.position, g = place.ground([p.x, p.z])
        if !(p.x + p.y + p.z + pose.body.place.y + pose.skin[7].place.x + camera.position.y).isFinite { bad += 1; break }
        if p.y < g - 0.2 { under += 1 }
        if cat.state != .climb, place.solid([p.x, p.y + 0.45, p.z]) { inwall += 1 }
        if place.solid(camera.position) { camera_in += 1 }
        for e in cat.events { switch e { case .glide: break; case .climb: climbs += 1; case .jump: jumps += 1; case .land: lands += 1; case .top: break } }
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
