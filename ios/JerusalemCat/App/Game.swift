import Foundation
import Metal
import Observation
import QuartzCore
import RealityKit
import SwiftUI

/// Holds the game together: opens a place, runs its stage, looks through its eye, and knows which screen lies over it.
@MainActor @Observable
final class Game {
    enum Screen: Equatable {
        case loading, opening, map, playing, paused, home, out, result, failed(String)
        var isMenu: Bool { self == .out || self == .result } // a window over the still picture of the game
        /// on a television: the remote is the system's here, and Back leaves the game
        var isTop: Bool { switch self { case .loading, .opening, .map, .failed: true; default: false } }
    }
    /// What lies over any screen, and closes to it again.
    enum Sheet { case album, settings }
    /// What the home screen tells: how many of the three are home by now, and the album's new tile.
    struct Homecoming: Equatable { let kittens: Int, tile: Album.Secret.ID? }
    struct Result { let score: Score, first, best: Bool }

    private(set) var screen = Screen.loading { didSet { if screen != oldValue { picked = 0 } } }
    private(set) var progress = 0.0                        // of the loading, 0 to 1
    private(set) var problems: [String] = []
    @ObservationIgnored private var sharedProblems: [String] = []
    private(set) var hud = Hud()
    private(set) var word: String?                        // a line in the middle of the screen, for a moment
    private(set) var result: Result?
    var sheet: Sheet? { didSet { picked = 0; wake() } }
    var lifted = 0                                        // the tile of the album that is lifted, by its place on the wall
    private(set) var veiled = false                       // a moment of night between two places
    /// Touch and controller restart requests use the same confirmation dialog.
    var confirmingRestart = false
    private(set) var sunk: CGFloat = 0                    // how far the still picture sinks behind the shutter of the pause, in parts of its height
    private(set) var homecoming: Homecoming?
    private(set) var mark: Mark?                          // moves with every picture, so it is not among the numbers
    private(set) var site = World.Site.city
    /// The map starts with a short race. Retries preserve the selected format.
    enum RaceFormat { case sprint, full }
    private(set) var raceFormat = RaceFormat.sprint
    private(set) var chosen = World.Site.roaming        // the place that is picked on the map
    private(set) var pins: [Int: V2] = [:]                // where they are on the screen, in parts of it. The free roaming is -1
    private(set) var save = Save.load(first: Machine.steering)
    private(set) var tilting = false                      // free roaming: the phone steers as well as the thumb
    private(set) var evening = false                      // the light around changes with it
    @ObservationIgnored private var skies: (day: EnvironmentResource?, evening: EnvironmentResource?)
    @ObservationIgnored private var skyShown: EnvironmentResource?
    @ObservationIgnored private var eveningTried = false
    private(set) var hourHeld = false                 // roaming: staying in the hour one likes
    private var hourSky: EnvironmentResource?
    @ObservationIgnored private var hourSkyQuarter = -1
    @ObservationIgnored private var hourSkyMaking = false
    @ObservationIgnored private var sceneGeneration = 0
    /// Called on every RealityView update: the environment is set only when it actually
    /// changes. Setting the skybox every frame regenerates its lighting every frame -
    /// the hang, the energy and the kill of Dec 31.
    func light(_ content: inout RealityViewCameraContent) {
        guard let sky = site == .roaming ? (hourSky ?? skies.day) : evening ? (skies.evening ?? skies.day) : skies.day, sky !== skyShown else { return }
        skyShown = sky
        content.environment = .skybox(sky)
    }
    var look = Look() { didSet { world?.apply(look) } }
    let pace = Pace()
    @ObservationIgnored let hands = Hands()
    @ObservationIgnored private(set) lazy var input = PadAndKeys(hands) { [weak self] in self?.pause() }
    @ObservationIgnored var aspect: Float = 0.46 { didSet { stage?.aspect = aspect } }

    @ObservationIgnored private var world: World?
    @ObservationIgnored private var tools: Tools?
    @ObservationIgnored private var stage: (any Stage)?
    private let scene = Entity(), eye = Entity(), tilt = Tilt()
    @ObservationIgnored private var field: Float = 0
    @ObservationIgnored private var nearClip: Float = 0
    @ObservationIgnored private var wordLeft: Float?
    @ObservationIgnored private var fresh = 0             // quick pictures that a new place still owes (settle)
    @ObservationIgnored private var above = false         // everything is shown from above (makePrograms)
    @ObservationIgnored private var updates: EventSubscription?
    @ObservationIgnored private var stillFor: Float = 0 // a screen at rest draws less
    @ObservationIgnored private var resting = false
    @ObservationIgnored private var lastChosen = World.Site.roaming
    @ObservationIgnored private var lanes: (stage: Roaming, screen: Screen, made: Float?)? // they wait while one looks at the map, and the visit with them

    // MARK: opening

    func start(_ content: inout RealityViewCameraContent) async {
        let from = Date()
        listen()
        content.camera = .virtual
        content.add(scene)
        content.add(eye)
        updates = content.subscribe(to: SceneEvents.Update.self) { [weak self] event in self?.update(Float(event.deltaTime)) }
        do {
            guard let device = MTLCreateSystemDefaultDevice(), let library = device.makeDefaultLibrary() else { throw Files.Missing.file("Metal") }
            let world = World(library: library)
            self.world = world
            scene.addChild(world.root)
            async let sky = Sky.light(), sounds = Feel(world: world.root) // these three wait together
            await world.prepare(look)
            progress = 0.2
            let (light, dark) = await sky, feel = await sounds
            if let light { content.environment = .skybox(light); skies.day = light }
            feel.vibration = controls.vibration
            feel.controller = { [input] in input.rumble }
            tools = Tools(world: world, fur: try CatFur(device: device, library: library), feel: feel)
            sharedProblems = dark + feel.problems + world.takeProblems()
            pace.mark("shared", since: from)
            chosen = .roaming
            try await open(.roaming, waiting: Machine.asked("CATPOS") == nil)
            // The camera component is installed by look(). The listener is bound only after it.
            if let stage { look(through: stage) }
            content.audioListener = eye
            Task { // the view draws nothing before this setup has returned
                await makePrograms()
                await settle()
                pace.loaded(in: Date().timeIntervalSince(from))
                if Machine.asked("CATPOS") != nil { begin() } else { screen = .opening }
                wish(Machine.asked("CATSCREEN"), keys: Machine.asked("CATKEYS"))
            }
        } catch { screen = .failed("\(error)") }
    }

    /// CATSCREEN, for pictures of a screen in the simulator, and CATKEYS, what a controller does there
    private func wish(_ name: String?, keys: String?) {
        if let keys { Task { try? await Task.sleep(for: .seconds(3)); for wish in keys.split(separator: ",") {
            let parts = wish.split(separator: "*"), long = parts.count > 1 ? Double(parts[1]) ?? 0.2 : 0.2
            guard let key = Device.Key(rawValue: String(parts[0])) else { continue }
            for down in [true, false] { input.device.press(-99, key, .controller, down); try? await Task.sleep(for: .seconds(down ? long : 0.2)) }
        } } }
        guard let name else { return }
        if ["playing", "paused", "home"].contains(name), screen == .opening { (stage as? Roaming)?.arrive(); begin() }
        switch name {
        case "paused": Task { try? await Task.sleep(for: .seconds(2)); pause() }
        case "home": Task { try? await Task.sleep(for: .seconds(2)); welcome(Machine.asked("CATKITTENS").flatMap(Int.init) ?? 1, tile: save.has(Courtyard.secret) ? nil : Courtyard.secret) }
        case "map": toMap()
        #if targetEnvironment(simulator)
        case "tourStreetMap":
            if screen == .opening { exploration?.arrive(); begin() }
            Task { await checkStreetMap() }
        case "tourRaces": Task { await checkRaces() }
        case "races", "race", "fullRace":
            if name == "fullRace" { raceFormat = .full }
            chosen = .course(save.next)
            toMap()
        #endif
        case "album": sheet = .album
        case "settings": sheet = .settings
        default: break
        }
    }

    #if targetEnvironment(simulator)
    /// Verify that the HUD shortcut preserves the visit and position across the full map.
    private func checkStreetMap() async {
        try? await Task.sleep(for: .seconds(1))
        guard let original = exploration else { return print("Street map missing visit") }
        let at = original.heroAt
        openStreetMap()
        for _ in 0..<600 {
            if screen == .map, !veiled { break }
            try? await Task.sleep(for: .milliseconds(100))
        }
        guard screen == .map, pausedStreetPoint == V2(at.x, at.z), chosen == .roaming else {
            return print("Street map failed to preserve pin", screen)
        }
        take(.enter)
        for _ in 0..<600 {
            if screen == .playing {
                print("Street map restored", exploration === original && original.heroAt == at)
                return
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
        print("Street map failed to resume", screen)
    }

    /// Exercises the same map actions as the player, including the return to exploration.
    private func checkRaces() async {
        let discoveries = save.album
        func waitFor(_ expected: Screen) async -> Bool {
            for _ in 0..<600 {
                if screen == expected { return true }
                if case .failed = screen { break }
                try? await Task.sleep(for: .milliseconds(100))
            }
            print("Race check failed", screen, expected)
            return false
        }
        toMap()
        for number in Save.order {
            guard await waitFor(.map) else { return }
            choose(.course(number))
            take(.enter)
            guard await waitFor(.playing), site == .course(number), stage is Run else { return }
            try? await Task.sleep(for: .seconds(1))
            print("Race loaded", number, "issues", problems.count)
            pause()
            toMap()
        }
        guard await waitFor(.map) else { return }
        take(.explore)
        take(.enter)
        guard await waitFor(.playing), site == .roaming, stage is Roaming, save.album == discoveries else { return }
        print("Race tour returned to Nahlaot")
    }
    #endif

    /// `waiting`: the opening lies over it, and the cat sits on its roof.
    private func open(_ site: World.Site, waiting: Bool = false) async throws {
        guard let world, let tools else { return }
        if let stage { scene.removeChild(stage.root) }
        stage = nil
        if self.site != site { sceneGeneration += 1 }
        if site != .roaming, lanes == nil { hourSky = nil; hourSkyQuarter = -1 }
        self.site = site
        look.night = site.night; if site != .roaming { look.made = nil }
        if site.night, !eveningTried { eveningTried = true; skies.evening = await Sky.light(evening: true).light }   // made once, kept; a failure is not retried every visit
        evening = site.night
        let from = Date(), base = progress
        try await world.open(site, look) { progress = base + (0.95 - base) * $0 }
        pace.mark("shapes", since: from)
        let built = Date()
        let new: any Stage = switch site {
        case .city: try CityMap(tools, save, at: chosen, aspect: aspect)
        case .roaming: try roaming(tools)
        case .course(let n): try Run(tools, n, steering: save.steering, aspect: aspect, taught: { [weak self] in self?.save.taught ?? [] }) { [weak self] in self?.save.taught.insert($0); self?.keep() }
        }
        pace.mark("life", since: built)
        problems = sharedProblems + world.takeProblems() // this place only, not every place since launch
        problems.forEach { print("JerusalemCat:", $0) }
        if waiting { (new as? Roaming)?.wait() }
        if let run = new as? Run, raceFormat == .sprint { run.startSprint() }
        (new as? Run)?.marks = controls.marks
        stage = new
        new.aspect = aspect // the phone may have been turned meanwhile
        scene.addChild(new.root)
        hud = new.hud
        progress = 0.97
        new.update(1 / 600, hands, lean: nil)
    }

    private func roaming(_ tools: Tools) throws -> Roaming {
        let new = try Roaming(tools, view: view, known: save.known ?? [], found: save.album?.secrets ?? [], returnedBefore: save.has(Courtyard.secret), aspect: aspect)
        new.autoTurn = controls.autoTurn
        new.marks = controls.marks
        return new
    }

    /// On the first start of a build the system makes its graphics programs while it draws, and leaves out what is not ready: a wall, a door, the cat.
    /// So behind the loading screen it is shown everything from above for three seconds, or longer where one program takes long.
    private func makePrograms() async {
        let made = URL.cachesDirectory.appending(path: "programs.txt"), build = Machine.build // they lie in the caches too, and go with them
        guard (try? String(contentsOf: made, encoding: .utf8)) != build else { return }
        above = true
        try? await Task.sleep(for: .seconds(min(8, max(3, (tools?.fur.took ?? 0) * 30))))
        above = false
        try? build.write(to: made, atomically: true, encoding: .utf8)
    }

    /// The first pictures of a place are slow: they pass behind the loading screen, until six quick ones have come.
    private func settle() async {
        fresh = 6
        for _ in 0..<70 where fresh > 0 { try? await Task.sleep(for: .milliseconds(30)) }
        progress = 1
    }

    // MARK: what the buttons do

    /// Opens an explicit choice or restarts the current race. Never launch a race at startup.
    func play(_ site: World.Site) {
        guard screen != .loading, !veiled, site != .city, site.ready else { return }
        if case .course(let number) = site {
            guard Save.order.contains(number), self.site == site || (screen == .map && chosen == site) else { return }
            // Pausing already persisted discoveries. Release the cached street before loading a course.
            lanes = nil
        } else {
            chosen = .roaming
        }
        rest()
        tilt.stop()
        world?.holdClock(false)
        hands.letGo(); word = nil; result = nil
        progress = 0; screen = .loading
        Task { do { try await open(site); await settle(); begin() } catch { screen = .failed("\(error)") } }
    }
    /// From the opening down into the lanes.
    func enter() {
        guard screen == .opening, !veiled else { return }
        (stage as? Roaming)?.rise()
        through { (self.stage as? Roaming)?.arrive(); self.begin() }
    }
    /// A change that nobody sees happen: the picture goes to night and comes back.
    private func through(_ change: @escaping @MainActor () -> Void) {
        veiled = true
        Task {
            try? await Task.sleep(for: .seconds(0.35))
            change()
            try? await Task.sleep(for: .seconds(0.12))
            veiled = false
        }
    }
    private func begin() {
        (stage is Run ? save.steering == .tilt : controls.way == .tilt) ? tilt.start() : tilt.stop()
        tilting = tilt.isOn
        input.device.strokes = stage is Run && save.steering == .swipe
        screen = .playing
    }
    func again() {
        guard site == .roaming, let tools, let old = stage, !veiled else { return play(site) }
        through { // the same streets and a new day: nothing has to load
            guard let new = try? self.roaming(tools) else { return }
            self.scene.removeChild(old.root); self.stage = new; self.scene.addChild(new.root)
            self.hud = new.hud; self.word = nil; self.sheet = nil; self.world?.holdClock(false); self.hands.letGo(); self.begin()
        }
    }
    /// Only the original non-touch shutter needs to reposition the view.
    func pause() { if screen == .playing { pace.keep(); sunk = Machine.bare == nil || Machine.calm ? 0 : (stage as? Roaming)?.sunk ?? 0; screen = .paused; world?.holdClock(true); rest(); if let roaming = stage as? Roaming { save.known = roaming.known; if let secret = save.keepRoaming(kittens: roaming.visit.kittens, golden: roaming.visit.golden, poms: roaming.visit.poms, spots: roaming.visit.spots, known: roaming.known).last { word = String(localized: String.LocalizationValue(secret.name)); wordLeft = 3.5 }; keep() }; if Machine.isTV { Machine.copy(pace.makeReport()) } } }
    func resume() { hands.letGo(); sheet = nil; world?.holdClock(false); if tilt.isOn { tilt.start() }; screen = .playing }
    func toMap() {
        guard screen != .loading else { return }
        lanes = (stage as? Roaming).map { ($0, screen, look.made) }
        rest(); sheet = nil; world?.holdClock(false); tilt.stop(); word = nil; progress = 0; screen = .loading
        Task {
            try? await Task.sleep(for: .seconds(0.1)) // the shutter is down before the lanes go
            do { try await open(.city); await settle(); screen = .map
                #if targetEnvironment(simulator)
                if ["race", "fullRace"].contains(Machine.asked("CATSCREEN") ?? ""), case .course = chosen, lanes != nil { take(.enter) }
                #endif
            } catch { screen = .failed("\(error)") }
        }
    }
    /// Local map coordinates of the cat during a paused exploration visit.
    var pausedStreetPoint: V2? {
        guard goesOn, let at = lanes?.stage.heroAt else { return nil }
        return V2(at.x, at.z)
    }

    var goesOn: Bool { lanes?.screen == .paused }
    /// Back from the map to where one was, and nothing loads. `on`: past the opening or the pause, straight into the lanes.
    func leaveMap(on: Bool) {
        guard screen == .map, !veiled else { return }
        guard let (roaming, from, made) = lanes, let world else { return play(.roaming) }
        veiled = true
        Task {
            try? await Task.sleep(for: .seconds(0.35))
            site = .roaming; look.made = made
            await world.back(look)
            if let stage { scene.removeChild(stage.root) }
            stage = roaming; lanes = nil; scene.addChild(roaming.root)
            roaming.aspect = aspect; roaming.relight(); roaming.birds(); hud = roaming.hud
            if from == .opening, !on { screen = .opening } else {
                if from == .opening { roaming.arrive() }
                hands.letGo(); begin()
                if !on { pause() }
            }
            look(through: roaming)
            veiled = false
        }
    }
    func steer(_ how: Save.Steering) {
        save.steering = how; keep()
        if let run = stage as? Run { run.steering = how; how == .tilt ? tilt.start() : tilt.stop(); input.device.strokes = how == .swipe }
    }
    /// from where the free roaming's cat is seen
    /// Preview a camera preset in the simulator without changing saved preferences.
    var view: FollowCamera.View {
        #if targetEnvironment(simulator)
        if let preset = Machine.asked("CATVIEW"), let requested = FollowCamera.View(rawValue: preset) { return requested }
        #endif
        return save.view ?? .middle
    }
    func nextView() { see(from: view.next) }
    func see(from new: FollowCamera.View) { save.view = new; keep(); (stage as? Roaming)?.view = new }
    /// how the free roaming is held, and what is drawn over it
    var controls: Save.Controls {
        get { save.controls ?? Save.Controls() }
        set {
            guard newValue != controls else { return }
            save.controls = newValue; keep(); hands.letGo()
            tools?.feel.vibration = newValue.vibration
            (stage as? Roaming)?.autoTurn = newValue.autoTurn
            (stage as? Roaming)?.marks = newValue.marks
            (stage as? Run)?.marks = newValue.marks
            if site == .roaming, screen != .opening { newValue.way == .tilt ? tilt.start() : tilt.stop(); tilting = tilt.isOn }
        }
    }
    var canTilt: Bool { tilt.isThere }

    // MARK: the hour of the day

    var hour: Float { access(keyPath: \.hour); return world?.roamingHour ?? 12 }
    /// Whether the sun reaches a point of the street now
    func sunny(_ p: V3) -> Bool { (stage as? Roaming)?.sunny(p) ?? false }
    /// The light of this season at another hour, for the sun that is drawn on the pause screen
    func light(at hour: Float) -> Look { var look = world?.roamingLook ?? Look(); look.hour = hour; return look }
    /// The sun moved by a finger on the pause screen. `done`: it was let go.
    func turnDay(to hour: Float, done: Bool) {
        guard site == .roaming, let world else { return }
        wake()
        let now = Date(), full = done || now.timeIntervalSince(turnedAt) > 0.12
        if full { turnedAt = now }
        withMutation(keyPath: \.hour) { world.turn(to: hour, full: full) }
        if !hourHeld { hourHeld = true }
        (stage as? Roaming)?.relight()
        followHour(world)
    }
    @ObservationIgnored private var turnedAt = Date.distantPast
    /// Left and right belong to the sun while its row is picked: half an hour for each press.
    private func nudge(_ side: Float) -> Bool {
        guard screen == .paused, isPicked(.hour) else { return false }
        turnDay(to: min(23.98, max(0, hour + side / 2)), done: true); return true
    }

    // MARK: home

    /// Both are home: the player lets go, and the eye goes over to the two cats.
    private func welcome(_ kittens: Int, tile: Album.Secret.ID? = nil) {
        homecoming = Homecoming(kittens: kittens, tile: tile); cameHome = Date()
        hands.letGo(); word = nil; (stage as? Roaming)?.look(home: true); screen = .home
    }
    @ObservationIgnored private var cameHome = Date()
    /// What the words leave of the picture, for the cats.
    func show(home free: HomeScene.Free) { (stage as? Roaming)?.free = free }
    /// The new tile is set into the wall.
    func stamp() { tools?.feel.stamp() }
    func goOn() {
        guard screen == .home else { return }
        hands.letGo(); (stage as? Roaming)?.look(home: false); screen = .playing
    }
    func lean() { tilt.toggle(); tilting = tilt.isOn }
    func act() { stage?.act() }
    func rest() { hands.letGo(); tools?.feel.rest() }
    private func keep() { do { try save.store() } catch { problems.append("Save: \(error)") } }

    // MARK: without touch

    /// What can be chosen on a screen, in the order of its buttons. A press of a button and of a key both end in `take`.
    enum Choice: Hashable { case explore, races, sprint, full, previousRace, nextRace, resume, again, stick, swipe, tilt, map, onward, hour, enter, album, settings, turn(Row) }
    /// The settings for a hand that cannot point: a step goes to the next row, a choice turns it to its next value.
    enum Row: CaseIterable { case autoTurn, vibration, way, size, view, left, quiet, marks, numbers }
    private(set) var picked = 0
    var steerings: [Choice] { tilt.isThere ? [.stick, .swipe, .tilt] : [.stick, .swipe] }
    private var choices: [Choice] {
        let ways = site == .roaming ? [] : steerings
        if sheet == .settings { return (Machine.bare == nil ? Row.allCases : [.autoTurn, .vibration, .view, .marks, .numbers]).map(Choice.turn) }
        if sheet != nil { return [] }
        return switch screen {
        case .opening: [.enter, .map, .album, .settings]
        case .map: chosen == .roaming ? [.enter, .races] : [.enter, .sprint, .full, .previousRace, .nextRace, .explore]
        case .home: homecoming?.tile == nil ? [.resume] : [.resume, .album]
        case .paused where site == .roaming: [.resume, .album, .map, .settings, .again, .hour]
        case .paused: [.resume, .again] + ways + [.map]
        case .out: [.again] + ways + [.map]
        case .result: [.again, .onward]
        default: []
        }
    }
    var pick: Choice? { input.inUse && choices.indices.contains(picked) ? choices[picked] : nil }
    func isPicked(_ c: Choice) -> Bool { pick == c }
    func take(_ c: Choice) {
        switch c {
        case .resume: screen == .home ? goOn() : resume()
        case .enter:
            if screen != .map { enter() }
            else if chosen == .roaming { leaveMap(on: true) }
            else { play(chosen) }
        case .explore: choose(.roaming)
        case .sprint: raceFormat = .sprint
        case .full: raceFormat = .full
        case .races: choose(.course(save.next))
        case .previousRace: choose(adjacentRace(-1))
        case .nextRace: choose(adjacentRace(1))
        case .album:
            if screen == .home, let new = AlbumView.wall.firstIndex(where: { $0.id == homecoming?.tile }) { lifted = new }
            sheet = .album
        case .settings: sheet = .settings
        case .again:
            if Machine.bare == nil, screen == .paused, site == .roaming {
                confirmingRestart = true
            } else {
                again()
            }
        case .stick: steer(.stick)
        case .swipe: steer(.swipe)
        case .tilt: steer(.tilt)
        case .hour: hourHeld.toggle(); world?.stay(atHour: hourHeld ? world?.roamingHour : nil); hourSkyQuarter = -1
        case .map: toMap()
        case .onward: onward()
        case .turn(let row): turn(row)
        }
    }
    var ways: [Save.Controls.Way] { canTilt ? [.one, .two, .tilt] : [.one, .two] }
    private func turn(_ row: Row) {
        switch row {
        case .way: controls.way = ways[((ways.firstIndex(of: controls.way) ?? 0) + 1) % ways.count]
        case .size: controls.size = (controls.size + 1) % 3
        case .view: nextView()
        case .left: controls.left.toggle()
        case .quiet: controls.quiet.toggle()
        case .marks: controls.marks.toggle()
        case .vibration: controls.vibration.toggle()
        case .autoTurn: controls.autoTurn.toggle()
        case .numbers: controls.numbers.toggle()
        }
    }

    private func listen() {
        input.device.playing = { [weak self] in self?.screen == .playing }
        input.device.mirrored = Bundle.main.preferredLocalizations.first == "he"
        input.device.onPause = { [weak self] in self?.pause() }
        input.device.onView = { [weak self] in self?.nextView() }
        input.device.onAct = { [weak self] in self?.act() }
        input.device.onSide = { [weak self] in self?.nudge($0) ?? false }
        input.device.onGo = { [weak self] in if let self, !(Machine.isTV && self.screen.isTop) { self.go($0) } } // there the system moves the focus (MapScreen)
        input.wheel = { [weak self] in if self?.screen == .map { self?.city?.zoom(exp($0), from: .zero) } }
    }
    /// Ignore game navigation while the system is confirming a restart.
    func go(_ way: Device.Go) {
        if confirmingRestart {
            if way == .leave { confirmingRestart = false }
            return
        }
        let step = way == .back ? -1 : 1
        if sheet != nil, way == .leave || choices.isEmpty {
            if way == .leave || way == .choose { sheet = nil } else if sheet == .album { lifted = (lifted + step + AlbumView.wall.count) % AlbumView.wall.count }
            return
        }
        switch (screen, way) {
        case (.home, _) where Date().timeIntervalSince(cameHome) < 1.5: break // a jump that was still held
        case (.map, .leave): chosen == .roaming ? leaveMap(on: false) : choose(.roaming)
        case (.paused, .leave): resume()
        case (.home, .leave): goOn()
        case (.out, .leave), (.result, .leave): toMap()
        case (_, .back), (_, .on): if !choices.isEmpty { picked = (picked + step + choices.count) % choices.count }
        case (_, .choose): if choices.indices.contains(picked) { take(choices[picked]) }
        default: break
        }
    }

    // MARK: the map

    /// Active exploration stage sampled only while the circular map is on screen.
    var exploration: Roaming? { stage as? Roaming }

    /// Pause in place so closing the map preserves the current visit.
    func openStreetMap() {
        guard screen == .playing, site == .roaming, !veiled else { return }
        pause()
        toMap()
    }

    var city: CityMap? { stage as? CityMap }
    /// A map selection is a preview until the primary action is pressed.
    var race: City.Pin? {
        guard case .course(let number) = chosen else { return nil }
        return city?.city.courses.first { $0.number == number }
    }

    /// Steps through the authored order without changing any saved progress.
    private func adjacentRace(_ step: Int) -> World.Site {
        guard case .course(let number) = chosen, let index = Save.order.firstIndex(of: number) else { return .roaming }
        return .course(Save.order[(index + step + Save.order.count) % Save.order.count])
    }

    /// Center the city on the selected place, leaving the cached roaming scene intact.
    func choose(_ site: World.Site) {
        guard screen == .map, !veiled, site != .city else { return }
        if case .course(let number) = site, !Save.order.contains(number) { return }
        if site == .roaming || chosen == .roaming { picked = 0 }
        wake()
        chosen = site
        city?.go(to: site)
    }
    /// from the result straight to the map, with the next place picked
    func onward() { chosen = adjacentRace(1); toMap() }

    // MARK: a picture

    private func update(_ delta: Float) {
        guard let stage else { return }
        if screen == .loading { wake(); look(through: stage); if above { eye.look(at: .zero, from: [0, 45, 130], relativeTo: nil) }; if delta < 0.04, fresh > 0 { fresh -= 1 }; return }
        tools?.feel.begin(listener: eye)
        // A screen at rest draws less: the map untouched with its camera arrived, or a pause menu.
        // A touch, a new place picked, or any other screen wakes it at once.
        let quiet = screen == .paused || screen == .out || screen == .result || (screen == .map && (stage as? CityMap)?.resting == true && chosen == lastChosen)
        lastChosen = chosen
        if quiet {
            stillFor += delta
            if stillFor > 1.2, !resting { resting = true; pace.rest(true) }
        } else { wake() }
        if resting, screen == .map || screen == .out || screen == .result { return } // nothing moves behind a still menu
        if screen == .paused, hands.turning.x != 0 { turnDay(to: min(23.98, max(0, hour + hands.turning.x * min(delta, 1 / 20) * 5)), done: false) } // the right stick turns the day
        guard screen != .paused else { return }
        pace.tick(Double(delta))
        let began = CACurrentMediaTime()
        defer { if screen == .playing, let roaming = stage as? Roaming { pace.note(Double(delta), work: CACurrentMediaTime() - began, at: roaming.heroAt) } }
        let dt = min(delta, 1 / 20)
        guard dt > 0 else { return }
        let lean = tilt.isOn ? tilt.read() : nil
        if screen == .playing, let roaming = stage as? Roaming { roaming.tickCourtyard(delta) }
        stage.update(dt, hands, lean: lean.map { stage is Run ? V2($0.aside, 0) : $0.stick })
        look(through: stage)
        if stage.hud != hud { hud = stage.hud }
        if let map = stage as? CityMap { let seen = map.pins; if seen.count != pins.count || seen.contains(where: { simd_length($1 - (pins[$0] ?? .init(9, 9))) > 0.0003 }) { pins = seen } } // less than a dot is no movement, and costs a new screen
        if let (line, seconds) = stage.takeWord() { word = line; wordLeft = seconds }
        if let left = wordLeft { wordLeft = left - dt; if left < 0 { word = nil; wordLeft = nil } }
        if screen == .playing, let run = stage as? Run { follow(run) }
        if site == .roaming, let world { followHour(world) }
        if screen == .playing, let roaming = stage as? Roaming {
            if let seconds = roaming.takeHomeTime() {
                let visit = roaming.visit, new = !save.has(Courtyard.secret)
                save.known = roaming.known
                let found = save.keepRoaming(kittens: visit.kittens, golden: visit.golden, poms: visit.poms, spots: visit.spots, known: roaming.known)
                save.recordCourtyard(seconds)
                keep()
                welcome(visit.kittens.nonzeroBitCount, tile: new ? Courtyard.secret : found.last?.id)
            }
            if word == nil { for secret in save.foundNear(roaming.heroAt) { word = String(localized: String.LocalizationValue(secret.name)); wordLeft = 3.5; keep() } }   // a corner never eats the line already showing, as at the start
        }
    }

    /// The sky's own light follows the roaming's hour (Look.skyStep):
    /// the next is made while this one shines, never on the picture's path.
    private func followHour(_ world: World) {
        let quarter = world.roamingLook.skyStep
        guard quarter != hourSkyQuarter, !hourSkyMaking else { return }
        hourSkyMaking = true
        let look = world.roamingLook, generation = sceneGeneration
        Task { [weak self] in
            let attempt = await Sky.light(for: look)
            guard let self else { return }
            hourSkyMaking = false
            guard site == .roaming, sceneGeneration == generation else { return }
            hourSkyQuarter = quarter // one attempt per quarter, including failures
            problems += attempt.problems
            if let made = attempt.light { hourSky = made; self.look.made = attempt.strength }
            followHour(world) // the sun may have been moved on meanwhile, and in a pause nothing else asks
        }
    }

    /// A screen of the map (album, steering) is opening or closing: draw at full rate while it moves.
    func wakeForScreen() { wake() }
    private func wake() { stillFor = 0; if resting { resting = false; pace.rest(false) } }

    private func look(through stage: any Stage) {
        let now = stage.eye
        let near: Float = stage is Run ? 0.25 : 0.05 + now.cat * 0.00001 // its last digits tell every surface how far the cat is: `opens` in Surfaces.metal
        if now.field != field || near != nearClip { field = now.field; nearClip = near; eye.components.set(PerspectiveCameraComponent(near: near, far: 12000, fieldOfViewInDegrees: field)) }
        eye.look(at: now.target, from: now.position, relativeTo: nil)
        world?.look(from: now.position)
        if now.tilt != 0 { eye.orientation = eye.orientation * simd_quatf(angle: now.tilt, axis: [0, 0, 1]) }
        let seen = (stage as? Roaming)?.pointer.map { Mark(kind: $0.kind, at: now.seen($0.at, aspect: aspect)) }
        if seen != mark { mark = seen }
    }

    private func follow(_ run: Run) {
        switch run.phase {
        case .out: screen = .out; rest()
        case .done:
            let (first, best) = save.home(run.number, run.score)
            result = Result(score: run.score, first: first, best: best)
            keep()
            screen = .result
        default: break
        }
    }
}
