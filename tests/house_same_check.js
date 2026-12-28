// node tests/house_same_check.js <file> <file> ... : what house_same_test.gd has written, compared.
const fs = require('fs');
const g = process.argv.slice(2).map(f => JSON.parse(fs.readFileSync(f)));
const AFTER = +(process.env.AFTER || 10);      // so many tenths of a second later it may be seen (a poor link: 65)
let bad = 0;
const lines = new Set();
for (const a of g) for (const s of a.all) if (s.line >= 0) lines.add(s.line);
for (const a of g) for (const b of g) if (a !== b) {
	// a is seen by b
	let n = 0, away = 0, gone = 0, idle = 0, idles = 0, still = 0, runs = [], run = null, last = '';
	const from = {};
	let j = 0, since = 0, place = '';
	for (const s of a.all) {
		while (j < b.all.length - 1 && b.all[j].t < s.t) j++;
		const near = b.all.slice(Math.max(0, j - 2), j + AFTER);
		if (s.p !== place) { place = s.p; since = s.t; }
		if (s.busy || near.length < 5 || near.some(o => o.p !== s.p || o.busy) || s.t - since < 0.6 || s.me.hid) { run = null; continue; }
		n++;
		const seen = near.map(o => o.seen[a.nick]).filter(o => o);
		const ok = seen.some(o => !o.hid && Math.hypot(o.x - s.me.x, o.y - s.me.y) < s.me.d * 0.6);
		if (!ok) {
			if (!seen.some(o => !o.hid)) gone++; else away++;
			if (!run) runs.push(run = { t: (s.t - a.all[0].t).toFixed(1), p: s.p, n: 0, me: s.me, seen: seen[3] });
			run.n++;
		} else run = null;
		if (s.me.idle && s.me.idle !== 'shake') { idles++; if (!seen.some(o => o.idle === s.me.idle)) idle++; }
	}
	runs = runs.filter(r => r.n > 9);
	const poor = runs.length || gone > 6 || idle > idles * 0.1 + 6;
	bad += poor ? 1 : 0;
	console.log(`${poor ? 'FAIL' : 'OK  '} ${a.nick} as ${b.nick} sees: ${n} moments, elsewhere ${away}, not there ${gone}; bored ${idles}, not the same ${idle}`);
	for (const r of runs.slice(0, 6)) console.log('     ', r.t + 's', r.p, 'for', r.n / 10, 's', JSON.stringify(r.me), JSON.stringify(r.seen));
}
if (lines.size) { console.log('lines of the king:', [...lines].join(' ')); if (lines.size > 1) bad++; }
console.log('fails=' + bad);
