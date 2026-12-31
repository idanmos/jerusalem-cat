import SwiftUI

/// The album screen: a page for every place, and the small secrets of the free roaming.
/// On the same ceramic tiles as every other screen (Idan chose the ceramic, Dec 31):
/// glazed white, cobalt words, brick and turquoise paint.
///
/// It reads the save and nothing else. Whoever shows it owns the way in and out:
///
///     if album { AlbumView(save: game.save) { album = false } }
///
/// Words are keys from AlbumText and Album (Play/Album.swift); a key that is not in the
/// catalog yet shows its English, so the screen works before its texts land.
struct AlbumView: View {
    let save: Save
    var close: () -> Void
    @State private var secrets = false
    @State private var picked = 0          // a page, in the order of a visit
    @State private var page = 0            // a page of secrets
    @Environment(\.room) private var room

    private var pages: [Album.Page] { Album.pages(save) }
    private var perPage: Int { room.low ? 4 : 5 }

    var body: some View {
        VStack(spacing: room.low ? 8 : 12) {
            head
            tabs
            if secrets { secretList } else { places }
        }
        .padding(.horizontal, 18).padding(.vertical, room.low ? 12 : 16)
        .frame(maxWidth: (room.big ? 760 : 560) * Machine.scale)
        .ceramicCard(side: 20)
        .shadow(color: .black.opacity(0.45), radius: 24, y: 10)
        .padding(12)
    }

    private var head: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(AlbumText.album)).font(.of(.title).bold())
                HStack(spacing: 12) {
                    count(AlbumText.places, Album.kept(save), Album.places.count, "book.fill", .cobalt)
                    count(AlbumText.secrets, save.secretsFound, Album.secrets.count, "sparkles", .brick)
                }
                .font(.of(.footnote).bold()).monospacedDigit()
            }
            Spacer()
            Button { close() } label: { Image(systemName: "xmark") }
                .buttonStyle(Round()).accessibilityLabel(LocalizedStringKey(AlbumText.close))
        }
    }

    private func count(_ name: String, _ found: Int, _ all: Int, _ sign: String, _ color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: sign).foregroundStyle(color)
            Text(LocalizedStringKey(name))
            Text(verbatim: "\(found)/\(all)")
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(LocalizedStringKey(name)).accessibilityValue("\(found)/\(all)")
    }

    private var tabs: some View {
        HStack(spacing: 8) {
            tab(AlbumText.places, "map.fill", on: !secrets) { secrets = false }
            tab(AlbumText.secrets, "sparkles", on: secrets) { secrets = true }
        }
        .frame(maxWidth: room.line)
    }

    private func tab(_ name: String, _ sign: String, on: Bool, _ go: @escaping () -> Void) -> some View {
        Button { go() } label: {
            Label(LocalizedStringKey(name), systemImage: sign)
                .font(.of(.headline)).frame(maxWidth: .infinity).padding(.vertical, 9)
                .foregroundStyle(on ? Color.glazed : Color.cobalt)
                .background(on ? Color.cobalt : Color.glazed.opacity(0.65), in: .capsule)
                .overlay { Capsule().strokeBorder(Color.cobalt.opacity(on ? 0 : 0.45), lineWidth: 1).allowsHitTesting(false) }
        }
        .buttonStyle(Bare())
    }

    // MARK: the places

    private var places: some View {
        let columns = room.wide ? 6 : 3
        return VStack(spacing: room.low ? 8 : 12) {
            ForEach(0..<(pages.count + columns - 1) / columns, id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(0..<columns, id: \.self) { column in
                        let at = row * columns + column
                        if at < pages.count { cell(pages[at], at) } else { Spacer() }
                    }
                }
            }
            detail(pages[min(picked, pages.count - 1)])
        }
    }

    private func cell(_ page: Album.Page, _ at: Int) -> some View {
        Button { picked = at } label: {
            VStack(spacing: 4) {
                ZStack {
                    Image(systemName: page.place.sign)
                        .font(.system(size: 24 * Machine.scale))
                        .foregroundStyle(page.home ? Color.brick : Color.cobalt.opacity(0.35))
                        .frame(width: 52 * Machine.scale, height: 58 * Machine.scale)
                        .background(Color.glazed.opacity(page.home ? 0.85 : 0.45), in: Arch(rise: 0.42, corner: 10))
                        .overlay { Arch(rise: 0.42, corner: 10).strokeBorder(at == picked ? Color.brick : Color.cobalt.opacity(0.4), lineWidth: at == picked ? 3 : 1.5).allowsHitTesting(false) }
                    if page.golden { Image(systemName: "crown.fill").font(.of(.caption2)).foregroundStyle(Color.brick).offset(x: 26 * Machine.scale, y: -26 * Machine.scale) }
                }
                Paws(found: page.kittens, spacing: 2, onCeramic: true).font(.of(.caption2))
            }
            .frame(maxWidth: .infinity)
            .opacity(page.home ? 1 : 0.75)
        }
        .buttonStyle(Bare())
        .accessibilityLabel(LocalizedStringKey(page.place.name))
    }

    private func detail(_ page: Album.Page) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Text(LocalizedStringKey(page.place.name)).font(.of(.headline))
                if page.complete {
                    Label(LocalizedStringKey(AlbumText.everything), systemImage: "checkmark.seal.fill")
                        .font(.of(.footnote).bold()).foregroundStyle(Color.brick)
                }
            }
            if page.home {
                Text(LocalizedStringKey(page.place.souvenir)).font(.of(.title3).bold()).foregroundStyle(Color.brick)
            } else {
                Text(LocalizedStringKey(AlbumText.notYet)).font(.of(.title3).bold()).opacity(0.7)
                Text(LocalizedStringKey(AlbumText.comeHome)).font(.of(.footnote)).multilineTextAlignment(.center).opacity(0.85)
            }
            HStack(spacing: 16) {
                fact("pawprint.fill", .ginger, "\(page.found)/3", AlbumText.kittens)
                fact("flame.fill", .brick, "\(page.lanterns)/\(page.place.lanterns)", "lanterns")
                fact("circle.fill", .pomegranate, "\(page.poms)", "pomegranates")
                if let time = page.time { fact("stopwatch.fill", .clay, clock(time), "time") }
                if page.golden { fact("crown.fill", .brick, "", "Golden pomegranate") }
            }
            .font(.of(.footnote).bold()).monospacedDigit()
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(Color.glazed.opacity(0.55), in: .rect(cornerRadius: 18))
        .animation(.spring(duration: 0.3, bounce: 0.25), value: picked)
    }

    private func fact(_ sign: String, _ color: Color, _ value: String, _ name: String) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: sign).foregroundStyle(color)
                if !value.isEmpty { Text(verbatim: value) }
            }
            Text(LocalizedStringKey(name)).font(.of(.caption2)).opacity(0.8)
        }
    }

    // MARK: the small secrets

    private var secretList: some View {
        let all = Album.secrets, count = (all.count + perPage - 1) / perPage
        let here = min(page, count - 1), shown = Array(all.dropFirst(here * perPage).prefix(perPage))
        return VStack(spacing: 8) {
            ForEach(shown) { secret in row(secret) }
            if count > 1 {
                HStack(spacing: 18) {
                    Button { page = max(0, here - 1) } label: { Image(systemName: "chevron.backward") }
                        .buttonStyle(Round()).disabled(here == 0).opacity(here == 0 ? 0.4 : 1)
                        .accessibilityLabel(LocalizedStringKey(AlbumText.earlier))
                    Text(verbatim: "\(here + 1)/\(count)").font(.of(.footnote).bold()).monospacedDigit()
                    Button { page = min(count - 1, here + 1) } label: { Image(systemName: "chevron.forward") }
                        .buttonStyle(Round()).disabled(here == count - 1).opacity(here == count - 1 ? 0.4 : 1)
                        .accessibilityLabel(LocalizedStringKey(AlbumText.more))
                }
            }
        }
    }

    private func row(_ secret: Album.Secret) -> some View {
        let found = save.has(secret.id)
        return HStack(alignment: .center, spacing: 12) {
            Image(systemName: found ? secret.sign : "questionmark")
                .font(.system(size: 20 * Machine.scale))
                .foregroundStyle(found ? Color.brick : Color.cobalt.opacity(0.4))
                .frame(width: 44 * Machine.scale, height: 50 * Machine.scale)
                .background(Color.glazed.opacity(found ? 0.85 : 0.45), in: Arch(rise: 0.42, corner: 9))
            VStack(alignment: .leading, spacing: 2) {
                if found {
                    Text(LocalizedStringKey(secret.name)).font(.of(.headline))
                    if secret.id == Courtyard.secret, let seconds = save.album?.courtyardBest {
                        let time = String(format: "%.1f", seconds)
                        Text("Best return: \(time) s").font(.of(.footnote)).monospacedDigit()
                    } else {
                        Text(LocalizedStringKey(secret.note)).font(.of(.footnote)).opacity(0.9)
                    }
                } else {
                    Text(LocalizedStringKey(AlbumText.notYet)).font(.of(.headline)).opacity(0.7)
                    Text(LocalizedStringKey(secret.hint)).font(.of(.footnote)).opacity(0.85)
                }
            }
            Spacer()
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(Color.glazed.opacity(0.55), in: .rect(cornerRadius: 18))
    }
}
