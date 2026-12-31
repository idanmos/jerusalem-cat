import SwiftUI

/// Over the free roaming: a paw for a pause and the meow above the jump. Everything else comes when it has something to say.
struct PlayView: View {
    let game: Game
    @Environment(\.layoutDirection) private var words
    @Environment(\.room) private var room

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if game.hud.poms > 0 { Label("\(game.hud.poms)/\(game.hud.allPoms ?? 0)", systemImage: "circle.fill").font(.system(size: 20, weight: .heavy)).plate() }
                Spacer()
                if !Machine.isTV { Button { game.pause() } label: { Image(systemName: "pawprint.fill") }.buttonStyle(Round(size: 48)).accessibilityLabel("Pause") }
            }
            .besideWindowButtons()
            if game.controls.numbers { SpeedLine(game: game) }
            Spacer()
            Button { game.act() } label: { doing.sign.fill(Color.stone, style: FillStyle(eoFill: true)).frame(width: 36 * Machine.scale, height: 36 * Machine.scale) }
                .buttonStyle(Round(size: 60)).disabled(Machine.isTV).accessibilityLabel(doing.name)
                .environment(\.layoutDirection, .leftToRight)
                .frame(maxWidth: .infinity, alignment: words == .rightToLeft ? .leading : .trailing) // on the right, above the jump
                .padding(words == .rightToLeft ? .leading : .trailing, Machine.bare == nil ? 29 : 0).padding(.bottom, Machine.bare == nil ? room.thumb + 52 : 8)
        }
        .overlay(alignment: .top) { if let word = game.word { Text(word).font(.of(.title3).bold()).multilineTextAlignment(.center).frame(maxWidth: 340 * Machine.scale).ceramicCard(side: 16).padding(.horizontal, 16).padding(.top, room.low ? 64 : 96).allowsHitTesting(false).transition(.move(edge: .top).combined(with: .opacity)) } }
        .font(.of(.caption)).padding(.horizontal, 14).padding(.vertical, 6)
        .background { MarkView(game: game) }
    }

    private var doing: (name: LocalizedStringKey, sign: Drawing) {
        switch game.hud.use {
        case .rug: ("Scratch", .scratch)
        case .pot: ("Push", .push)
        case .nap: ("Nap", .nap)
        case nil: ("Meow", .meow)
        }
    }
}

/// The arrow to what comes next, at the edge when that is out of the picture.
struct MarkView: View {
    let game: Game
    var body: some View {
        GeometryReader { space in
            if let mark = game.mark {
                let half = CGSize(width: space.size.width / 2, height: space.size.height / 2)
                let x = min(half.width - 44, max(44 - half.width, CGFloat(mark.at.x) * half.width)), y = min(half.height - 230, max(110 - half.height, CGFloat(mark.at.y) * half.height))
                Image(systemName: "pawprint.fill").font(.system(size: 26)).foregroundStyle(Color.night).frame(width: 56, height: 56)
                    .background(mark.kind == .step ? Color.stone : Color.lamp, in: .circle)
                    .position(x: half.width + x, y: half.height + y)
            }
        }
        .ignoresSafeArea().environment(\.layoutDirection, .leftToRight).allowsHitTesting(false).accessibilityHidden(true)
    }
}
