import SwiftUI

/// Discoveries made while roaming. Historical course records stay in Save.
struct AlbumView: View {
    let game: Game
    private var save: Save { game.save }
    private func close() { game.sheet = nil }
    @State private var page = 0            // a page of secrets
    @Environment(\.room) private var room

    private var perPage: Int { room.low ? 4 : 5 }

    var body: some View {
        VStack(spacing: room.low ? 8 : 12) {
            head
            secretList
        }
        .padding(.horizontal, 18).padding(.vertical, room.low ? 12 : 16)
        .frame(maxWidth: (room.big ? 760 : 560) * Machine.scale)
        .ceramicCard(side: 20)
        .shadow(color: .black.opacity(0.45), radius: 24, y: 10)
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.night.opacity(0.6).ignoresSafeArea())
    }

    private var head: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(AlbumText.album)).font(.of(.title).bold())
                HStack(spacing: 12) {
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
