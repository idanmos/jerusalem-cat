#if targetEnvironment(simulator) || KIT
import SwiftUI

/// Every part of the look on a few pages, for pictures in the simulator: CATSCREEN=look, CATPAGE=0 and on. No device has it.
struct KitPage: View {
    var page = Int(Machine.asked("CATPAGE") ?? "") ?? 0
    @State private var on = [true, false]
    @State private var way = 1
    @State private var foot: CGFloat = 0.85
    @Environment(\.room) private var room

    var body: some View {
        Group {
            switch page {
            case 0: wall { plates }
            case 1: wall { thumbs }
            case 2: Color.greyTin.overlay { VStack(spacing: 22) { few; switches }.padding(24).frame(maxWidth: 560) }.ignoresSafeArea()
            case 3: ZStack { wall { Spacer() }; iron }
            default: LoadingScreen(progress: 0.62, closed: true)
            }
        }
        .foregroundStyle(Color.stone)
    }
    private func wall(@ViewBuilder _ things: () -> some View) -> some View {
        ZStack { Image("Pavement").resizable(resizingMode: .tile).ignoresSafeArea(); VStack(spacing: 20) { things() }.padding(20) }
    }

    @ViewBuilder private var plates: some View {
        Button {} label: { Label("Keep going", systemImage: "pawprint.fill") }.buttonStyle(Big())
        Button {} label: { Bilingual("Into the lanes", size: 27) }.buttonStyle(Big(height: 84))
        HStack(spacing: 12) {
            sign("Album", .album, .cobalt); sign("City map", .map, .turquoise); sign("Settings", .gear, .red)
        }
        HStack(spacing: 12) {
            Bilingual("Album", size: 20).frame(width: 104, height: 70).enamel(.cobalt, down: true)
            Bilingual("City map", size: 20).frame(width: 104, height: 70).enamel(.turquoise, ready: true)
            Text(verbatim: "12").font(.street(26)).frame(width: 104, height: 70).enamel(.white, ready: true)
        }
        Button {} label: { Text("From the start") }.buttonStyle(Plain())
        HStack(spacing: 14) { ForEach([Enamel.amber, .cobalt, .turquoise, .red, .white, .grey], id: \.self) { Text(verbatim: "7").font(.street(18)).frame(width: 40, height: 40).enamel($0) } }
    }
    private func sign(_ word: String.LocalizationValue, _ picture: Drawing, _ colour: Enamel) -> some View {
        VStack(spacing: 3) { picture.fill(style: FillStyle(eoFill: true)).frame(width: 38, height: 38); Bilingual(word, size: 17) }.frame(maxWidth: .infinity, minHeight: 92).enamel(colour)
    }

    @ViewBuilder private var thumbs: some View {
        HStack(spacing: 18) {
            Button {} label: { Image(systemName: "pawprint.fill") }.buttonStyle(Round(size: Thumbs.pause))
            Button {} label: { Image(systemName: "chevron.backward") }.buttonStyle(Round(size: 48))
            Button {} label: { Image(systemName: "pawprint.fill") }.buttonStyle(Round(on: true))
            HStack(spacing: 7) { Drawing.pomegranate.fill(Color.pomegranate, style: FillStyle(eoFill: true)).frame(width: 28, height: 28); Text(verbatim: "7/12").font(.bold(24, heavy: true)) }.badge()
        }
        HStack(spacing: 40) {
            StickRing().frame(width: Thumbs.ring, height: Thumbs.ring)
            StickRing(held: true).frame(width: 128, height: 128).overlay { StickKnob().frame(width: 56, height: 56).offset(x: 20, y: -26) }
        }
        HStack(spacing: 26) { JumpFace(); JumpFace(down: true); JumpFace(near: true) }
        HStack(spacing: 26) {
            ForEach([Drawing.meow, .scratch, .push, .nap], id: \.self) { d in
                Button {} label: { d.fill(style: FillStyle(eoFill: true)).frame(width: 36, height: 36) }.buttonStyle(Round(size: Thumbs.meow, colour: .turquoise))
            }
        }
        HStack(spacing: 60) {
            Image(systemName: "pawprint.fill").font(.system(size: 29)).foregroundStyle(Color.night).frame(width: 62, height: 62).pointer(strong: false)
            Drawing.home.fill(Color.night, style: FillStyle(eoFill: true)).frame(width: 34, height: 34).rotationEffect(.degrees(-50)).frame(width: 58, height: 58).pointer(strong: true).rotationEffect(.degrees(50))
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private var few: some View { FewWays<Int>(name: "Button size", all: [(0, "Small"), (1, "Medium"), (2, "Large")], now: way) { way = $0 } }
    @ViewBuilder private var switches: some View {
        HStack(spacing: 10) { ForEach(0..<3) { i in Text(verbatim: "\(i + 1)").font(.street(30)).frame(maxWidth: .infinity, minHeight: 110).card(i == way) } }
        VStack(spacing: 2) {
            ForEach(0..<2) { i in Toggle(isOn: $on[i]) { VStack(alignment: .leading) { Text(i == 0 ? "Left-handed" : "Paw marks").font(.street(18)); Text(i == 0 ? "Swaps the stick and the jump" : "Show the next step").font(.street(15, heavy: false)) } }.toggleStyle(Switch()) }
        }
        .fontDesign(nil)
    }

    private var iron: some View {
        Shutter(foot: foot) {
            ZStack {
                LinearGradient(colors: [Color(red: 0.05, green: 0.30, blue: 0.42), Color(red: 0.06, green: 0.47, blue: 0.53), Color(red: 0.12, green: 0.13, blue: 0.38)], startPoint: .top, endPoint: .bottom)
                VStack(spacing: 24) {
                    Image(decorative: "CatSpray").resizable().scaledToFit().frame(height: 200)
                    Text(verbatim: "16:36").font(.street(44)).calm()
                    HStack { Bilingual("Stay in this hour", size: 21).calm(); Spacer(); Breaker(on: true).mounted() }.padding(.horizontal, 36)
                    Button {} label: { Bilingual("Keep going", size: 27) }.buttonStyle(Big(height: 84))
                    HStack(spacing: 12) { sign("Album", .album, .cobalt); sign("City map", .map, .turquoise); sign("Settings", .gear, .red) }.padding(.horizontal, 26)
                }
            }
        }
        .task { // up and down, for a look at the movement
            guard Machine.asked("CATPAGE") == "3" else { return }
            while !Task.isCancelled { for f in [0.85, 0.42] { withAnimation(.easeInOut(duration: 0.4)) { foot = f }; try? await Task.sleep(for: .seconds(2)) } }
        }
    }
}
#endif
