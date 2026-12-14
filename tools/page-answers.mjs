// The page's own answers: runs the <script> of public/index.html, unchanged, on recorded responses, and prints what it
// computed and what it drew.   node tools/page-answers.mjs <folder with open-meteo.json and, if IMS answered, ims.json>
import fs from 'node:fs'; import vm from 'node:vm'; import { fileURLToPath } from 'node:url';
const PAGE = fileURLToPath(new URL('../public/index.html', import.meta.url));
export function answers(dir, page = PAGE) {
  const html = fs.readFileSync(page, 'utf8');
  const js = html.slice(html.lastIndexOf('<script>') + 8, html.lastIndexOf('</script>'));
  const read = f => { try { return JSON.parse(fs.readFileSync(`${dir}/${f}`, 'utf8')); } catch { return null; } };
  // whatever the page does to the DOM falls into a hole; what it writes into an element found by id is kept
  const hole = new Proxy(function () {}, { get: (t, k) => k === Symbol.toPrimitive ? () => '' : hole, set: () => true, apply: () => hole });
  const drawn = {};
  const el = id => new Proxy(function () {}, { get: (t, k) => k === 'value' ? '2' : hole,
    set: (t, k, v) => { if (k === 'innerHTML' || k === 'textContent') drawn[id] = String(v); return true; } });
  const fetch = async u => {
    const s = String(u);
    const j = s.includes('open-meteo') ? read('open-meteo.json')
      : s.endsWith('/ims/locations') ? { data: { 2: { lid: '2', name: '', lat: 0, lon: 0 } } } : read('ims.json');
    return { ok: j != null, json: async () => j };
  };
  const ctx = vm.createContext({ fetch, navigator: {}, location: { hash: '' }, addEventListener() {},
    document: { getElementById: el, querySelectorAll: () => [] }, localStorage: { getItem: () => null, setItem() {} } });
  vm.runInContext(js, ctx);                       // the page's top-level let and const stay readable in this context
  return new Promise(done => setTimeout(() => {
    const run = code => vm.runInContext(code, ctx);
    const text = h => h.replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ').trim();
    const rows = (h, cut) => (h || '').split(cut).slice(1).map(s => text(s.slice(s.indexOf('>') + 1)));
    const out = JSON.parse(run(`JSON.stringify({ dates: D.dates, last: D.last, mm: D.S.mm, chance: D.S.chance, agree: D.S.agree, cnt: D.S.cnt,
      spells: D.S.spells, days: D.days, temp: D.T, wind: D.Wd, gusts: D.G })`));
    const bars = (drawn.days || '').split('<button').slice(1).map(b => { const m = b.match(/class="sw( split)?" style="height:([\d.e-]+)px"/);
      return m ? { split: !!m[1], height: +m[2] } : null; });
    out.text = { headline: drawn.headline, status: drawn.status, spells: rows(drawn.spells, '<button'), days: rows(drawn.days, '<button'), bars,
      dayReadouts: out.days.map((_, i) => { run(`selectDay(${i})`); return drawn['ro-d']; }),
      hourReadouts: Array.from({ length: out.last }, (_, k) => { run(`select(${k + 1})`); return [drawn.ro, drawn['ro-t'], drawn['ro-w'], drawn['ro-g']]; }) };
    done(out);
  }, 100));
}
if (process.argv[1] === fileURLToPath(import.meta.url)) console.log(JSON.stringify(await answers(process.argv[2]), null, 1));
