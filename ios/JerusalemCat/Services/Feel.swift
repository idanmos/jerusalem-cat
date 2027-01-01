import CoreHaptics
import Foundation
import RealityKit

/// Sound and touch. Paws are heard where they come down, birds where the trees are, and a cat that sits purrs in the hand.
@MainActor
final class Feel {
    private let source = Entity(), air = Entity()
    private var others: [Entity] = [], turn = 0, streak = 0, quiet: Date = .distantPast
    private var sounds: [String: AudioFileResource] = [:]
    private var playing: [AudioPlaybackController] = []   // retained while they sound; a dropped controller kills its asset mid-load
    private static var loaded: [String: AudioFileResource]?   // loaded once ever: registering the same name twice invalidates the first
    private var engine: CHHapticEngine?
    /// Stop tactile feedback immediately without interrupting the audio loop.
    var vibration = false {
        didSet {
            if !vibration { try? purr?.stop(atTime: CHHapticTimeImmediate); purr = nil }
        }
    }
    private var purr: CHHapticAdvancedPatternPlayer?
    var controller: () -> CHHapticEngine? = { nil }             // felt in what the player holds
    private var hum: AudioPlaybackController?
    private var purring = false, begun = false
    private weak var listener: Entity?
    private var birdsPending = false
    private var ready: Bool {
        guard let listener, listener.isActive, air.isActive, let scene = listener.scene else { return false }
        return air.scene === scene
    }
    private weak var root: Entity?
    private var singers: [Entity] = []
    private var size: Float = 1, ears = V3.zero                 // on a course all is larger than life and further away: sounds are brought as much closer to the ear

    /// Birds sing from the trees of a place that is about as large as life. On a course they are in the wind.
    func birds(at trees: [V3]) {
        for singer in singers { singer.stopAllAudio(); singer.isEnabled = false; root?.removeChild(singer) }   // stopped before they leave the scene
        sungQuarter = -1
        birdsPending = !trees.isEmpty
        singers = trees.enumerated().map { i, tree in
            let bird = Entity()
            bird.position = tree
            bird.components.set(SpatialAudioComponent(gain: -4 - Double(i) * 3))
            root?.addChild(bird)
            return bird
        }
    }

    /// The dawn chorus, a day of song, a dusk fade, and silence at night: the
    /// singers' gain by the hour, in decibels over their own base gain.
    static func songGain(hour: Float) -> Double {
        switch hour { case 5..<8: 4; case 8..<17: 0; case 17..<20: -6; case 20..<22: -18; default: -60 }
    }
    private var sungQuarter = -1
    func sing(hour: Float) {
        let quarter = Int(hour * 4) % 96
        guard quarter != sungQuarter else { return }
        sungQuarter = quarter
        for (i, singer) in singers.enumerated() {
            singer.components[SpatialAudioComponent.self]?.gain = -4 - Double(i) * 3 + Feel.songGain(hour: hour)
        }
    }

    private(set) var problems: [String] = []

    init(world: Entity) async {
        root = world
        let once = ["step1", "step2", "step3", "land", "claws", "meow", "mew", "scratch", "push", "crash", "bell1", "bell2", "bell3", "bell4", "bell5", "chord", "cape", "shoe", "hooves"]
        // one after the other: the children of a task group brought the app down here on an iPhone, as they ended (completeFuture, "Pure virtual function called", Dec 30)
        if let loaded = Feel.loaded { sounds = loaded } else {
            for name in once + ["purr", "birds", "wind", "music"] {
                do { sounds[name] = try await AudioFileResource(contentsOf: Files.url(name, ["birds", "wind", "music"].contains(name) ? "mp3" : "wav"), withName: name, configuration: .init(shouldLoop: !once.contains(name))) }
                catch { problems.append("\(name): \(error)") }
            }
            Feel.loaded = sounds
        }
        source.components.set(SpatialAudioComponent(gain: -6))
        world.addChild(source)
        // voices that come from other places than the hero: kittens, cats, bells, a pot that breaks
        for _ in 0..<6 { let e = Entity(); e.components.set(SpatialAudioComponent(gain: -4)); world.addChild(e); others.append(e) }
        // the song and the wind are everywhere
        air.components.set(ChannelAudioComponent(gain: 0))
        world.addChild(air)
        if CHHapticEngine.capabilitiesForHardware().supportsHaptics {
            engine = try? CHHapticEngine()
            engine?.isAutoShutdownEnabled = true
            engine?.resetHandler = { [weak self] in Task { @MainActor in try? await self?.engine?.start(); self?.purr = nil } }
            try? await engine?.start()
        }
    }

    /// Wait one scene update after binding. Inactive frames never consume startup.
    func begin(listener eye: Entity) {
        guard !begun || birdsPending else { return }
        if listener !== eye { listener = eye; return }
        guard ready else { return }
        if !begun {
            if let song = sounds["music"] { let voice = air.playAudio(song); voice.gain = -21; keep(voice) }
            if let wind = sounds["wind"] { let voice = air.playAudio(wind); voice.gain = -26; keep(voice) }
            begun = true
        }
        if birdsPending, singers.allSatisfy({ $0.isActive && $0.scene === eye.scene }) {
            birdsPending = false
            if let song = sounds["birds"] {
                for (i, bird) in singers.enumerated() {
                    let voice = bird.playAudio(song)
                    voice.seek(to: .seconds(i * 7))
                    keep(voice)
                }
            }
        }
    }

    func update(_ cat: some Mover, _ pose: CatPose, purring content: Bool, eye: V3 = .zero) {
        (size, ears) = (cat.size, eye)
        source.position = near(cat.position * cat.size)
        for event in cat.events {
            switch event {
            case .jump: tap(0.35, 0.5)
            case .land(let v): play("land", -14 + Double(min(v, 6)) * 2); tap(min(1, 0.25 + v * 0.12), 0.25)
            case .climb: play("claws", -8); tap(0.5, 0.9)
            case .top: tap(0.4, 0.6)
            case .glide: play("cape", -10); tap(0.3, 0.2)
            }
        }
        for _ in pose.steps { play("step\(Int.random(in: 1...3))", -26 + Double(cat.speed * cat.haste) * 3); if cat.speed * cat.haste > 2.5 { tap(0.12, 0.35) } }
        if content != purring { content ? startPurr() : stopPurr() }
    }
    private func near(_ p: V3) -> V3 { size == 1 ? p : ears + (p - ears) / size }

    /// What happened on a course
    func hear(_ e: Runner.Event, _ cat: Runner) {
        switch e {
        case .jump(let n): if n > 1 { play("bell\(n)", -14) }
        case .bounce: play("push", -4); play("cape", -8); tap(0.8, 0.2)
        case .line: play("cape", -6); play("claws", -14); tap(0.6, 0.4)
        case .fling: play("cape", -5); play("bell4", -10); tap(0.4, 0.4)
        case .ring, .boost, .wind: play("cape", -4); play("bell5", -10)
        case .clink(let v): play("push", -12 + min(8, v)); tap(0.4, 0.8)
        case .train: play("bell4", -6); tap(0.5, 0.3)
        case .stone: play("bell\(Int.random(in: 1...5))", -12); tap(0.3, 0.6)
        case .fall, .splash: play("mew", -4); play("cape", -4); tap(1, 0.1)
        default: break
        }
    }
    func hear(_ n: Score.News, _ cat: Runner) {
        let p = V3(SIMD3<Float>(cat.p))
        switch n {
        case .pom(let o, let chain): play("bell\(min(5, chain + 1))", -10, at: V3(SIMD3<Float>(o.at))); tap(0.3, 0.7)
        case .lantern(let o): play("bell3", -7, at: V3(SIMD3<Float>(o.at))); play("bell5", -9, at: p); tap(0.5, 0.5)
        case .kitten(let o, _): play("chord", -6, at: p); play("mew", -1, at: V3(SIMD3<Float>(o.at))); beatTwice()
        case .golden, .heart: play("chord", -4, at: p); beatTwice()
        case .basket: play("chord", -6, at: p); beatTwice()
        case .streak(let worth): play("bell\(worth + 2)", -5, at: p)
        case .leap: play("bell5", -9, at: p)
        case .bump: play("push", -5); tap(0.7, 0.3)
        case .heartLost: play("mew", -4); tap(1, 0.1)
        case .streakLost: play("push", -9); tap(0.4, 0.4)
        }
    }
    func mew(_ p: D3, soft: Double) { play("mew", -3 - soft * 14, at: V3(SIMD3<Float>(p))) }
    func flutter(_ p: D3) { play("cape", -9, at: V3(SIMD3<Float>(p))) } // wings that start all at once
    func hooves(_ p: D3) { play("hooves", -8, at: V3(SIMD3<Float>(p))) }
    func arrive(_ p: D3) { play("chord", -2, at: V3(SIMD3<Float>(p))); beatTwice(); Task { try? await Task.sleep(for: .seconds(0.9)); meow() } }
    func sad() { play("meow", -8); tap(0.8, 0.1) }

    func hear(_ event: Life.Event) {
        switch event {
        case .pom(let p): // one after the other they climb the scale
            streak = Date().timeIntervalSince(quiet) < 2.5 ? min(5, streak + 1) : 1
            quiet = Date()
            play("bell\(streak)", -9, at: p); tap(0.35, 0.7)
        case .kitten(let p): play("chord", -8, at: p); play("mew", -3, at: p); beatTwice()
        case .golden(let p): play("chord", -4, at: p); beatTwice()
        case .call(let p, let kitten): play(kitten ? "mew" : "meow", kitten ? 0 : -4, at: p)
        case .foot(let p): play("shoe", -14, at: p)
        case .hit(let hit): play("push", (hit.kind == .football ? -8 : -20) + Double(min(6, hit.speed * 2)), at: hit.at); if hit.kind == .football { tap(min(0.6, hit.speed * 0.15), 0.2) }
        case .knock(let k): // clay clinks, wood thuds, plastic rattles, metal rings; a break is a crash
            if k.broke { play("crash", -3, at: k.at); tap(0.8, 0.4) }
            else { play(k.material == .wood ? "push" : k.material == .metal ? "bell5" : "claws", -16 + Double(min(9, k.speed * 3)), at: k.at) }
        case .antic(.scratch): play("scratch", -6); tap(0.45, 0.85)
        case .antic(.push): play("push", -6); tap(0.3, 0.3)
        case .antic(.crash(let p)): play("crash", -2, at: p); tap(0.9, 0.6)
        case .antic(.prize): play("bell5", -10)
        case .antic(.purr): break // the purr goes on by itself
        }
    }
    private func beatTwice() { tap(0.6, 0.4); Task { try? await Task.sleep(for: .seconds(0.14)); tap(0.9, 0.5) } }
    /// A sound that comes from a place in the world.
    /// A controller lives as long as its sound; finished ones are let go.
    private func keep(_ voice: AudioPlaybackController) {
        playing.removeAll { !$0.isPlaying }
        if playing.count > 24 { playing.removeFirst(playing.count - 24) }
        playing.append(voice)
    }

    private func play(_ name: String, _ gain: Double, at p: V3) {
        guard begun, ready, let sound = sounds[name] else { return }
        turn = (turn + 1) % others.count
        others[turn].position = near(p)
        let voice = others[turn].playAudio(sound); voice.gain = min(0, gain); keep(voice)
    }

    func meow() { play("meow", -6); tap(0.3, 0.2) }
    /// a tile set into a wall: clay on clay
    func stamp() { play("push", -12); tap(0.5, 0.4) }
    func rest() { stopPurr() }

    private func play(_ name: String, _ gain: Double) {
        guard begun, ready, let sound = sounds[name] else { return }
        let voice = source.playAudio(sound); voice.gain = min(0, gain); keep(voice)
    }

    private func tap(_ strength: Float, _ sharp: Float) {
        guard vibration, let engine = controller() ?? engine, let pattern = try? CHHapticPattern(events: [beat(strength, sharp, at: 0)], parameters: []) else { return }
        try? engine.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
    }

    private func beat(_ strength: Float, _ sharp: Float, at time: Double) -> CHHapticEvent {
        let feel = [CHHapticEventParameter(parameterID: .hapticIntensity, value: strength), CHHapticEventParameter(parameterID: .hapticSharpness, value: sharp)]
        return CHHapticEvent(eventType: .hapticTransient, parameters: feel, relativeTime: time)
    }

    // a purr: 25 beats a second that swell with the breath
    private func startPurr() {
        guard begun, ready else { return }
        purring = true
        if let sound = sounds["purr"] { hum = source.playAudio(sound); hum?.gain = -10 }
        guard vibration, let engine else { return }
        let beats = (0..<75).map { i -> CHHapticEvent in
            let breath: Float = abs(sin(Float(i) / 75 * 2 * .pi))
            return beat(0.16 + 0.12 * breath, 0.1, at: Double(i) / 25)
        }
        guard let pattern = try? CHHapticPattern(events: beats, parameters: []) else { return }
        purr = try? engine.makeAdvancedPlayer(with: pattern)
        purr?.loopEnabled = true
        try? purr?.start(atTime: CHHapticTimeImmediate)
    }

    private func stopPurr() {
        purring = false
        hum?.stop(); hum = nil
        try? purr?.stop(atTime: CHHapticTimeImmediate); purr = nil
    }
}
