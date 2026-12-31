// winding.js : courses of the app that differ from the web game's. The same builder and rules; another line through the real houses, and another order of things.
// Idan, Dec 30: from point to point, but not in a straight and banal line. export.js and course.js run it in the page before a place opens.
// `line` goes over real roofs and lanes of the open map (metres, as in g/c<number>.json); `build` is written as in world.js.
module.exports = async function winding() {
  const {LEVELS} = await import('./world.js'), {loadPlace} = await import('./city.js');
  const OURS = {
    // Nahlaot: down the first row, over a lane and back, round the courtyard, up by awnings to a high roof with the whole neighbourhood in view, and down again
    1: {line: [[60, 124], [65, 160], [92, 180], [96, 212], [64, 232], [70, 262], [108, 252], [118, 216], [146, 204], [152, 236], [180, 230], [178, 192], [208, 182], [214, 150], [244, 168], [238, 204], [206, 212], [214, 246], [200, 285]], build(b) {
      b.roof(0, 13, {tree: 1, bloom: -1}).roof(3.6, 9, {lamp: 1, dy: .6, sign: 1}).tile(9, 3.4).roof(.6, 9, {kit: -1, bloom: 1})                       // a slide into the first lane
        .roof(3.6, 7, {dy: .8, pots: 1}).awn(1.4).roof(.25, 8, {dy: 3.4, lamp: -1}).awn(1.2).roof(.25, 9, {dy: 3.2, sign: 1, pic: 'cat'})               // up twice by awnings
        .line(30, 6.2).roof(0, 9, {lamp: -1, bloom: 1})                                                                                                // the long rope over the lanes
        .roof(3.4, 6, {pots: 1}).roof(3.4, 6, {dy: .7}).roof(3.4, 6, {dy: -.6, lamp: 1}).climb(8, 3.8, {pots: 1})                                      // small roofs in a zigzag, then steps
        .tile(10, 3.8).roof(.6, 9, {lamp: 1, secret: -1, sign: 1}).roof(3.8, 7, {kit: 1})
        .awn(1.4).roof(.25, 8, {dy: 3.6, bloom: -1}).climb(8, 3.6, {lamp: -1}).line(28, 6.4).roof(0, 9, {bloom: 1, sign: 1})                           // the highest roof, and the second rope from it
        .roof(3.6, 6, {pots: 1}).roof(3.6, 6, {dy: .8, lamp: -1}).tile(9, 3.4, .8).roof(.6, 9, {tree: -1, sign: 1})
        .climb(8, 3.8, {bloom: -1}).roof(3.6, 7, {pic: 'pom'}).awn(1.4).roof(.25, 8, {dy: 3.4, lamp: 1, kit: -1}).tile(9, 3.6, .8).roof(.6, 8, {pots: 1})
        .roof(3.6, 7, {bloom: -1, lamp: 1}).fill(16).home(4.2, {});
    }},
  };
  for (const n in OURS) { LEVELS[n].build = OURS[n].build; (await loadPlace(+n)).guide = OURS[n].line; }
};
