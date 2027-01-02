import Foundation
import simd

/// The cat's bones. The shapes of the gaits, the tail and the ears come from the web game (cat.js); new here are the paws:
/// they are set down on the real ground and stay there until the step is over.
struct CatPose {
    static let decimetre: Float = 0.1   // life size: the model is measured in decimetres
    /// What the cat does besides walking.
    struct Act { var scratch = false, nap = false, glad = false, wash = false, loaf = false, stretch = false; var paw: Float = 0; var twist: Float = 0; var doze: Float = 0 }   // twist: the spine bends aside where a wall would clip head or hind; doze: the eyes close, 0 to 1
    static let names = ["hips", "spine", "chest", "neck", "head", "fl1L", "fl2L", "fl3L", "fl1R", "fl2R", "fl3R", "hl1L", "hl2L", "hl3L", "hl4L", "hl1R", "hl2R", "hl3R", "hl4R",
                        "t0", "t1", "t2", "t3", "t4", "t5", "earL", "earR", "cape"]
    private static let parents = [-1, 0, 1, 2, 3, 2, 5, 6, 2, 8, 9, 0, 11, 12, 13, 0, 15, 16, 17, 0, 19, 20, 21, 22, 23, 4, 4, 2]
    private static let rest: [V3] = body + front(1) + front(-1) + hind(1) + hind(-1) + tail + ends
    private static let body: [V3] = [V3(0, 2.2, 1), V3(0, 2.2, 0.2), V3(0, 2.2, -0.6), V3(0, 2.3, -1.25), V3(0, 2.85, -1.8)]
    private static let ends: [V3] = [V3(0.25, 3.22, -1.95), V3(-0.25, 3.22, -1.95), V3(0, 2.62, -1.2)]
    private static let tail: [V3] = (0..<6).map { V3(0, 2.3, 1.55 + Float($0) * 0.44) }
    private static func front(_ k: Float) -> [V3] { [V3(k * 0.32, 2, -0.85), V3(k * 0.33, 1.34, -0.6), V3(k * 0.31, 0.5, -0.78)] }
    private static func hind(_ k: Float) -> [V3] { [V3(k * 0.3, 1.95, 1), V3(k * 0.36, 1.3, 0.64), V3(k * 0.33, 0.75, 1.36), V3(k * 0.33, 0.2, 1.18)] }

    // the tail, joint by joint
    private static let standing: [Float] = [-0.62, 0.12, 0.26, 0.3, 0.28, 0.24], running: [Float] = [0.12, 0.02, 0.04, 0.05, 0.06, 0.06]
    private static let flying: [Float] = [-0.2, 0.1, 0.12, 0.1, 0.08, 0.06], seated: [Float] = [-0.75, 0.18, 0.1, 0.05, 0, 0]
    private static let gliding: [Float] = [-0.1, 0.03, 0.05, 0.05, 0.04, 0.03], happy: [Float] = [-1.15, -0.16, -0.08, 0.06, 0.26, 0.42], asleep: [Float] = [0.42, 0.05, -0.05, -0.1, -0.1, -0.1], lying: [Float] = [0.62, -0.05, -0.32, -0.02, 0.16, 0.14]

    private struct Leg {
        let bones: [Int]          // from the body down
        let paw: V3               // the sole, from the last bone
        let front: Bool, left: Bool
        let walk, gallop: Float   // when in the round it steps, 0 to 1
        var planted: V3?          // where it stands now
        var down = false
        var give: Float = 0       // how firmly it holds that place
    }
    private var legs = [
        Leg(bones: [5, 6, 7], paw: [0, -0.5, -0.24], front: true, left: true, walk: 0.25, gallop: 0),
        Leg(bones: [8, 9, 10], paw: [0, -0.5, -0.24], front: true, left: false, walk: 0.75, gallop: 0.1),
        Leg(bones: [11, 12, 13, 14], paw: [0, -0.2, -0.2], front: false, left: true, walk: 0, gallop: 0.48),
        Leg(bones: [15, 16, 17, 18], paw: [0, -0.2, -0.2], front: false, left: false, walk: 0.5, gallop: 0.57),
    ]

    private(set) var skin = [float4x4](repeating: matrix_identity_float4x4, count: 28)  // for each bone, from the resting body to the moving one
    private(set) var body = matrix_identity_float4x4                                     // from there to the world
    private(set) var steps: [V3] = []                                                    // paws that came down in this picture
    private(set) var lid: Float = 1                                                      // 1 is an open eye
    let kitten: Bool

    init(kitten: Bool = false) { self.kitten = kitten }

    private var time: Float = 0, round: Float = 0, still: Float = 0
    private var walk: Float = 0, run: Float = 0, gallop: Float = 0, air: Float = 0, climb: Float = 0, sit: Float = 0
    private var wash: Float = 0, washed: Float = 0, loaf: Float = 0, stretch: Float = 0
    private var fly: Float = 0, nap: Float = 0, rear: Float = 0, paw: Float = 0, glad: Float = 0, cape: Float = 0, blink: Float = 2
    private var side: Float = 0, bank: Float = 0, pitch: Float = 0, slope: Float = 0, nod: Float = 0, call: Float = 0, ground: Float?
    private var squash: Float = 0, squashing: Float = 0, dip: Float = 0, dipping: Float = 0, heat: Float = 0, breath: Float = 0
    private var look = V2.zero, glance = V2.zero, glanceIn: Float = 1, lastYaw: Float?
    private var tail = [V2](repeating: .zero, count: 6), sway = [V2](repeating: .zero, count: 6)
    private var roll: Float = 0, wrap: Float = 1, droop = [Float](repeating: 0, count: 6)   // at rest: across a slope, the side the tail lies on, and how it bends over an edge
    private var ears = V2.zero, listen = V2.zero, listenIn: Float = 1

    var sitting: Bool { sit > 0.9 }
    /// World position of a sole after the leg solver has finished.
    /// - Parameter index: Leg in the same order as the gait cycle.
    /// - Returns: Contact point, or nil for an invalid leg.
    func sole(at index: Int) -> V3? {
        guard legs.indices.contains(index), let bone = legs[index].bones.last else { return nil }
        return body.point(skin[bone].point(Self.rest[bone] + legs[index].paw))
    }

    var trail: Float { tail[2].y }                        // how far the tail swings aside
    var capeOpen: Float = 0                               // the loose end of the kerchief goes into the cape (Cape)
    mutating func meow() { call = 1.4 }

    /// Advances the skeleton, ear attention and eyelids.
    /// - Parameters:
    ///   - dt: Elapsed seconds.
    ///   - cat: Movement and ground contact for this frame.
    ///   - act: Current voluntary actions.
    ///   - gaze: World point of interest, when present.
    mutating func update(_ dt: Float, _ cat: some Mover, act: Act = Act(), gaze: V3? = nil) {
        time += dt
        steps.removeAll(keepingCapacity: true)
        let speed = cat.state == .climb ? 0 : cat.speed, flying = cat.state == .air, up = cat.state == .climb
        let busy = act.scratch || act.nap || act.paw > 0
        still = cat.sits ? 9 : speed < 0.1 && cat.state == .ground && !busy ? still + dt : 0
        for e in cat.events { if case .land(let v) = e { squashing -= min(1.4, v * 0.2); dipping -= min(1.7, v * 0.24); for i in 1..<6 { sway[i].x -= 2 + Float(i) * 0.7 } } }

        func toward(_ x: inout Float, _ to: Float, _ rate: Float) { x += (to - x) * ease(rate, dt) }
        let haste = speed * cat.haste
        toward(&walk, clamp(speed / 0.6), 12); toward(&run, clamp(haste / Walker.run), 10); toward(&gallop, clamp((haste - 1.7) / 1.8), 7)
        toward(&air, flying ? 1 : 0, flying ? 16 : 20); toward(&climb, up || act.scratch ? 1 : 0, act.scratch ? 7 : 14); toward(&sit, still > 3.5 && !act.loaf && !act.stretch ? 1 : 0, still > 8.9 ? 6 : still > 3.5 ? 3 : 7)
        toward(&wash, act.wash ? 1 : 0, act.wash ? 4 : 9); toward(&loaf, act.loaf ? 1 : 0, act.loaf ? 2.6 : 9); toward(&stretch, act.stretch ? 1 : 0, act.stretch ? 3.2 : 9); washed = act.wash ? washed + dt : 0
        toward(&fly, flying && cat.gliding ? 1 : 0, flying ? 6 : 14); toward(&nap, act.nap ? 1 : 0, 2.6); toward(&rear, act.scratch ? 1 : 0, 7); toward(&paw, act.paw, 18); toward(&glad, act.glad ? 1 - clamp(run * 1.6) : 0, 3)
        toward(&heat, run, run > heat ? 0.25 : 0.12); breath += dt * (1.7 + run * 4 + heat * 7)
        squashing += (-squash * 210 - squashing * 17) * dt; squash = clamp(squash + squashing * dt, -0.3, 0.3)
        // the legs give: they bend before a jump, and take up the landing
        dipping += ((cat.crouch == nil ? 0 : -0.075) - dip) * 420 * dt - dipping * 26 * dt
        dip = flying ? dip * (1 - ease(20, dt)) : clamp(dip + dipping * dt, -0.1, 0.012)
        if flying { dipping = 0 }
        let turned = lastYaw.map { turn(from: $0, to: cat.yaw) / max(dt, 0.004) } ?? 0
        lastYaw = cat.yaw

        // One round of the four legs. A paw is on the ground for `down` of it, and in that time the body passes over it by `reach`: so nothing slides.
        let down = lerp(lerp(0.62, 0.46, clamp((haste - 0.8) / 1.6)), 0.3, gallop), reach = lerp(0.27, 0.42, clamp(speed / 3.5)) * (kitten ? 0.52 : 1)
        round += dt * (speed > 0.05 ? max(0.6, down * speed / reach) : 0)
        let m = (1 - air) * (1 - climb) * (1 - sit), swing = (walk * (1 - gallop) * 0.62 + gallop * 0.95) * m, fold = gallop * m
        func phase(_ start: Float) -> Float { // pi/2 to 3pi/2 is the time on the ground
            let t = (round + start).truncatingRemainder(dividingBy: 1)
            return t < down ? .pi / 2 + .pi * t / down : .pi * 1.5 + .pi * (t - down) / (1 - down)
        }
        let beat = phase(0)
        // it washes: licks the paw a few times, then wipes it over ear and cheek, and again
        let turnOf = washed.truncatingRemainder(dividingBy: 3.4), wipe = wash * smooth(1.7, 2, turnOf) * (1 - smooth(3.1, 3.4, turnOf)), lick = (wash - wipe) * sin(washed * 13), rub = wipe * sin((turnOf - 2) * 8.5)

        var local = [float4x4](repeating: matrix_identity_float4x4, count: 28)
        func bend(_ bone: Int, _ x: Float, _ y: Float = 0, _ z: Float = 0) { local[bone] = float4x4(turnX: x, y: y, z: z) }

        // back: a gallop folds and stretches it, a turn bends it to the side
        let arch = sin(beat) * 0.2 * fold, rise = flying ? clamp(cat.velocity.y / 4.5, -1, 1) : 0, crown = 1 - abs(rise)
        // a jump: the hind legs push off long, at the top everything is gathered under the body, then the front paws reach for the ground
        func flight(_ off: Float, _ top: Float, _ down: Float) -> Float { max(0, rise) * off + crown * top + max(0, -rise) * down }
        toward(&pitch, up ? 1.32 : act.stretch ? -0.62 : act.loaf ? 0.16 : act.scratch ? 1.12 : flying ? lerp(flight(lerp(0.6, 0.4, run), 0.08, -0.42), 0.1 + 0.05 * sin(time * 1.7), fly) : slope, 9)
        toward(&side, clamp(turned * 0.075, -0.42, 0.42) * (1 - sit), 7); toward(&side, 1.35, 9 * nap)
        let upright = sit * (1 - nap) * 0.2, sitUp = sit * 0.7 + upright // so steep that the rump rests on the ground
        bend(0, pitch + sitUp - arch * 0.55 - 0.05 * sit, -side * 0.45 - act.twist * 0.5, sin(beat) * 0.035 * walk * (1 - gallop))
        bend(1, arch + sit * 0.1 + stretch * 0.26 + air * lerp(flight(0.12, -0.2, 0.1), 0.08, fly), side * 0.55 + act.twist)
        bend(2, arch * 0.75 - sit * 0.17 + stretch * 0.1 - air * 0.06, side * 0.6 + act.twist * 0.7, -sin(beat) * 0.03 * walk * (1 - gallop))
        let chest = 1 + (0.012 + 0.018 * heat * (1 - run)) * sin(breath)
        local[2] = local[2] * float4x4(scale: [chest, chest, 1])

        // legs
        for leg in legs {
            let q = phase(lerp(leg.walk, leg.gallop, gallop)), c = sin(q), lift = max(0, cos(q)), out: Float = leg.left ? 1 : -1, pull = sin(time * 13 + (leg.left == leg.front ? 0 : .pi)), b = leg.bones
            if leg.front {
                let fl = lift * (walk * 0.75 * (1 - gallop) + gallop * 1.45) * m
                var u: Float = c * swing * 1.02 + 0.06 * m - fl * 0.12
                var f: Float = -fl * 0.95 + max(0, -c) * 0.1 * swing
                var p: Float = fl * -0.7 + c * 0.18 * swing
                // gliding, it flies like a hero: one paw stretched ahead, the other held to the chest
                let heroU: Float = leg.left ? 0.2 : 1.5, heroF: Float = leg.left ? -1.6 : -0.4, heroP: Float = leg.left ? -0.9 : -0.3
                u += air * lerp(flight(0.85, 1.05, 0.95), heroU, fly); f += air * lerp(flight(-1.0, -1.45, -0.2), heroF, fly); p += air * lerp(flight(-0.5, -0.6, 0.3), heroP, fly)
                u = lerp(u, 1.5 + 0.62 * pull, climb) - sit * 0.6 - upright; f = lerp(f, -0.35 - 0.5 * max(0, -pull), climb) + sit * 0.06; p = lerp(p, 0.35, climb) - sit * 0.06
                p -= up ? 0 : pitch * 0.25
                u = lerp(u, 1.25, nap); f = lerp(f, -2.1, nap); p = lerp(p, 1.1, nap)
                if leg.left { u = lerp(u, 1.35, paw); f = lerp(f, -0.5, paw); p = lerp(p, 0.5, paw) }
                var aside: Float = 0
                if leg.left { // the paw at the mouth, then over the ear
                    let high = wipe * 0.3 + rub * 0.22
                    u = lerp(u, 1.02 - upright + high + lick * 0.04, wash); f = lerp(f, 1.35 + high * 0.3, wash); p = lerp(p, -0.9, wash); aside = wash * -0.2
                }
                u = lerp(u, 1.3, stretch); f = lerp(f, 0.06, stretch); p = lerp(p, 0.1, stretch)
                u = lerp(u, -0.85, loaf); f = lerp(f, 1.95, loaf); p = lerp(p, 0.15, loaf)
                bend(b[0], u, 0, out * (0.02 + air * 0.05) + aside); bend(b[1], f); bend(b[2], p)
            } else {
                let fl = lift * (walk * 0.55 * (1 - gallop) + gallop * 1.15) * m
                var u: Float = c * swing * 0.98 - 0.02 * m + fl * 0.5
                var f: Float = -fl * 0.85 + c * 0.1 * swing
                var p: Float = fl * 0.75 - c * 0.15 * swing
                u += air * lerp(flight(-0.95, 0.55, 0.75), leg.left ? -1.15 : -1.3, fly); f += air * lerp(flight(0.45, -1.35, -0.75), 0.3, fly); p += air * lerp(flight(-0.6, 1.05, 0.6), -0.45, fly)
                u = lerp(u, 0.35 + 0.5 * pull, climb) + sit * 0.42 - upright; f = lerp(f, -0.5 - 0.25 * pull, climb) - sit * 1.62; p = lerp(p, 0.35, climb) + sit * 1.72
                var t: Float = -sit * 1.12 - 0.35 * max(0, -c) * swing + 0.2 * lift * swing
                u = lerp(lerp(u, -0.62, rear), 1.3, nap); f = lerp(lerp(f, -0.62, rear), -2.05, nap); p = lerp(lerp(p, 0.5, rear), 1.95, nap); t = lerp(lerp(t, -0.35, rear), -1.2, nap)
                u = lerp(u, 0.5 , stretch); f = lerp(f, 0, stretch); p = lerp(p, 0, stretch); t = lerp(t, 0, stretch)
                u = lerp(u, 1.05, loaf); f = lerp(f, -2.1, loaf); p = lerp(p, 1.9, loaf); t = lerp(t, -0.9, loaf)
                bend(b[0], u, -out * sit * 0.22, out * (sit * 0.13 + air * 0.05)); bend(b[1], f); bend(b[2], p); bend(b[3], t)
            }
        }

        // head: steady while the body works, looks where it goes, and around when there is time
        toward(&bank, clamp(turned * 0.05, -0.35, 0.35) * run, 8)
        glanceIn -= dt
        if glanceIn < 0 { glanceIn = .random(in: 0.8...3); glance = [.random(in: -0.9...0.9), .random(in: -0.15...0.35)] }
        var idle = (1 - clamp(speed * 2)) * (1 - wash) * (1 - stretch * 0.7), goal = glance
        if let gaze, nap < 0.1, wash < 0.1 { // towards what it has found, as far as a neck turns
            let d = gaze - cat.position, far = max(0.2, simd_length(V2(d.x, d.z)))
            goal = [clamp(turn(from: cat.yaw, to: atan2(-d.x, -d.z)), -1.1, 1.1), clamp(atan2(d.y - 0.1, far), -0.4, 0.6)]
            idle = 1 - 0.5 * run
        }
        call = max(0, call - dt)
        toward(&nod, flying ? (rise < 0 ? rise * 0.42 : rise * 0.16) : 0, 7)
        toward(&look.x, clamp(goal.x * idle + clamp(turned * 0.06, -0.5, 0.5), -1.1, 1.1), 5); toward(&look.y, goal.y * idle + nod, 6)
        let lean = pitch * (1 - climb * 0.45) + sitUp, open = smooth(0, 0.25, call) * 0.35
        bend(3, -lean * 0.42 - arch * 0.9 + look.y * 0.4 - run * 0.12 * m + sit * 0.12 + open - nap * 0.75 - wash * 0.35 + stretch * 0.3, look.x * 0.45 + nap * 0.5 + wash * 0.12)
        bend(4, -lean * 0.4 - arch * 0.55 + look.y * 0.6 + run * 0.14 * m - sit * 0.02 + open * 0.85 - nap * 0.25 - wash * 0.5 + lick * 0.07 - rub * 0.12, look.x * 0.6 + nap * 0.45 + wash * 0.15, -bank * 0.4 + wipe * 0.3 + rub * 0.12)
        listen *= exp(-5 * dt)
        listenIn -= dt
        if listenIn < 0 { listenIn = .random(in: 0.5...2.3); if Bool.random() { listen.x = .random(in: -0.55...0.55) } else { listen.y = .random(in: -0.55...0.55) } }
        // The nearer ear leads the head, then settles as the gaze catches up.
        let interest = clamp(goal.x * idle - look.x, -0.55, 0.55) * (1 - wash)
        let lead = interest > 0 ? V2(1, 0.35) : V2(0.35, 1)
        let alert = (1 - run * 0.7) * (1 - air) * (1 - nap)
        ears += ((listen + lead * interest) * alert - ears) * ease(16, dt)
        let flat = 0.28 * run + 0.35 * air
        bend(25, -flat, -0.1 * flat + ears.x, -0.12 * flat); bend(26, -flat, 0.1 * flat + ears.y, 0.12 * flat)

        // tail: each joint follows the one before it, with weight and wind. A wall behind lifts it
        // up over the back and curls it to the side where there is air, instead of through the wall
        let behindCat = V3(sin(cat.yaw), 0, cos(cat.yaw)), aside = V3(cos(cat.yaw), 0, -sin(cat.yaw))
        let tailAt = cat.position + behindCat * 0.4 + [0, 0.17, 0]
        let walled = cat.state == .ground && !cat.clear(tailAt)
        let curl: Float = walled ? (cat.clear(tailAt + aside * 0.28) ? 0.5 : cat.clear(tailAt - aside * 0.28) ? -0.5 : 0) : 0
        let small: Float = kitten ? 0.5 : 1, resting = max(sit, loaf, nap)
        if still > 0, resting < 0.1 { // before it sits: to which side its tail has room
            func spots(_ side: Float) -> [V3] { [V2(0.12, 0.26), V2(0.2, 0.18)].map { cat.position + (aside * $0.x * side + behindCat * $0.y + [0, 0.05, 0]) * small } }
            func room(_ side: Float) -> Bool { spots(side).allSatisfy { cat.clear($0) } }
            func ground(_ side: Float) -> Bool { spots(side).allSatisfy { abs(cat.floor([$0.x, $0.z], below: $0.y + 0.1) - cat.position.y) < 0.1 } }
            wrap = room(1) && ground(1) ? 1 : room(-1) && ground(-1) ? -1 : room(1) ? 1 : room(-1) ? -1 : 0
        }
        var before = clamp(-turned * 0.075, -0.5, 0.5)
        let wind = sin(time * 2.3) * 0.06 + sin(time * 5.1) * 0.03
        for i in 0..<6 {
            let k = Float(i), stand = CatPose.standing[i], fast = CatPose.running[i], soar = lerp(CatPose.flying[i] - rise * 0.16, CatPose.gliding[i] + sin(time * 3.4 - k * 0.8) * 0.06, fly), sat = CatPose.seated[i]
            let slow = sin(time * 1.5 + k * 0.75) * 0.13 * (1 - run * 0.55), quick = sin(beat * 0.5 - k * 0.6) * 0.1 * run
            let y = slow + quick + before + wind * 0.4 + curl * (0.35 + 0.13 * k), wave = sin(beat - k * 0.55) * 0.11 * fold
            var x = lerp(stand * (0.65 + 0.12 * sin(time * 0.8)), fast + wave, run)
            x = lerp(lerp(lerp(x, soar, air), sat, sit * 0.9), 0.15, climb)
            x = lerp(lerp(x, CatPose.happy[i], glad * (1 - air) * (1 - sit)), CatPose.asleep[i], nap)
            x = lerp(lerp(x, CatPose.lying[i], loaf), CatPose.standing[i] - 0.1, stretch)
            if walled { x = lerp(x, -1.02 + k * 0.1, 0.8) }
            let stiff = V2(14 - k * 0.9, 13 - k * 1.1), damp = V2(0.5, 0.42)
            let pull = (V2(x, y) - tail[i]) * stiff * stiff, drag = damp * stiff * sway[i] * 2
            sway[i] += (pull - drag) * dt
            tail[i] = simd_clamp(tail[i] + sway[i] * dt, V2(-1.4, -0.9), V2(1.1, 0.9))
            before = tail[i].y * 0.55
            bend(19 + i, tail[i].x - (i == 0 ? upright : 0), tail[i].y + (sit * 0.45 + loaf * (i > 1 ? 0.4 : 0.1)) * wrap)
        }

        // the kerchief on its back, which opens in the air. A blink now and then
        toward(&cape, -(clamp(speed / 5) * 0.42 + air * (cat.velocity.y < 0 ? 0.75 : 0.12)), 8)
        bend(27, cape + sit * 0.5 + loaf * 0.35 + (walled ? 0.55 : 0) + sin(time * 13) * 0.08 * run + sin(time * 2.6) * 0.03, 0, sin(time * 9) * 0.06 * run) // the kerchief folds up off a wall
        if capeOpen > 0 { local[27] = local[27] * float4x4(scale: V3(repeating: max(0.01, 1 - capeOpen * 1.6))) }
        blink -= dt
        if blink < 0 { blink = .random(in: 1.6...5.6) }
        let closure = (1 - smooth(0.14, 0.21, blink)) * smooth(0, 0.12, blink)
        lid = min(1 - 0.85 * nap - 0.45 * loaf - 0.6 * wash - 0.8 * act.doze, 1 - 0.9 * closure)
        if kitten { // a large head on a small body
            local[4] = local[4] * float4x4(scale: [1.3, 1.3, 1.3])
            for i in 25...26 { local[i] = local[i] * float4x4(scale: [0.88, 0.88, 0.88]) }
            for i in 19...24 { local[i] = local[i] * float4x4(scale: V3(repeating: i == 19 ? 0.8 : 0.97)) }
        }

        // from the joints to the world
        var world = [float4x4](repeating: matrix_identity_float4x4, count: 28)
        for i in 0..<28 {
            let p = CatPose.parents[i], hang = CatPose.rest[i] - (p < 0 ? .zero : CatPose.rest[p])
            let own = float4x4(move: hang) * local[i]
            world[i] = p < 0 ? own : world[p] * own
        }
        let s = CatPose.decimetre * (kitten ? V3(0.52, 0.5, 0.46) : V3(1, 1, 1))
        let frame = float4x4(simd_quatf(angle: cat.yaw, axis: [0, 1, 0]) * simd_quatf(angle: bank + roll + 0.3 * nap + cat.swing, axis: [0, 0, 1]), at: cat.position) * float4x4(scale: [s.x, s.y * (1 + squash * 0.8), s.z])
        let soles = legs.map { frame.point(world[$0.bones.last!].point($0.paw)) }

        // how the top lies ahead of it, behind and to the sides: at rest a slope carries the whole body
        func under(_ p: V2) -> Float { let y = cat.floor(p, below: cat.position.y + 0.12); return abs(y - cat.position.y) < 0.12 ? y : cat.position.y }
        func steep(_ way: V3) -> Float { let at = V2(cat.position.x, cat.position.z), d = V2(way.x, way.z) * 0.1; return atan2(under(at + d) - under(at - d), 0.2) }
        toward(&roll, resting > 0.01 ? steep(aside) * resting : 0, 8)

        // the lowest paw touches the ground
        let lowest = soles.map { $0.y - (sit > 0.01 ? lerp(cat.position.y, under([$0.x, $0.z]), sit) : cat.position.y) }.min()!, want = flying || up ? 0 : lerp(-lowest, -1.5 * s.y, loaf) + fold * max(0, sin(beat + 1.1)) * 0.02
        let height = lerp(ground ?? want, want, ease(flying || up ? 12 : 26, dt))
        ground = height
        let lie = height - nap * 0.62 * s.y /* it lies down, on a cushion of 7 cm */ + dip * (kitten ? 0.5 : 1)
        body = float4x4(move: up ? [sin(cat.yaw) * 0.02, height, cos(cat.yaw) * 0.02] : [0, lie, 0]) * frame

        // paws: set down on what is there, a step or a slope, and held
        let footing = cat.state == .ground && sit < 0.4 && loaf < 0.05 && stretch < 0.05 && nap < 0.05 && rear < 0.05 && paw < 0.02, back = body.inverse
        var ahead: Float = 0, behind: Float = 0
        for i in legs.indices {
            var leg = legs[i]
            let sole = soles[i] + V3(0, lie, 0), flat = V2(sole.x, sole.z), q = phase(lerp(leg.walk, leg.gallop, gallop)), standing = speed < 0.12 || cos(q) < -0.05
            let floor = cat.floor(flat, below: cat.position.y + Walker.step), level = abs(floor - cat.position.y) < 0.3 ? floor : cat.position.y
            if leg.front { ahead += level / 2 } else { behind += level / 2 }
            let hold = footing && standing
            if hold && !leg.down { if speed > 0.2 { steps.append([sole.x, level, sole.z]) }; leg.planted = [sole.x, level, sole.z] }
            leg.down = hold
            leg.give += ((hold ? 1 : 0) - leg.give) * ease(hold ? 30 : 16, dt)
            if let p = leg.planted, simd_length(V2(p.x, p.z) - flat) > 0.13 { leg.planted = hold ? [lerp(p.x, sole.x, 0.35), level, lerp(p.z, sole.z, 0.35)] : nil } // too far to hold: it gives way
            var goal = sole
            if let p = leg.planted { goal = simd_mix(sole, p, V3(repeating: leg.give)) }
            let laid = max(stretch, leg.front ? loaf : 0, leg.front && leg.left ? sit * (1 - max(wash, paw)) : sit) // sitting, lying and stretching, the paws are laid on the ground
            if laid > 0.05 { goal.y = lerp(goal.y, level, laid) }
            if footing { goal.y = max(goal.y, level) } // and a lifted paw does not pass through a step
            let shift = back.point(goal) - back.point(sole)
            if simd_length(shift) > 1e-4 { CatPose.reach(&world, leg.bones, by: shift) }
            legs[i] = leg
        }
        let tilt = footing ? clamp(atan2(ahead - behind, 0.19), -0.5, 0.5) : resting > 0.01 && cat.state == .ground ? -steep(behindCat) : 0
        slope += (tilt - slope) * ease(8, dt)

        // at rest the tail lies on what is there, and hangs where that ends
        for i in 0..<6 {
            let bone = 19 + i, a = body.point(world[bone].place), b = body.point(world[bone].point([0, 0, 0.44])), flat = simd_length(V2(b.x - a.x, b.z - a.z)), long = simd_length(b - a)
            var bent: Float = 0
            if resting > 0.05, !walled, cat.state == .ground {
                let drop = cat.floor([b.x, b.z], below: max(cat.position.y, b.y) + 0.12) + 0.13 * s.y - a.y
                bent = clamp(asin(clamp(drop / long, -0.98, 0.7)) - atan2(b.y - a.y, flat), -0.9, 0.9) * resting
            }
            droop[i] += (bent - droop[i]) * ease(10, dt)
            if abs(droop[i]) > 1e-3, flat > 1e-4 { // about the level line across it
                let across = body.transpose * SIMD4<Float>(a.z - b.z, 0, b.x - a.x, 0), about = world[bone].place
                let turn = float4x4(move: about) * float4x4(simd_quatf(angle: droop[i], axis: simd_normalize(V3(across.x, across.y, across.z)))) * float4x4(move: -about)
                for k in bone...24 { world[k] = turn * world[k] }
            }
        }

        for i in 0..<28 { skin[i] = world[i] * float4x4(move: -CatPose.rest[i]) }
        if cat.size != 1 { body = float4x4(scale: V3(repeating: cat.size)) * body; for i in steps.indices { steps[i] *= cat.size } }
    }

    /// Moves the lower end of a leg by `shift`: the first two bones turn like an arm that reaches, the rest goes along.
    private static func reach(_ world: inout [float4x4], _ bones: [Int], by shift: V3) {
        let a = world[bones[0]].place, b = world[bones[1]].place, c = world[bones[2]].place
        let upper = simd_length(b - a), lower = simd_length(c - b), way = c + shift - a, far = clamp(simd_length(way), abs(upper - lower) * 1.05 + 0.02, (upper + lower) * 0.998)
        let line = simd_normalize(way), along = (upper * upper - lower * lower + far * far) / (2 * far), out = sqrt(max(0, upper * upper - along * along))
        var elbow = b - a - line * simd_dot(b - a, line)
        elbow = simd_length(elbow) > 1e-4 ? simd_normalize(elbow) : simd_normalize(simd_cross([1, 0, 0], line))
        let knee = a + line * along + elbow * out, end = a + line * far
        func swing(_ m: float4x4, _ from: V3, _ to: V3, at p: V3) -> float4x4 {
            var r = float4x4(simd_quatf(from: simd_normalize(from), to: simd_normalize(to))) * float4x4(columns: (m.columns.0, m.columns.1, m.columns.2, [0, 0, 0, 1]))
            r.columns.3 = [p.x, p.y, p.z, 1]
            return r
        }
        world[bones[0]] = swing(world[bones[0]], b - a, knee - a, at: a)
        world[bones[1]] = swing(world[bones[1]], c - b, end - knee, at: knee)
        for i in bones.dropFirst(2) { let p = world[i].place + end - c; world[i].columns.3 = [p.x, p.y, p.z, 1] }
    }
}
