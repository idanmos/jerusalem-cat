import Foundation
import RealityKit

/// The birds of a course as they are seen. Their shapes are made once, and all birds share them: a wing is shown stage after stage of its beat.
@MainActor
final class BirdBodies {
    let root = Entity()
    private let shapes: Shapes
    private let dove: Body, pigeons: [Body]

    /// A body with its two wings. Standing, a pigeon is another body, with legs of its own.
    @MainActor
    private final class Body {
        let root = Entity(), wings = Entity(), flying: Entity, standing: Entity?, legs: Entity?, tucked: Entity?, reach: Entity?
        private let sides = [Entity(), Entity()]
        private var wing: String?

        init(_ shapes: Shapes, coat: Int?) {
            flying = shapes.make(coat.map { "fly.\($0)" } ?? "dove"); if coat != nil { flying.addChild(shapes.make("fly")) }
            standing = coat.map { shapes.make("stand.\($0)") }; standing?.addChild(shapes.make("stand"))
            legs = coat.map { _ in shapes.make("legs") }
            tucked = coat == nil ? shapes.make("dove.tucked") : nil
            reach = coat == nil ? shapes.make("dove.reach") : nil
            sides[1].scale = [-1, 1, 1]
            for side in sides { side.components.set(DynamicLightShadowComponent(castsShadow: true)); wings.addChild(side) }
            for e in [tucked, reach] { if let e { flying.addChild(e) } }
            for e in [flying, wings, standing, legs] { if let e { root.addChild(e) } }
        }
        func show(_ look: Birds.Look, _ shapes: Shapes, carries: Bool = false) {
            for e in [flying, wings, standing] { e?.transform.matrix = look.body }
            for e in [flying, wings] { e.isEnabled = look.wing != nil }
            for e in [standing, legs] { e?.isEnabled = look.wing == nil }
            if let at = look.legs { legs?.transform.matrix = at }
            tucked?.isEnabled = !carries; reach?.isEnabled = carries
            if let name = look.wing, name != wing, let model = shapes.models[name]?.first { wing = name; for side in sides { side.components.set(model) } }
        }
    }

    init(_ shapes: Shapes, _ birds: Birds) {
        self.shapes = shapes
        dove = Body(shapes, coat: nil)
        pigeons = birds.pigeons.map { Body(shapes, coat: $0.coat) }
        for b in [dove] + pigeons { root.addChild(b.root) }
    }

    /// `seen`: whether anything at a place can be in the picture
    func show(_ birds: Birds, from eye: D3, seen: (D3) -> Bool) {
        dove.show(birds.dove.look, shapes, carries: birds.dove.carries)
        for (bird, body) in zip(birds.pigeons, pigeons) {
            let d = bird.p - eye
            body.root.isEnabled = hypot3(d.x, d.y, d.z) < 60 && seen(bird.p)
            if body.root.isEnabled { body.show(bird.look, shapes) }
        }
    }
}
