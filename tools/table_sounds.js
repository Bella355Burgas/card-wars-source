// The sounds of «Живой стол» (assets/table/*.ogg): eating, fizz, the rustle of a bag. All made here from
// noise, nothing recorded.  node tools/table_sounds.js   (needs ffmpeg)
// A crunch is what it is in the mouth: hundreds of tiny cracks, each a short ringing click, crowded at
// the bite and thinning out; then slower, duller chews behind closed lips.
const fs = require('fs'), path = require('path'), { execFileSync } = require('child_process');
const RATE = 44100, OUT = path.join(__dirname, '..', 'assets', 'table');
let seed = 1;
const rnd = (a = 0, b = 1) => { seed = (seed * 1664525 + 1013904223) >>> 0; return a + (b - a) * seed / 4294967296; };
const logr = (a, b) => a * Math.pow(b / a, rnd());
const make = sec => new Float32Array(Math.ceil(sec * RATE));

// One crack: a click ringing at f for `ms`, with a duller partner below it.
function crack(out, at, f, ms, amp) {
  const n = Math.floor(ms * 0.001 * RATE * 5), s = Math.floor(at * RATE), g = rnd(0.45, 0.7), p = rnd(0, 6.28);
  for (let i = 0; i < n && s + i < out.length; i++) {
    const t = i / RATE, e = Math.exp(-t / (ms * 0.001)) * Math.min(i / 6, 1);
    out[s + i] += amp * e * (Math.sin(6.2832 * f * t + p) * 0.6 + Math.sin(6.2832 * f * g * t) * 0.35 + rnd(-1, 1) * 0.5);
  }
}
// n cracks crowded at the start of `len` (more so the bigger `crowd`); few loud ones, many quiet.
function crackle(out, at, len, n, lo, hi, ms, amp, crowd = 2) {
  for (let i = 0; i < n; i++)
    crack(out, at + len * Math.pow(rnd(), crowd), logr(lo, hi), ms * rnd(0.5, 1.6), amp * Math.min(0.12 * Math.pow(rnd(0.02, 1), -0.7), 1));
}
// Noise between lo and hi Hz (two gentle poles each side), shaped by level(t).
function noise(out, at, len, lo, hi, amp, level) {
  let a = 0, b = 0, c = 0, d = 0;
  const kh = 1 - Math.exp(-6.2832 * hi / RATE), kl = 1 - Math.exp(-6.2832 * lo / RATE), s = Math.floor(at * RATE);
  for (let i = 0; i < len * RATE && s + i < out.length; i++) {
    a += kh * (rnd(-1, 1) - a); b += kh * (a - b); c += kl * (b - c); d += kl * (b - c - d);
    out[s + i] += amp * (b - c - d * 0.5) * level(i / RATE);
  }
}
function thump(out, at, f, ms, amp) {
  const s = Math.floor(at * RATE);
  for (let i = 0; i < ms * 0.006 * RATE && s + i < out.length; i++) {
    const t = i / RATE;
    out[s + i] += amp * Math.min(i / 60, 1) * Math.exp(-t / (ms * 0.001)) * Math.sin(6.2832 * f * t * (1 - t * 1.5));
  }
}
// A bubble coming up: a short tone that rises as it bursts.
function bloop(out, at, f, ms, amp) {
  const s = Math.floor(at * RATE); let p = 0;
  for (let i = 0; i < ms * 0.005 * RATE && s + i < out.length; i++) {
    const t = i / RATE, k = t / (ms * 0.005);
    p += 6.2832 * f * (1 + 0.9 * k * k) / RATE;
    out[s + i] += amp * Math.min(i / 90, 1) * Math.exp(-t / (ms * 0.001)) * Math.sin(p);
  }
}
// Fizz: tiny bubbles bursting, `rate(t)` a second, over their own soft hiss.
function fizz(out, at, len, rate, amp) {
  for (let t = 0; t < len;) {
    const r = Math.max(rate(t), 1);
    t += -Math.log(1 - rnd(0, 0.9999)) / r;
    crack(out, at + t, logr(2600, 11000), rnd(0.25, 1.1), amp * Math.min(0.1 * Math.pow(rnd(0.01, 1), -0.6), 0.9));
  }
}
// Behind closed lips: only what is below hz.
function dull(out, from, hz) {
  const k = 1 - Math.exp(-6.2832 * hz / RATE); let a = 0, b = 0;
  for (let i = Math.floor(from * RATE); i < out.length; i++) { a += k * (out[i] - a); b += k * (a - b); out[i] = b * 1.5; }
}
const hump = (len, up = 0.35) => t => t < 0 || t > len ? 0 : Math.sin(Math.PI * Math.pow(t / len, up < 0.5 ? 0.6 : 1));

function save(name, out, peak) {
  // The table and the room send a little back.
  const wet = new Float32Array(out.length);
  for (const [ms, g] of [[7, 0.16], [13, 0.11], [23, 0.07]]) {
    const n = Math.floor(ms * 0.001 * RATE); let a = 0;
    for (let i = n; i < out.length; i++) { a += 0.35 * (out[i - n] - a); wet[i] += a * g; }
  }
  let top = 0;
  for (let i = 0; i < out.length; i++) { out[i] = Math.tanh((out[i] + wet[i]) * 1.1); top = Math.max(top, Math.abs(out[i])); }
  const pcm = Buffer.alloc(out.length * 2), end = Math.floor(0.03 * RATE);
  for (let i = 0; i < out.length; i++) pcm.writeInt16LE(Math.round(32767 * peak * out[i] / top * Math.min((out.length - 1 - i) / end, 1)), i * 2);
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-f', 's16le', '-ar', RATE, '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '5', '-map_metadata', '-1', path.join(OUT, name + '.ogg')], { input: pcm });
}

fs.mkdirSync(OUT, { recursive: true });
for (let v = 1; v <= 3; v++) {
  // A crisp: the snap, then three quick chews, each finer and duller.
  seed = 100 + v; let o = make(1.15);
  crackle(o, 0.004, 0.05, 110, 1500, 9000, 2.2, 1.0, 1.4); crackle(o, 0.02, 0.17, 120, 1800, 8000, 1.6, 0.55, 1.6);
  thump(o, 0.004, 210, 14, 0.5); let chew = make(1.15), at = 0.27;
  for (let i = 0; i < 3; i++) {
    const a = 0.62 - i * 0.14;
    crackle(chew, at, 0.11, 95 - i * 15, 900, 6500, 2.0, a, 1.1); thump(chew, at, rnd(130, 170), 16, a * 0.35);
    noise(chew, at, 0.12, 500, 3000, a * 0.25, hump(0.12)); at += rnd(0.2, 0.25);
  }
  dull(chew, 0, 4200); for (let i = 0; i < o.length; i++) o[i] += chew[i];
  save('chips_' + v, o, 0.8);

  // The sandwich: the crust gives way, the salad crackles, the crumb tears; soft wet chews after.
  seed = 200 + v; o = make(1.35);
  crackle(o, 0.004, 0.13, 100, 450, 3200, 4.5, 0.85, 1.3); crackle(o, 0.05, 0.16, 90, 2200, 7000, 1.3, 0.4, 1);
  noise(o, 0.01, 0.2, 350, 2400, 0.9, t => hump(0.2)(t) * (0.5 + 0.5 * Math.sin(t * 6.28 * 46 + Math.sin(t * 90)))); thump(o, 0.004, 130, 26, 0.6);
  chew = make(1.35); at = 0.36;
  for (let i = 0; i < 3; i++) {
    const a = 0.6 - i * 0.12, len = rnd(0.15, 0.19);
    noise(chew, at, len, 260, 1500, a * 1.3, hump(len)); crackle(chew, at + 0.01, len * 0.8, 40 - i * 9, 700, 4200, 2.0, a * 0.55, 1);
    for (let k = 0; k < 4; k++) bloop(chew, at + rnd(0.02, len), rnd(260, 620), rnd(5, 11), a * 0.16);     // wet
    thump(chew, at, rnd(95, 120), 24, a * 0.4); at += rnd(0.27, 0.32);
  }
  dull(chew, 0, 2600); for (let i = 0; i < o.length; i++) o[i] += chew[i];
  save('bite_' + v, o, 0.8);
}
// The last bite goes down.
{ seed = 300; const o = make(0.42); noise(o, 0, 0.1, 200, 900, 0.5, hump(0.1)); bloop(o, 0.07, 150, 34, 1.0); bloop(o, 0.17, 260, 22, 0.55); thump(o, 0.07, 85, 40, 0.6); dull(o, 0, 1500); save('gulp', o, 0.75); }
for (let v = 1; v <= 2; v++) {
  // A bag of foil and paper: crinkles in three or four pushes.
  seed = 400 + v; let o = make(0.6);
  for (let i = 0; i < 4; i++) { const at = i * 0.11 + rnd(0, 0.04), a = rnd(0.45, 1); crackle(o, at, 0.12, 55, 1800, 9500, 0.9, a * 0.7, 1); noise(o, at, 0.12, 1800, 7000, a * 0.28, hump(0.12)); }
  save('rustle_' + v, o, 0.6);

  // The bottle shaken: it slops inside, the gas comes out singing and settles.
  seed = 500 + v; o = make(1.7);
  for (let i = 0; i < 3; i++) { noise(o, i * 0.12, 0.13, 180, 900, 0.9 - i * 0.2, hump(0.13)); for (let k = 0; k < 4; k++) bloop(o, i * 0.12 + rnd(0, 0.1), rnd(300, 800), rnd(8, 18), 0.2); }
  noise(o, 0.05, 1.6, 3500, 12000, 0.55, t => Math.min(t / 0.12, 1) * Math.exp(-t * 2.3)); fizz(o, 0.05, 1.6, t => 1500 * Math.exp(-t * 2.0) + 60, 0.6);
  save('fizz_' + v, o, 0.7);

  // A mug: fat bubbles come up through the drink, the foam whispers.
  seed = 600 + v; o = make(1.6);
  for (let t = 0.0; t < 1.05; t += rnd(0.035, 0.12)) bloop(o, t, logr(260, 900), rnd(12, 30), rnd(0.25, 0.6) * (1 - t * 0.55));
  noise(o, 0, 1.55, 3000, 10000, 0.24, t => Math.min(t / 0.1, 1) * Math.exp(-t * 1.9)); fizz(o, 0, 1.5, t => 650 * Math.exp(-t * 1.7) + 40, 0.42);
  save('mug_' + v, o, 0.65);
}
// The bottle foams over: the gas bursts out, then a long fizz dying away.
{ seed = 700; const o = make(3.4);
  noise(o, 0, 0.8, 1300, 9500, 1.5, t => Math.min(t / 0.012, 1) * Math.exp(-t * 5.5)); noise(o, 0.02, 3.3, 3200, 12000, 0.6, t => Math.min(t / 0.2, 1) * Math.exp(-t * 1.0));
  fizz(o, 0.03, 3.3, t => 2200 * Math.exp(-t * 1.0) + 90, 0.62);
  for (let t = 0.15; t < 1.9; t += rnd(0.04, 0.16)) bloop(o, t, logr(320, 1000), rnd(8, 20), rnd(0.1, 0.26));
  save('foam', o, 0.8); }
