# The shapes tool (plan step 2.2, first part)

Not built yet. This is the design, so that whoever wires the build does not have to work it out
again. The conversion itself is already written and tested: `Pack` in
`app/src/main/kotlin/com/idanmoshe/jerusalemcat/Pack.kt` reads a pack and makes, a piece at a
time, the 40-byte points and the short-or-int indices Filament takes. The tool is only a shell
round it: read a file, write a file. It must not grow a second copy of the quaternion sum.

## What it is for

The phone should not do this sum for a million points while a place opens, and should not hold a
place twice over: squeezed, then open, then converted. The build does it once, on a computer,
and the app opens a piece at a time out of the converted file, hands it to Filament and lets it
go.

Until the tool is wired, the app can do the same work itself with `Pack` on the squeezed file
from `ios/Data/Places`. That is the way to get course 1 standing in grey first; the tool is an
optimisation with the same output, not a different shape.

## In and out

In: `ios/Data/Places/<n>.mesh` (and later `.things`, and the city), squeezed with bare deflate,
never copied into `android/` by hand. The build reads them where they are, as it already reads
the courses.

Out, one file a place, into the build's assets beside the courses. The layout is the pack's own,
with two changes, so that the app's reader stays one reader:

- the magic is `CAT2`, so a converted file can never be mistaken for a pack;
- a point is the 40 bytes `Pack.points` makes (place, quaternion as 4 normalized shorts, uv0,
  colour, uv1) instead of 44, and an index is a short where the piece has at most 65,536 points
  and an int where it has more, which the head's point count already tells the reader.

Heads are otherwise the same 64 bytes, in the same order, with first point and first index still
counted in points and indices, not bytes. So `Pack` needs one word more than it has: which of
the two point sizes the file holds, taken from the magic. Everything else (material and
closeness from the name, corners for the box, shadow rule) is unchanged.

Whether the converted file is squeezed again is a build choice, and it trades size against
opening a piece at a time: squeezed, it must be opened whole (or streamed, and the indices sit
after all the points, so a stream cannot give a piece its indices when it reaches its points);
as it stands, a piece can be read by seeking, and the APK's own zip squeezes it for the
download unless the asset is marked `noCompress` for mapping. Start as it stands, measure the
APK and the opening time on the 15C, then decide. Nahlaot open is 47 MB as a pack and about
40 MB converted (0.88 M points of 40 bytes, indices mostly shorts), so this choice is the size
of the app, not a detail.

## Wiring, when it is done

- A Gradle task in `app/build.gradle.kts`, beside `copyCourses`, that runs the tool for the
  places the build carries and puts the results in the shared-assets folder. A place that is not
  built yet is skipped by name, as `Site.ready` does on the iPhone.
- The tool itself is a `main` that takes an in path and an out path and calls `Pack`. It needs
  `Pack.kt` and `play/Maths.kt` (for `V3`) compiled for the build machine, with no Android and
  no Filament in them, which is why `Pack` has none. How that compilation is arranged (a small
  JVM source set, or `kotlinc` from the workflow) is the wiring lane's choice; either way the
  same two files, not copies.
- The build fails if the tool fails. A pack that does not parse, or an index past its piece, is
  a broken place and should stop the build, not reach a phone.
- Deterministic: same pack in, same bytes out. Pieces in the pack's order, no timestamps in the
  file.

## Checking it

- `PackTest.everyPointOfTheFourCoursesTurnsBackWithinTwoDegrees` already checks the conversion
  against the real packs in CI. The tool adds one check of its own: convert, read back, and the
  pieces, counts, corners and bytes are the ones `Pack` makes from the pack directly.
- Counts printed a place (pieces, points, triangles, bytes in and out), so a place that quietly
  halves is seen in the build log.
