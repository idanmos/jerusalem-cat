import SwiftUI

/// The one short word at the start: how the stick runs. In the sky above the cat, away from both thumbs.
struct LessonView: View {
    let hint: Lesson.Hint?, by: Device.From?     // by: nothing but a finger
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        VStack {
            Spacer()
            if hint != nil {
                VStack(spacing: 10) {
                    Image(systemName: sign).font(.system(size: 38 * Machine.scale, weight: .semibold)).foregroundStyle(Color.lamp)
                        .phaseAnimator(calm ? [0.0] : [-1.0, 1.0]) { sign, k in sign.offset(y: k * -9) } animation: { _ in .easeInOut(duration: 0.55) }
                    Text(words).font(.of(.title3).bold()).multilineTextAlignment(.center)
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

    private var sign: String {
        switch by {
        case .controller?: "l.joystick.fill"
        case .keyboard?: "arrowkeys.up.filled"
        case .remote?: "appletvremote.gen4.fill"
        case nil: "hand.point.up.left.fill"
        }
    }

    private var words: LocalizedStringKey {
        switch by {
        case .keyboard?: "Up arrow to run"
        case .controller?: "Push the stick ahead to run"
        case .remote?: "Slide the thumb up to run"
        case nil: "Push ahead to run"
        }
    }
}
