// node tools/pace.mjs : the detail level a phone settles on, for made-up phones. `cost` is milliseconds a frame takes at each level, `cap` the shortest frame the phone allows
import {Pace, firstLevel} from '../pace.js';
const PHONES = {
  'fast phone': [[9, 8, 7, 6, 5, 4], 16.7], 'low power mode': [[14, 12, 10, 8, 7, 5], 33.4], 'a bit slow': [[27, 21, 17, 14, 12, 8], 16.7],
  'very slow': [[120, 105, 90, 75, 65, 32], 8.3], 'slow, little to win': [[95, 92, 90, 88, 86, 60], 8.3], 'fast, 120 a second': [[8, 7, 6, 5, 5, 4], 8.3],
  'late even at the lightest': [[60, 50, 42, 34, 30, 26], 16.7], 'the processor is slow': [[28, 28, 27, 27, 27, 26], 16.7],
};
for (const [name, [cost, cap]] of Object.entries(PHONES)) {
  const way = [], pace = new Pace(0, (l) => way.push(`${t.toFixed(1)}s ${l}`));
  let t = 0;
  while (t < 60) { const dt = Math.max(cap, pace.gap * 1000, cost[pace.level] * (.9 + Math.random() * .2)) / 1000; t += dt; pace.frame(dt); }
  console.log(name.padEnd(20), 'level', pace.level, '|', way.join(', '), pace.gap ? '| an even 30' : '');
}
for (const chip of ['Mali-G52 MC2', 'Mali-G57 MC2', 'Mali-G715', 'Adreno (TM) 610', 'Adreno (TM) 740', 'Apple GPU', 'ANGLE (ARM, Mali-G52 MC2, OpenGL ES 3.2)', 'PowerVR Rogue GE8320']) console.log(chip, '->', firstLevel(chip, 8, true));
