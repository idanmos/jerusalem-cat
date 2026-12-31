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
    // The Old City: in and out of the courts of the Jewish Quarter, straight on over the covered markets as they are, round behind them, and up along the Via Dolorosa
    7: {line: [[1700, 1150], [1712, 1120], [1742, 1108], [1752, 1080], [1730, 1058], [1704, 1040], [1698, 1010], [1722, 990], [1752, 978], [1758, 950], [1736, 930], [1708, 912], [1708, 884], [1734, 866], [1739, 840], [1738, 800], [1734, 750], [1734, 705], [1718, 680], [1728, 652], [1758, 644], [1776, 620], [1806, 614], [1820, 590], [1850, 582], [1854, 554], [1836, 536], [1838, 508]], build(b) {
      const souk = {skin: 'souk'};
      b.roof(0, 11, {lamp: 1, tree: 1}).roof(3.8, 9, {}).roof(3.6, 7, {dome: -1, pots: 1}).awn(1.4).roof(.25, 9, {dy: 3.2, sign: 1, lamp: -1}).awn(1.2).roof(.25, 9, {dy: 3, dome: 1}) // up twice by awnings, among the domes
        .line(30, 6).roof(0, 9, {lamp: -1}).roof(3.6, 6, {dy: .7, pots: 1}).roof(3.6, 6, {dy: -.6, dome: 1, kit: -1}).climb(8, 3.6, {pots: 1}).slide(10, 3.4).roof(.6, 9, {bloom: 1, sign: 1})
        .roof(3.8, 8, {dome: -1}).climb(9, 3.4, {lamp: 1}).roof(3.6, 8, {dome: 1, secret: 1}).line(27, 5.4).roof(0, 9, {tree: 1})
        .fill(430, [(b) => b.roof(3.6, 7, {lamp: -1, sign: 1}), (b) => b.awn(1.4).roof(.25, 8, {dy: 3.2, dome: -1}), (b) => b.roof(3.6, 6, {dy: .8, pots: 1}), (b) => b.slide(9, 3.2).roof(.6, 9, {dome: 1}), (b) => b.roof(3.8, 9, {bloom: -1, lamp: 1})], 30)
        .line(26, 3.4).roof(0, 15, souk).roof(3.8, 12, {...souk, dy: .6}).roof(3.8, 9, {...souk, lamp: 1, dome: -1}).awn(1.4).awn(1.8, {dy: 1.4}).roof(.25, 14, {...souk, dy: 2.6}).roof(4, 10, {...souk, kit: 1}).slide(10, 3.4).roof(.5, 14, souk) // the markets
        .fill(262, [(b) => b.roof(3.8, 12, {...souk, dy: .5}), (b) => b.roof(3.8, 9, {...souk, lamp: 1}), (b) => b.roof(4, 9, {dome: 1, sign: 1}), (b) => b.awn(1.4).roof(.25, 12, {...souk, dy: 2.8})], 30)
        .roof(4, 9, {sign: 1, bloom: -1, lamp: -1}).roof(3.6, 7, {dy: .7}).awn(1.4).roof(.25, 9, {dy: 3.4, kit: 1, tree: -1}).line(28, 5.8).roof(0, 9, {dome: 1, secret: -1}).climb(9, 3.4, {pots: 1}).slide(9, 3.4).roof(.6, 9, {})
        .fill(50, [(b) => b.roof(3.6, 7, {lamp: 1, sign: 1}), (b) => b.roof(3.6, 6, {dy: .8, pots: 1}), (b) => b.awn(1.4).roof(.25, 8, {dy: 3, dome: -1}), (b) => b.roof(3.8, 9, {})], 30).climb(9, 3.2, {}).home(4, {});
    }},
    // Yemin Moshe: up and down between its rows of houses, one behind another on the slope under the windmill, then along Mishkenot Sha'ananim and through the garden as it was
    5: {line: [[1150, 1128], [1154, 1160], [1172, 1184], [1180, 1212], [1172, 1246], [1150, 1268], [1140, 1296], [1118, 1314], [1120, 1346], [1142, 1362], [1166, 1376], [1194, 1384], [1204, 1410], [1194, 1438], [1168, 1450], [1140, 1448], [1128, 1464], [1135, 1480], [1141, 1484], [1146, 1490], [1150, 1498], [1154, 1507], [1159.5, 1520], [1160.5, 1574], [1170, 1605], [1200, 1625], [1232, 1630], [1252, 1640]], build(b) {
      const G = {clr: 1.5};
      b.terrace(0, 13, {...G, tree: 1}).terrace(3.6, 9, {...G, lamp: 1}).terrace(3.6, 9, G).awn(1.4).terrace(.25, 9, {...G, dy: .5, kit: 1})
        .climb(9, 3.8, {pots: 1}).roof(3.6, 9, {bloom: 1, sign: 1}).awn(1.4).roof(.25, 8, {dy: 3, lamp: -1}).tile(9, 3.4).roof(.6, 9, {bloom: -1}).roof(3.6, 7, {dy: .6, pots: 1})
        .roof(3.6, 7, {lamp: 1}).climb(8, 3.4, {bloom: 1}).line(28, 5).roof(0, 9, {tree: 1, secret: -1})
        .awn(1.4).roof(.25, 8, {dy: 3.2, sign: 1}).roof(3.6, 6, {dy: .7, lamp: 1}).roof(3.6, 6, {dy: -.6, pots: 1}).awn(1.4).roof(.25, 8, {dy: 3.2, bloom: -1}).tile(9, 3.4).roof(.6, 9, {lamp: -1, kit: -1}).climb(9, 3.4, {pots: 1}).line(27, 5.2).roof(0, 9, {bloom: 1, sign: 1})
        .until(206, [(b) => b.roof(3.6, 7, {lamp: 1}), (b) => b.awn(1.4).roof(.25, 8, {dy: 3, bloom: 1}), (b) => b.roof(3.8, 9, {pots: 1}), (b) => b.tile(9, 3.4).roof(.6, 9, {lamp: -1})])
        // the long roof of Mishkenot Sha'ananim
        .roof(3.8, 11, {skin: 'mishkenot', quiet: 1}).until(133, [(b) => b.roof(0, 16, {skin: 'mishkenot'})])
        .cable(26, 1.5).terrace(0, 13, {...G, lamp: 1}).terrace(3.8, 16, G).until(62, [(b) => b.terrace(3.6, 9, G), (b) => b.terrace(3.8, 16, G)])
        .terrace(3.6, 10, {...G, kit: 1, lamp: -1}).terrace(3.6, 9, {...G, secret: 1}).awn(1.4).terrace(.25, 15, G).home(3.8, G);
    }},
  };
  for (const n in OURS) { LEVELS[n].build = OURS[n].build; (await loadPlace(+n)).guide = OURS[n].line; }
};
