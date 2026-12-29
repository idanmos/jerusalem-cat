import CoreHaptics
import Foundation
import RealityKit

/// Sound and touch. Paws are heard where they come down, birds where the trees are, and a cat that sits purrs in the hand.
@MainActor
final class Feel {
    private let source = Entity(), air = Entity()
    private var others: [Entity] = [], turn = 0, streak = 0, quiet: Date = .distantPast
    private var sounds: [String: AudioFileResource] = [:]
    private var engine: CHHapticEngine?
    private var purr: CHHapticAdvancedPatternPlayer?
    private var hum: AudioPlaybackController?
    private var purring = false

    init(world: Entity, problems: inout [String]) async {
        let once = ["step1", "step2", "step3", "land", "claws", "meow", "mew", "scratch", "push", "crash", "bell1", "bell2", "bell3", "bell4", "bell5", "chord", "cape", "shoe"]
        for name in once + ["purr", "birds", "wind", "music"] {
            let loop = !once.contains(name)
            do { sounds[name] = try await AudioFileResource(contentsOf: Files.url(name, ["birds", "wind", "music"].contains(name) ? "mp3" : "wav"), withName: name, configuration: .init(shouldLoop: loop)) }
            catch { problems.append("\(name): \(error)") }
        }
        source.components.set(SpatialAudioComponent(gain: -6))
        world.addChild(source)
        // voices that come from other places than the hero: kittens, cats, bells, a pot that breaks
        for _ in 0..<6 { let e = Entity(); e.components.set(SpatialAudioComponent(gain: -4)); world.addChild(e); others.append(e) }
        // the song and the wind are everywhere
        air.components.set(ChannelAudioComponent(gain: 0))
        world.addChild(air)
        if let song = sounds["music"] { air.playAudio(song).gain = -21 }
        if let wind = sounds["wind"] { air.playAudio(wind).gain = -26 }
        for (i, tree) in ([[4, 5, -36], [16, 5, -58], [-34, 6, -44]] as [V3]).enumerated() {
            let bird = Entity()
            bird.position = tree
            bird.components.set(SpatialAudioComponent(gain: -4 - Double(i) * 3))
            world.addChild(bird)
            if let song = sounds["birds"] { bird.playAudio(song).seek(to: .seconds(i * 7)) }
        }
        if CHHapticEngine.capabilitiesForHardware().supportsHaptics {
            engine = try? CHHapticEngine()
            engine?.isAutoShutdownEnabled = true
            engine?.resetHandler = { [weak self] in Task { @MainActor in try? await self?.engine?.start(); self?.purr = nil } }
            try? await engine?.start()
        }
    }

    func update(_ cat: Walker, _ pose: CatPose, _ events: [Life.Event], napping: Bool) {
        source.position = cat.position
        for event in cat.events {
            switch event {
            case .jump: tap(0.35, 0.5)
            case .land(let v): play("land", -14 + Double(min(v, 6)) * 2); tap(min(1, 0.25 + v * 0.12), 0.25)
            case .climb: play("claws", -8); tap(0.5, 0.9)
            case .top: tap(0.4, 0.6)
            case .glide: play("cape", -10); tap(0.3, 0.2)
            }
        }
        for _ in pose.steps { play("step\(Int.random(in: 1...3))", -26 + Double(cat.speed) * 3); if cat.speed > 2.5 { tap(0.12, 0.35) } }
        let content = pose.sitting || napping
        if content != purring { content ? startPurr() : stopPurr() }
        for event in events { hear(event) }
    }

    private func hear(_ event: Life.Event) {
        switch event {
        case .pom(let p): // one after the other they climb the scale
            streak = Date().timeIntervalSince(quiet) < 2.5 ? min(5, streak + 1) : 1
            quiet = Date()
            play("bell\(streak)", -9, at: p); tap(0.35, 0.7)
        case .kitten(let p): play("chord", -8, at: p); play("mew", -3, at: p); beatTwice()
        case .golden(let p): play("chord", -4, at: p); beatTwice()
        case .call(let p, let kitten): play(kitten ? "mew" : "meow", kitten ? 0 : -4, at: p)
        case .foot(let p): play("shoe", -14, at: p)
        case .antic(.scratch): play("scratch", -6); tap(0.45, 0.85)
        case .antic(.push): play("push", -6); tap(0.3, 0.3)
        case .antic(.crash(let p)): play("crash", -2, at: p); tap(0.9, 0.6)
        case .antic(.prize): play("bell5", -10)
        case .antic(.purr): break // the purr goes on by itself
        }
    }
    private func beatTwice() { tap(0.6, 0.4); Task { try? await Task.sleep(for: .seconds(0.14)); tap(0.9, 0.5) } }
    /// A sound that comes from a place in the world.
    private func play(_ name: String, _ gain: Double, at p: V3) {
        guard let sound = sounds[name] else { return }
        turn = (turn + 1) % others.count
        others[turn].position = p
        others[turn].playAudio(sound).gain = min(0, gain)
    }

    func meow() { play("meow", -6); tap(0.3, 0.2) }
    func rest() { stopPurr() }

    private func play(_ name: String, _ gain: Double) {
        guard let sound = sounds[name] else { return }
        source.playAudio(sound).gain = min(0, gain)
    }

    private func tap(_ strength: Float, _ sharp: Float) {
        guard let engine, let pattern = try? CHHapticPattern(events: [beat(strength, sharp, at: 0)], parameters: []) else { return }
        try? engine.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
    }

    private func beat(_ strength: Float, _ sharp: Float, at time: Double) -> CHHapticEvent {
        let feel = [CHHapticEventParameter(parameterID: .hapticIntensity, value: strength), CHHapticEventParameter(parameterID: .hapticSharpness, value: sharp)]
        return CHHapticEvent(eventType: .hapticTransient, parameters: feel, relativeTime: time)
    }

    // a purr: 25 beats a second that swell with the breath
    private func startPurr() {
        purring = true
        if let sound = sounds["purr"] { hum = source.playAudio(sound); hum?.gain = -10 }
        guard let engine else { return }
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
