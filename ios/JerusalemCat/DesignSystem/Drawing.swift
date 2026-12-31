import SwiftUI

/// Small pictures of our own for the buttons. Each line is a closed shape on a field of 100 by 100: a smooth curve goes through its points,
/// "!" marks a sharp corner, and a shape inside another is a hole. Fill them with the even-odd rule.
enum Drawing: Shape {
    case leap, meow, scratch, push, nap, home, pomegranate, yarn

    func path(in rect: CGRect) -> Path {
        Path { path in
            for shape in shapes {
                let points = shape.split(separator: " ").map { word in
                    let sharp = word.hasSuffix("!"), xy = word.dropLast(sharp ? 1 : 0).split(separator: ",").compactMap { Double($0) }
                    return (at: CGPoint(x: rect.minX + xy[0] / 100 * rect.width, y: rect.minY + xy[1] / 100 * rect.height), sharp: sharp)
                }
                path.move(to: points[0].at)
                for i in points.indices {
                    let n = points.count, before = points[(i + n - 1) % n].at, a = points[i], b = points[(i + 1) % n], after = points[(i + 2) % n].at
                    path.addCurve(to: b.at,
                                  control1: a.sharp ? a.at : CGPoint(x: a.at.x + (b.at.x - before.x) / 6, y: a.at.y + (b.at.y - before.y) / 6),
                                  control2: b.sharp ? b.at : CGPoint(x: b.at.x - (after.x - a.at.x) / 6, y: b.at.y - (after.y - a.at.y) / 6))
                }
                path.closeSubpath()
            }
        }
    }

    private var shapes: [String] {
        switch self {
        case .leap: [ // a cat in a leap
            "93,31 88,22 85,19! 84,8! 77,15 71,7! 69,20 60,27 46,31 33,37 25,41 15,37 9,27 9,15 5,11 2,17 3,31 10,44 21,51 23,57 15,67 5,77 3,83 8,86 17,80 29,71 40,64 52,60 61,58 69,67 80,73 90,74 94,70 89,66 79,61 76,53 78,45 87,41 92,37"]
        case .meow: [ // a cat that calls
            "9,14! 26,21 36,19 46,21 63,14! 66,38 66,56 56,74 36,81 16,74 6,56 6,38",
            "27,44 26,48 23,50 20,48 19,44 20,40 23,38 26,40",
            "53,44 52,48 49,50 46,48 45,44 46,40 49,38 52,40",
            "27,59 36,56 45,59 43,69 36,73 29,69",
            "77,37! 80,43 82,50 82,58 80,65 77,71! 72,68! 75,63 76,57 76,51 75,45 72,40!",
            "88,30! 92,39 95,49 95,59 92,69 88,78! 83,75! 87,67 89,58 89,50 87,41 83,33!"]
        case .scratch: [ // a paw and its scratches
            "67,36 62,45 50,49 38,45 33,36 38,27 50,23 62,27",
            "31,24 31,30 27,34 22,34 17,28 17,22 21,18 26,18",
            "48,11 47,18 42,21 37,19 34,13 35,6 40,3 45,5",
            "66,13 63,19 58,21 53,18 52,11 55,5 60,3 65,6",
            "83,28 78,34 73,34 69,30 69,24 74,18 79,18 83,22",
            "30,58! 34,57 35,75 31,94! 27,75",
            "48,58! 52,58 54,76 50,96! 46,76",
            "66,58! 70,57 73,75 69,94! 65,75"]
        case .push: [ // a flower pot that tips over
            "38,26! 83,38! 80,49! 74,48! 60,86! 34,79! 40,39! 35,37!",
            "62,28! 64,14 76,5 84,3! 82,14 74,24 66,29!",
            "58,26! 52,14 42,8 34,8! 38,18 46,23 54,25!",
            "16,96! 13,89 11,82 9,75 9,68 10,61! 16,62! 15,68 15,75 16,81 18,87 21,92!"]
        case .nap: [ // a cat asleep
            "5,74 9,56 24,43 44,41 58,46 61,34! 70,42 77,42 85,33! 88,47 94,60 91,74 80,84 50,87 18,86",
            "70,60! 76,64 82,60! 82,63 76,67 70,63!",
            "20,72! 36,78 56,72 60,66! 62,72 52,80 36,84 22,79!",
            "20,8! 38,8! 38,13! 28,25! 38,25! 38,30! 20,30! 20,25! 30,13! 20,13!",
            "45,2! 57,2! 57,6! 51,13! 57,13! 57,17! 45,17! 45,13! 51,6! 45,6!"]
        case .home: [ // a house of the lanes, its door open
            "50,9! 93,45! 88,51! 82,46! 82,91! 18,91! 18,46! 12,51! 7,45!",
            "39,91! 39,64! 42,57 50,53 58,57 61,64! 61,91!"]
        case .pomegranate: [ // with its crown
            "37,5! 45,14! 50,4! 55,14! 63,5! 61,24! 78,31 90,46 91,63 81,82 65,93 50,95 35,93 19,82 9,63 10,46 22,31 39,24!",
            "25,48 32,41 36,42 34,48 29,55 27,63 23,64 21,57"]
        case .yarn: [ // a ball to play with
            "47,8 74,19 86,46 74,73 47,84 20,73 8,46 20,19",
            "27,20! 46,33 58,52 63,78! 56,80! 51,56 40,40 21,26!",
            "50,13! 66,27 76,44 81,60! 83,50! 78,35 69,22 58,14!",
            "12,38! 25,49 35,64 40,82! 33,80! 28,68 19,54 10,46!",
            "41,87! 60,91 77,88 92,78! 96,84! 80,95 60,98 40,94!"]
        }
    }
}
