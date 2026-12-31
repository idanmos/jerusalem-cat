import SwiftUI

/// What to do now: a sign that moves the way the hand should, and a few words. In the sky above the cat, away from both thumbs.
struct LessonView: View {
    let hint: Lesson.Hint?, by: Device.From?     // by: nothing but a finger
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        VStack {
            Spacer()
            if let hint {
                VStack(spacing: 10) {
                    Image(systemName: sign(hint)).font(.system(size: 38 * Machine.scale, weight: .semibold)).foregroundStyle(Color.lamp)
                        .phaseAnimator(calm ? [0.0] : [-1.0, 1.0]) { sign, k in move(sign, hint, k) } animation: { _ in .easeInOut(duration: 0.55) }
                    Text(words(hint)).font(.of(.title3).bold()).multilineTextAlignment(.center)
                }
                .padding(.horizontal, 22).padding(.vertical, 14)
                .pane(.rect(cornerRadius: 26), strong: false)
                .appears()
            }
            Spacer(); Spacer()
        }
        .frame(maxWidth: .infinity)
        .allowsHitTesting(false)
        .animation(calm ? .easeInOut(duration: 0.2) : .spring(duration: 0.45, bounce: 0.35), value: hint)
    }

    private func move(_ sign: some View, _ hint: Lesson.Hint, _ k: Double) -> some View {
        let aside = hint.move == .side && hint.way != .stick, lean = hint.way == .tilt && aside
        return sign
            .rotationEffect(.degrees(lean ? k * 24 : 0))
            .offset(x: aside && !lean ? k * 26 : 0, y: hint.move == .side && !aside ? k * -9 : 0)
            .scaleEffect(hint.move == .side ? 1 : 1 + k * 0.1)
    }

    private func sign(_ hint: Lesson.Hint) -> String {
        switch (by, hint.move) {
        case (.controller?, .side): "l.joystick.fill"
        case (.controller?, _): "gamecontroller.fill"
        case (.keyboard?, .side): hint.way == .stick ? "arrowkeys.up.filled" : "arrow.left.and.right"
        case (.keyboard?, _): "space"
        case (.remote?, _): "appletvremote.gen4.fill"
        case (nil, .side): hint.way == .tilt ? Machine.sign : "hand.point.up.left.fill"
        case (nil, _): "hand.tap.fill"
        }
    }

    private func words(_ hint: Lesson.Hint) -> LocalizedStringKey {
        switch (hint.move, by) {
        case (.jump, .keyboard?): "Space to jump"
        case (.jump, .controller?): "The bottom button jumps"
        case (.jump, .remote?): "Press the remote to jump"
        case (.jump, nil): hint.way == .stick ? "The arrow button jumps" : "Tap to jump"
        case (.glide, .keyboard?): "Space again in the air, and glide"
        case (.glide, _): hint.way == .stick || by != nil ? "Press again in the air, and glide" : "Tap again in the air, and glide"
        case (.side, .keyboard?): hint.way == .stick ? "Up arrow to run" : "Arrows to the sides"
        case (.side, .controller?): hint.way == .stick ? "Push the stick ahead to run" : "The stick to the sides"
        case (.side, .remote?): hint.way == .stick ? "Slide the thumb up to run" : "Swipe to the sides"
        case (.side, nil): hint.way == .stick ? "Push ahead to run" : hint.way == .tilt ? "Tilt to the sides" : "Swipe to the sides"
        }
    }
}
