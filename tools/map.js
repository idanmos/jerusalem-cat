// map.js [name of a screen] : the map as five screens show it. Writes tools/map.json, which tools/screens.html?s=map lays under the real buttons, and
// tells how far each pin is from its closest neighbour when it is chosen, in widths of a pin (under .8 they lie on each other)
const {chromium} = require('playwright'), fs = require('fs');
const SIZES = {'iPhone': [402, 740], 'small phone': [320, 520], 'Xiaomi': [360, 700], 'on its side': [740, 340], 'tablet': [768, 960]};
process.on('unhandledRejection', (e) => { console.log('ERR', e); process.exit(1); });
(async () => {
  const b = await chromium.launch(), file = __dirname + '/map.json', only = process.argv[2];
  for (const [name, [w, h]] of Object.entries(SIZES)) {
    if (only && only !== name) continue;
    const p = await b.newPage({viewport: {width: w, height: h}});
    p.on('pageerror', (e) => console.log('ERR', e.message));
    await p.addInitScript(() => { window.__stay = window.__hold = window.__nodraw = 1; localStorage.setItem('goldroofs.1', JSON.stringify({v: 3, ctl: 2, done: {4: {t: 65, k: 3}, 0: {t: 70, k: 7, s: true}}, taught: 2, mute: true, pace: 2})); });
    await p.goto('http://localhost:8123/');
    await p.waitForFunction('window.__ready');
    const seen = await p.evaluate(() => {
      __game.toMap();
      const pins = [...document.querySelectorAll('.pin')], far = [], look = () => { for (let i = 0; i < 160; i++) __game.frame(1 / 60); return pins.map((q) => q.style.transform.match(/-?[\d.]+/g).map(Number)); };
      pins.forEach((q, i) => { q.onclick(); const at = look(), [x, y, k] = at[i], d = Math.min(...at.map(([a, c], j) => (j === i ? 1e9 : Math.hypot(a - x, c - y)))); far.push([q.getAttribute('aria-label').split(',')[0], +(d / 66 / k).toFixed(2)]); });
      pins.at(-1).onclick(); look();
      return {far, pins: document.querySelector('#pins').innerHTML, texts: Object.fromEntries(['mN', 'mD', 'mS', 'go'].map((id) => [id, document.querySelector('#' + id).innerHTML]))};
    });
    console.log(name, seen.far.filter(([, d]) => d < 1.3).map((q) => q.join(' ')).join(' | ') || 'all pins are apart');
    await p.evaluate(() => { window.__nodraw = 0; __game.frame(.001); __game.frame(.001); });
    const shot = `${require('os').tmpdir()}/map-${w}.png`;
    await p.screenshot({path: shot});
    const {createCanvas, loadImage} = require('@napi-rs/canvas'), c = createCanvas(w, h);
    c.getContext('2d').drawImage(await loadImage(shot), 0, 0, w, h);
    const pic = c.toBuffer('image/jpeg', 60);
    const all = fs.existsSync(file) ? JSON.parse(fs.readFileSync(file)) : {};
    all[name] = {pins: seen.pins, texts: seen.texts, pic: 'data:image/jpeg;base64,' + pic.toString('base64')};
    fs.writeFileSync(file, JSON.stringify(all));
    await p.close();
  }
  await b.close();
})();
