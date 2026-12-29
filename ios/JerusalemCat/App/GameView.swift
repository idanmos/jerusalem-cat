import RealityKit
import SwiftUI

struct GameView: View {
    @State private var game = Game()
    @State private var tuning = false
    @State private var copied = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ZStack {
            RealityView { content in await game.start(&content) } placeholder: { Color.black }
                .ignoresSafeArea()
            switch game.stage {
            case .loading: ProgressView("נחלאות מתעוררת…").tint(.white).foregroundStyle(.white)
            case .failed(let why): Text(why).font(.footnote).foregroundStyle(.white).padding().background(.red.opacity(0.7)).textSelection(.enabled).padding()
            case .playing:
                TouchPad(hands: game.hands).ignoresSafeArea()
                panel
            }
        }
        .background(.black)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onChange(of: phase) { _, now in if now != .active { game.rest() } }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(copied ? "הנתונים הועתקו" : game.pace.line).monospacedDigit()
                    .onTapGesture { UIPasteboard.general.string = ([game.pace.makeReport()] + game.problems).joined(separator: "\n"); copied = true; Task { try? await Task.sleep(for: .seconds(1.5)); copied = false } }
                    .onLongPressGesture { tuning.toggle() }
                Spacer()
                Button(game.tilting ? "הטיה פועלת" : "הטיה") { game.lean() }.buttonStyle(.bordered)
                Button("מיאו") { game.meow() }.buttonStyle(.bordered)
            }
            if !game.problems.isEmpty { Text("לא נטען (נגיעה בשורת הקצב מעתיקה): " + game.problems.joined(separator: " · ")).lineLimit(4).padding(6).background(.red.opacity(0.6)) }
            if tuning {
                Group {
                    slider("שמש", \.sun); slider("אור מהקירות", \.walls); slider("שמיים", \.sky); slider("אובך", \.haze)
                }
                .padding(.horizontal, 10).background(.black.opacity(0.4), in: .rect(cornerRadius: 8))
            }
            Spacer()
            Text("מפה: © OpenStreetMap contributors, Overture Maps Foundation").font(.system(size: 9)).opacity(0.8).frame(maxWidth: .infinity)
        }
        .font(.caption).foregroundStyle(.white).shadow(radius: 2).padding(.horizontal, 14).padding(.vertical, 6)
        .environment(\.layoutDirection, .rightToLeft)
    }

    private func slider(_ name: String, _ value: WritableKeyPath<Look, Float>) -> some View {
        HStack { Text("\(name) \(game.look[keyPath: value], format: .number.precision(.fractionLength(2)))").frame(width: 120, alignment: .leading)
            Slider(value: Binding(get: { game.look[keyPath: value] }, set: { game.look[keyPath: value] = $0 }), in: 0...2.5) }
    }
}
