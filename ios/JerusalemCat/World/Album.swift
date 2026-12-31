import Foundation
import simd

/// The album: what was found in each place, and the small secrets of the free roaming.
///
/// A place's page is read out of what the save already keeps (`Save.Place`), so a save from
/// before the album opens with its pages already filled. Coming home from a place keeps its
/// souvenir, as in the web game's album; the golden pomegranate, the kittens, the lanterns,
/// the pomegranates and the best time stand beside it.
///
/// The secrets of the free roaming are kept by name in the save (`Save.album`), found once
/// and never lost. Some are found by walking to a corner of the roaming as it is built
/// today (`Data/Life.json`: the start, the rugs, the cushion, the pot, the golden roof);
/// the rest by deeds. Their two lines are about Nahlaot as a whole, checked against the
/// Jerusalem Municipality's page on the neighbourhood
/// (https://www.jerusalem.muni.il/en/neighborhoods/nahlaot/about/ , read Dec 31, 2026):
/// they do not claim that a corner of the game is the named neighbourhood in the line.
/// Which real corner is which is not known yet, and is not invented here: collecting ten
/// real corners with a source and a place on the map is still step 6 of
/// docs/free-roaming.md, to bring to Idan.
///
/// Every word a player sees is a key: the English here, the Hebrew in
/// Localizable.xcstrings. A key that is not in the catalog yet shows its English, so the
/// album works before its texts land.
enum Album {
    /// One place of the visit, and what is kept from it.
    struct Place: Identifiable {
        let number: Int            // the place's number in the web game, as in the save
        let name, souvenir: String // keys; both already in the catalog, from Data/City.json
        let lanterns: Int          // in all, counted in Data/Courses/<number>.json
        let sign: String           // a system sign, until lane A draws the tiles
        var id: Int { number }
    }

    /// In the order of a visit (`Save.order`).
    static let places: [Place] = [
        Place(number: 4, name: "Jaffa Street", souvenir: "The light rail", lanterns: 18, sign: "tram.fill"),
        Place(number: 0, name: "Mahane Yehuda", souvenir: "A crate of oranges", lanterns: 14, sign: "basket.fill"),
        Place(number: 1, name: "Nahlaot", souvenir: "A key to a house in Nahlaot", lanterns: 15, sign: "key.fill"),
        Place(number: 9, name: "Sacher Park", souvenir: "A barbecue in Sacher Park", lanterns: 8, sign: "tree.fill"),
        Place(number: 2, name: "Ramparts Walk", souvenir: "A Jerusalem bagel", lanterns: 18, sign: "shield.fill"),
        Place(number: 7, name: "Old City", souvenir: "A finjan of coffee", lanterns: 17, sign: "cup.and.saucer.fill"),
        Place(number: 5, name: "Yemin Moshe", souvenir: "The windmill", lanterns: 15, sign: "fanblades.fill"),
        Place(number: 8, name: "Mount Scopus", souvenir: "A book from the library", lanterns: 13, sign: "book.fill"),
        Place(number: 3, name: "Gazelle Valley", souvenir: "A mountain gazelle", lanterns: 18, sign: "leaf.fill"),
        Place(number: 10, name: "Biblical Zoo", souvenir: "Noah’s Ark", lanterns: 16, sign: "sailboat.fill"),
        Place(number: 6, name: "Ein Karem", souvenir: "A jug of water from the spring", lanterns: 16, sign: "drop.fill"),
        Place(number: 11, name: "Evening in Mahane Yehuda", souvenir: "A lamp from the market", lanterns: 14, sign: "lightbulb.fill"),
    ]

    /// One page of the album, filled from the save.
    struct Page: Identifiable {
        let place: Place
        let record: Save.Place?
        var id: Int { place.number }
        var home: Bool { record?.time != nil }              // the souvenir is kept
        var time: Double? { record?.time }
        var kittens: Int { record?.kittens ?? 0 }           // one bit for each of the three
        var found: Int { record?.found ?? 0 }
        var lanterns: Int { record?.lanterns ?? 0 }
        var poms: Int { record?.poms ?? 0 }
        var golden: Bool { record?.golden ?? false }
        /// Everything there was to find in this place was found.
        var complete: Bool { home && found == 3 && lanterns >= place.lanterns && golden }
    }

    static func pages(_ save: Save) -> [Page] { places.map { Page(place: $0, record: save.places[$0.number]) } }
    static func kept(_ save: Save) -> Int { pages(save).filter(\.home).count }

    // MARK: the free roaming

    /// What the free roaming keeps between visits. Every field may be missing in the file,
    /// so an older or a newer save still opens; a secret's name is kept even if this build
    /// does not know it yet, so it is never found twice.
    struct Roaming: Codable, Equatable {
        var kittens = 0            // one bit for each of the three lost kittens
        var golden = false         // the golden pomegranate up high
        var poms = 0               // the most pomegranates gathered in one visit
        var spots = 0              // one bit for each corner a cat plays with
        var courtyardBest: Double?
        var secrets: Set<String> = []

        init() {}
        init(from decoder: Decoder) throws {
            let box = try decoder.container(keyedBy: CodingKeys.self)
            kittens = try box.decodeIfPresent(Int.self, forKey: .kittens) ?? 0
            golden = try box.decodeIfPresent(Bool.self, forKey: .golden) ?? false
            poms = try box.decodeIfPresent(Int.self, forKey: .poms) ?? 0
            spots = try box.decodeIfPresent(Int.self, forKey: .spots) ?? 0
            courtyardBest = try box.decodeIfPresent(Double.self, forKey: .courtyardBest)
            secrets = try box.decodeIfPresent(Set<String>.self, forKey: .secrets) ?? []
        }
    }

    /// A small secret: a corner found by walking, or a deed. `at` is where it is found in
    /// the free roaming's own metres; a deed has no place.
    struct Secret: Identifiable {
        let id: String             // kept in the save; never changes
        let name, note, hint: String
        let sign: String
        let at: V3?
        var reach: Float = 3
    }

    static let pomegranates = 51   // in the free roaming, counted in Data/Life.json

    static let secrets: [Secret] = [
        Secret(id: "courtyard", name: "A quiet courtyard",
               note: "Nahlaot is a block of small courtyard neighborhoods, most of them between Agrippas and Bezalel streets.",
               hint: "Stay a moment in a courtyard", sign: "house.fill", at: [-4, 0, 6]),
        Secret(id: "cistern", name: "Water under the stones",
               note: "In Even Yisrael the courtyard held the water cisterns, the mikveh and the oven. It was founded in 1875 by 53 families.",
               hint: "Follow the lanes to the far end of the neighborhood", sign: "drop.fill", at: [9.296, -0.293, 41.547]),
        Secret(id: "names", name: "A name of its own",
               note: "Every small neighborhood in Nahlaot has its own name. Many begin with Nachalat, and that is probably where the name Nahlaot comes from.",
               hint: "Rest where a rug lies in the lane", sign: "signpost.right.fill", at: [26.458, -0.228, -0.985]),
        Secret(id: "montefiore", name: "Two for Montefiore",
               note: "Ohel Moshe was the first Sephardi neighborhood here, built as a courtyard after Mazkeret Moshe. Both carry the name of Moses Montefiore.",
               hint: "Nap at the edge of the lanes", sign: "moon.fill", at: [41.373, -0.297, 7.598]),
        Secret(id: "seventy", name: "Seventy houses",
               note: "Beit Yaakov began in 1877. Its name recalls the seventy souls of Jacob’s house, and seventy houses were meant to stand there.",
               hint: "Scratch a rug at the edge of the lanes", sign: "house.lodge.fill", at: [-28.502, 0.078, -11.521]),
        Secret(id: "roof", name: "Above the lanes",
               note: "From a roof the lanes fall away below. Nahlaot’s neighborhoods were built from the late 1800s to the middle of the 1900s.",
               hint: "Climb high, where something golden waits", sign: "crown.fill", at: [-23.304, 10.786, 8.649], reach: 2.5),
        Secret(id: "kittens", name: "Three lost kittens",
               note: "All three kittens of the free roaming were found by ear, and they follow along.",
               hint: "Listen for small calls in the lanes", sign: "pawprint.fill", at: nil),
        Secret(id: "neighbours", name: "Known by the neighbours",
               note: "A neighbour who has met the cat twice knows it from farther away.",
               hint: "Let the neighbours meet you more than once", sign: "person.2.fill", at: nil),
        Secret(id: "pomegranates", name: "Every pomegranate",
               note: "All 51 pomegranates of the free roaming, gathered in one visit.",
               hint: "Pomegranates hide high and low", sign: "circle.fill", at: nil),
        Secret(id: "corners", name: "A cat’s own corners",
               note: "A rug to scratch, a pot to push and a cushion for a nap: every corner was tried.",
               hint: "Try what each corner is for", sign: "sofa.fill", at: nil),
        Secret(id: Courtyard.secret, name: "Two sets of pawprints",
               note: "The rooftop kitten followed you home.",
               hint: "Meow in the starting courtyard, find the rooftop kitten and return together.", sign: "pawprint.fill", at: nil),
    ]

    /// The secrets whose corner the cat stands in now. Height counts, so the roof secret
    /// is not found from the lane below it.
    static func nearby(_ at: V3) -> [Secret] {
        secrets.filter { secret in
            guard let corner = secret.at else { return false }
            return abs(at.y - corner.y) < 1.6 && simd_length(V2(at.x - corner.x, at.z - corner.z)) < secret.reach
        }
    }

    /// The deeds that are done, by what the roaming kept. `known` is how often each
    /// neighbour has met the cat (`Save.known`).
    static func earned(_ roaming: Roaming, known: [Int]) -> [Secret] {
        secrets.filter { secret in
            switch secret.id {
            case "kittens": return roaming.kittens & 0b111 == 0b111
            case "neighbours": return known.contains { $0 >= 2 }
            case "pomegranates": return roaming.poms >= pomegranates
            case "corners": return roaming.spots & 0b1111 == 0b1111
            default: return false
            }
        }
    }
}

/// The album's own words, as keys. The place names and souvenirs are already in the
/// catalog; these are the new ones, and their Hebrew goes beside them there.
enum AlbumText {
    static let album = "Album"
    static let places = "Places"
    static let secrets = "Small secrets"
    static let close = "Close the album"
    static let notYet = "Not found yet"
    static let comeHome = "Come home from this place to keep what was found there"
    static let everything = "Everything found"
    static let kittens = "kittens"
    static let earlier = "Earlier secrets"
    static let more = "More secrets"
}
