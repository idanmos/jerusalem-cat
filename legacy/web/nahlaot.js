// Nahlaot: the shared courtyards the quarters were built around. From written sources: a well in the middle of each, closed
// with a lid today, children around it and washing hung out to dry. The courtyards are those of the map; the look of the
// wells, the benches and the lines is an estimate.
import {kit, STONE, PALE, DARK, SLATE} from './landmark.js';

const CLOTHES = [0xf4efe4, 0x9fb7c8, 0xd9b36a, 0xf7f3ea, 0xb5533f, 0xe8dcc2, 0x5f7f79];

export function nahlaot(B, ground, {wells}) {
  const {site} = kit(B, ground);
  for (const [x, z, turn] of wells) {
    const {box, drum} = site(x, z, turn);
    drum(0, -.4, 0, 2.3, 2.3, .55, PALE, 'ashlar', 8); // a step all around
    drum(0, .15, 0, 1.05, .95, .85, STONE, 'ashlar', 8);
    drum(0, 1, 0, 1.12, 1.12, .16, PALE, 'plaster', 8);
    drum(0, 1.16, 0, .72, .72, .07, SLATE, 'bronze');
    box(0, 1.23, 0, .5, .05, .09, DARK, 'bronze');
    for (const s of [-1, 1]) { // stone benches
      box(s * 4.4, .36, 0, .55, .12, 2.4, PALE, 'plaster');
      for (const pz of [-.85, .85]) box(s * 4.4, -.2, pz, .42, .58, .3, STONE);
    }
    for (const px of [-3.6, 3.6]) box(px, -.3, 6, .09, 2.7, .09, SLATE, 'bronze');
    box(0, 2.25, 6, 7.2, .02, .02, DARK, 'plain');
    CLOTHES.forEach((color, i) => { const tall = [.9, .7, 1.1][i % 3]; box(-2.9 + i * .97, 2.25 - tall, 6, .72, tall, .03, color, 'linen'); });
  }
}
