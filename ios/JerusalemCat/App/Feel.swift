import CoreHaptics
import Foundation
import RealityKit

/// Sound and touch. Paws are heard where they come down, birds where the trees are, and a cat that sits purrs in the hand.
@MainActor
final class Feel {
    private let source = Entity()
    private var sounds: [String: AudioFileResource] = [:]
    private var engine: CHHapticEngine?
    private var purr: CHHapticAdvancedPatternPlayer?
    private var hum: AudioPlaybackController?
    private var purring = false

    init(world: Entity, problems: inout [String]) async {
        for name in ["step1", "step2", "step3", "land", "claws", "meow", "purr", "birds"] {
            let loop = name == "purr" || name == "birds"
            do { sounds[name] = try await AudioFileResource(contentsOf: Files.url(name, name == "birds" ? "mp3" : "wav"), withName: name, configuration: .init(shouldLoop: loop)) }
            catch { problems.append("\(name): \(error)") }
        }
        source.components.set(SpatialAudioComponent(gain: -6))
        world.addChild(source)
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

    func update(_ dt: Float, _ cat: Walker, _ pose: CatPose) {
        source.position = cat.position
        for event in cat.events {
            switch event {
            case .jump: tap(0.35, 0.5)
            case .land(let v): play("land", -14 + Double(min(v, 6)) * 2); tap(min(1, 0.25 + v * 0.12), 0.25)
            case .climb: play("claws", -8); tap(0.5, 0.9)
            case .top: tap(0.4, 0.6)
            }
        }
        for _ in pose.steps { play("step\(Int.random(in: 1...3))", -26 + Double(cat.speed) * 3); if cat.speed > 2.5 { tap(0.12, 0.35) } }
        if pose.sitting != purring { pose.sitting ? startPurr() : stopPurr() }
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
