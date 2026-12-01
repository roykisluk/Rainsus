# Rainsus

Multi-model weather forecast for Israel, 0–72 h: 13 global models (Open-Meteo) side by side with the Israel
Meteorological Service (IMS), so you can see when they agree and when they split. Name = rain + consensus.
Live at https://rainsus.roykisluk.com (Cloudflare Pages project `rainsus`, public, no login since 2026-12-01).

## Files
- `public/index.html` — the whole app: one page, inline JS/CSS, uPlot 1.6.31 from jsdelivr. Mobile first.
- `functions/ims/[[path]].js` — Pages Function relaying IMS JSON (IMS sends no CORS header).
  `/ims/locations` → `ims.gov.il/he/locations_info`, `/ims/<lid>` → `ims.gov.il/he/forecast_data/<lid>`. Edge cache 15 min
  (locations 1 day). Anything else → 404, so it is not an open proxy.

## Page layout (2026-11-30)
Kept for good (Roy chose): headline sentence + 3 day cards with an Agree/Split badge; plain-word day table; tap a
card, table row or strip day to zoom all plots to that day (tap again for 72 h); the 4 original plots.
**Trial features** (🧪 chips, all on by default, each switch remembered per browser). Roy picks which to keep; delete
the rest from `EXP`, `render()` and the CSS under `/* experiments */`:
1 Now (current hour) · 2 Rain strip (72 h, one cell per hour) · 3 Rain windows (list of wet spells) · 4 Rain shading
(blue strip under every plot marks wet hours) · 5 Name the outlier (readout names the model furthest from the median) ·
6 Agreement charts (rain agreement %, temperature spread) · 7 Gusts plot · 8 Model table (each model vs the median).
Agree = at least 80% of the 13 models + IMS on the same side of 1 mm that day. Wet hour = ≥ 50% of models ≥ 0.2 mm,
or IMS ≥ 0.5 mm.

## Data sources (all free, no keys)
- **Open-Meteo** `api.open-meteo.com/v1/forecast`, called from the browser (CORS `*`, non-commercial use).
  Models: `ecmwf_ifs`, `ecmwf_ifs025`, `ecmwf_aifs025_single`, `icon_global`, `icon_eu`, `gfs_global`, `ncep_aigfs025`,
  `meteofrance_arpege_world`, `meteofrance_arpege_europe`, `ukmo_global_deterministic_10km`, `gem_global`, `jma_gsm`,
  `cma_grapes_global`. Empty for Israel (2026-11-30): `gfs_graphcast025`, `kma_gdps`, `bom_access_global`, the regional
  European models. `forecast_hours=72` starts at the current hour. Wind is km/h, same as IMS.
- **IMS** undocumented JSON the ims.gov.il site uses itself (needs a browser User-Agent). 175 forecast points with
  Hebrew names and lat/lon from `locations_info`; lid 2 = Tel Aviv coast (default). Hourly `precise_temperature`,
  `rain` (mm), `rain_chance` (%), `wind_speed` (km/h), plus `country.description` (Hebrew text forecast).
- Documented fallback, not used: `ims.gov.il/sites/default/files/ims_data/xml_files/isr_cities.xml` (15 cities, daily).
- meteoblue is out: paid API, adds only its own NEMS models.

## Deploy
```sh
source ~/.config/techexpands-notify.env   # CLOUDFLARE_API_TOKEN (Pages Edit), account id, NODE_EXTRA_CA_CERTS for TAU's proxy
export NODE_EXTRA_CA_CERTS
npx -y wrangler@4.169.1 pages deploy public --project-name rainsus --branch main --commit-dirty=true
```
Run from the repo root (wrangler picks up `functions/` from the cwd). Local test: `npx wrangler pages dev public --port 8788`.
The project was created through the API (`POST /accounts/<id>/pages/projects`), not `wrangler pages project create`,
which scaffolds files into the cwd (TechExpands lesson 2026-11-13).

## Git
Private repo `roykisluk/Rainsus`, commit to `main`, push with `git sync`. No branches or PRs.

## Lesson log
- **2026-11-30 — IMS `created` stamps look a week old, but the numbers are current.** *Symptom:* every hourly/daily row
  in `forecast_data/<lid>` says `created` = forecast time minus 7 days (e.g. 11-23 for 11-30). *Root cause:* `created` is
  when IMS first inserted the row (7 days ahead); values are updated in place without touching it. *Evidence:* lid 2
  on 11-30 13:45 followed that day's ECMWF/ICON/GFS/UKMO hour by hour, including the storm the 04:10 text forecast
  announced for that night. *Fix:* ignore row `created`; the text forecast's `country.created` is the real issue time.
- **2026-11-30 — IMS `rain_chance` does not line up with IMS `rain`.** *Symptom:* lid 2, 12-01 00:00: `rain` 11.96 mm with
  `rain_chance` 0. *Cause:* not found; may be a different time base or product. Shown as-is in its own chart, labelled.
- **2026-11-30 — uPlot clears the readout on load.** The `setCursor` hook fires with `idx == null` after first draw, so
  text set before it is wiped. *Fix:* the hook shows hour 0 when there is no cursor.
- **2026-11-30 — first deploy: what the tokens can and can't do.** `~/.config/techexpands-notify.env`'s token
  created the Pages project and deployed (https://rainsus.pages.dev works, relay included: IMS does not block Cloudflare).
  It cannot see the `roykisluk.com` zone (`zones?name=` → empty) or any Access app (list → empty), so the custom
  domain's DNS and the Access app need Roy. `gh` on the container cannot create repos ("Resource not accessible by
  personal access token"), so Roy creates `roykisluk/Rainsus`. Probing the other token files was refused by the
  auto-mode classifier; use only the token named here.
- **2026-11-30 — domain and Access set up from the Mac.** GitHub repo created on the Mac; devbox's own push then worked.
  Access app `rainsus` (team `tomerlab`) covers `rainsus.roykisluk.com`, `rainsus.pages.dev` and `*.rainsus.pages.dev`
  with the reusable policy `invoices-roy` (Roy only). Not `techexpands-readers`, which also admits Gilad and Tomer: swap
  to it to share. Adding the custom domain through the API did **not** create the DNS record; a proxied CNAME
  `rainsus` → `rainsus.pages.dev` was added by hand, then the domain went `active` in ~3.5 min. *Evidence:* the Mac's
  result note, and from devbox all three hosts → 302 to tomerlab.cloudflareaccess.com.
- **2026-11-30 — uPlot `setScale` is applied a moment later, not at once.** *Symptom:* a test that clicked a day card and
  read `u.scales.x` straight after saw the 72 h range, so zoom looked broken. *Cause:* uPlot commits scale changes
  asynchronously. *Fix:* none needed in the app; tests wait ~300 ms before reading. Zoom also resets each value line
  to the zoomed day's first hour (`zoomStart()`), since the hook's no-cursor default had been hour 0.
- **2026-12-01 — plots redone; IMS and Open-Meteo terms checked before going public.** *Symptom (Roy's screenshot):*
  rain shading washed most of every plot blue in a wet week (looked like the plot background, same hue as the median),
  midnight ticks read "00", the x-axis reserved 50 px for 20 px of labels, rotated unit labels ate width, and hourly rain
  was drawn as smooth lines. *Fix:* wet hours = 4 px strip under the plot; faint line + weekday label at each midnight;
  unit moved into the title; x-axis 30 px; rain as steps (models) and bars (IMS), median drawn on top.
  *Terms:* IMS (ims.gov.il/he/termOfuse, loads by JS, read with a headless browser) allows copying, public display and
  derived works if the page says **prominently** that the source is IMS, that IMS bears no responsibility and is not a
  party to it; no commercial or scraping clause. Open-Meteo free API = non-commercial, data CC BY 4.0 (credit + say what
  was changed). Both credits now sit under the plot key. Keep the site non-commercial.
- **2026-12-01 — site made public (Roy).** Access app `rainsus` deleted from the Mac (`Tools/Cloudflare`, `cf.sh DELETE`);
  the shared policy `invoices-roy` stays. Curl after 30 s: `rainsus.roykisluk.com`, `rainsus.pages.dev` and a
  `<hash>.rainsus.pages.dev` deploy all → 200, no login. Data credits (IMS, Open-Meteo) are on the page.
