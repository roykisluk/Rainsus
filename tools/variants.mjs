// Makes the test variants from one recording.   node tools/variants.mjs <sample folder> <fixtures folder>
import fs from 'node:fs';
const [,, SRC, OUT] = process.argv;
const om0 = JSON.parse(fs.readFileSync(`${SRC}/open-meteo.json`)), ims0 = JSON.parse(fs.readFileSync(`${SRC}/ims.json`));
const P = Object.keys(om0.hourly).filter(k => k.startsWith('precipitation_'));            // the 13 models, in the page's order
const keys = om0.hourly.time.map(t => new Date(t * 1000).toLocaleString('sv-SE', { timeZone: 'Asia/Jerusalem' }));
const dates = [...new Set(keys.map(k => k.slice(0, 10)))];
const at = (date, hhmm) => keys.findIndex(k => k.startsWith(`${date} ${hhmm}`));           // the stamp with that local time
const dayStamps = d => keys.map((k, j) => j && keys[j - 1].slice(0, 10) === dates[d] ? j : 0).filter(Boolean);   // an interval counts on the day it starts
const clone = o => JSON.parse(JSON.stringify(o));
const FIELDS = ['rain', 'precise_temperature', 'wind_speed', 'gust_speed'];
const slim = ims => { const o = { data: {} };
  for (const d in ims.data) { o.data[d] = { hourly: {} };
    for (const h in ims.data[d].hourly || {}) o.data[d].hourly[h] = Object.fromEntries(FIELDS.map(f => [f, ims.data[d].hourly[h][f]])); }
  return o; };
const imsRow = (ims, j) => ims.data[keys[j].slice(0, 10)]?.hourly?.[keys[j].slice(11, 16)];
const base = () => ({ om: clone(om0), ims: slim(ims0) });
const dry = () => { const v = base(); for (const k of P) v.om.hourly[k] = v.om.hourly[k].map(x => x == null ? null : 0);
  for (const d in v.ims.data) for (const h in v.ims.data[d].hourly) v.ims.data[d].hourly[h].rain = '0'; return v; };
const put = (v, j, mm, n = 13, ims = false) => { P.slice(0, n).forEach(k => { v.om.hourly[k][j] = mm; });
  if (ims && imsRow(v.ims, j)) imsRow(v.ims, j).rain = String(mm); };
const V = {
  dry,
  now: () => { const v = dry(); [1, 2, 3].forEach(j => put(v, j, 1.0, 10)); return v; },
  'possible-now': () => { const v = dry(); [1, 2].forEach(j => put(v, j, 0.5, 5)); return v; },
  'likely-later': () => { const v = dry(); put(v, 1, 0.5, 5); [2, 3].forEach(j => put(v, j, 0.5, 10)); return v; },
  possible: () => { const v = dry(); [30, 31, 32].forEach(j => put(v, j, 0.5, 5)); return v; },
  spells: () => { const v = dry(); [5, 8, 20, 24].forEach(j => put(v, j, 1.0)); put(v, 40, 10); put(v, 60, 30); return v; },
  deluge: () => { const v = base(); for (const k of P) v.om.hourly[k] = v.om.hourly[k].map(x => x == null ? null : 1);
    for (const d in v.ims.data) for (const h in v.ims.data[d].hourly) v.ims.data[d].hourly[h].rain = '1'; return v; },
  halves: () => { const v = dry(); put(v, at(dates[1], '12:00'), 0.25, 13, true); put(v, at(dates[2], '12:00'), 10.5, 13, true);
    const js = dayStamps(4), cover = P.filter(k => js.every(j => v.om.hourly[k][j] != null));
    cover.slice(8).forEach(k => js.forEach(j => { v.om.hourly[k][j] = null; })); js.forEach(j => { if (imsRow(v.ims, j)) imsRow(v.ims, j).rain = ''; });
    v.om.hourly[cover[0]][js[5]] = 2.0; return v; },
  'no-ims': () => ({ om: clone(om0), ims: null }),
  holes: () => { const v = base(); v.om.hourly[P[0]] = v.om.hourly[P[0]].map(() => null);
    [9, 10].forEach(j => { imsRow(v.ims, j).rain = ''; }); [11, 12].forEach(j => { imsRow(v.ims, j).rain = '-999'; });
    const j = dayStamps(6)[0]; P.forEach(k => { v.om.hourly[k][j] = null; }); if (imsRow(v.ims, j)) imsRow(v.ims, j).rain = ''; return v; },
};
for (const [name, make] of Object.entries(V)) { const { om, ims } = make(); fs.mkdirSync(`${OUT}/${name}`, { recursive: true });
  fs.writeFileSync(`${OUT}/${name}/open-meteo.json`, JSON.stringify(om)); if (ims) fs.writeFileSync(`${OUT}/${name}/ims.json`, JSON.stringify(ims)); }
