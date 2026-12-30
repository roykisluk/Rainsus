# Rainsus

Multi-model weather forecast for Israel: hourly for 5 days (0–120 h) and daily for 7 days. 13 global models (Open-Meteo) side by side with the Israel
Meteorological Service (IMS), so you can see when they agree and when they split. Name = rain + consensus.
Live at https://rainsus.roykisluk.com (Cloudflare Pages project `rainsus`, public, no login since 2026-12-01).

## Files
- `public/index.html` — the whole app: one page, inline JS/CSS, no libraries (plots are inline SVG). Mobile first.
  `/#selftest` runs `selftest()` on `summarize()` and `daily()` and prints "selftest ok" or the failure in the status line.
- `functions/ims/[[path]].js` — Pages Function relaying IMS JSON (IMS sends no CORS header).
  `/ims/locations` → `ims.gov.il/he/locations_info`, `/ims/<lid>` → `ims.gov.il/he/forecast_data/<lid>`. Edge cache 15 min
  (locations 1 day). Anything else → 404, so it is not an open proxy.
- `app/` — the iPhone app and its widget (in progress, see "App"). `app/RainsusCore` is the Swift package with everything
  that is not a view; `Sources/RainsusCore/Data/places.json` holds the 175 IMS points.
- `tools/` — `clean-check.sh` and `pre-push` (see "Git"); `record.sh` records the places and a forecast.
- `docs/plans/` — the app's design and its implementation plan (2026-12-14).

## Page layout (2026-12-07)
Rain aggregates only. Top to bottom: header (location, locate button) · status · headline (when rain starts or
"Raining now, until …"; "possible" when under half the sources show rain, then "likely from …" = first hour at ≥ 50%; heaviest of the 7 days if ≥ 1 mm) · "When it rains" card, one row per spell (tap = scroll the
plots there) · "Next 7 days" card: readout, 7 day columns (bar = mm per day, filled/outlined as below; tap = select
the day and, if it starts within 120 h, scroll the hourly plots there), the page's only agree/split legend · plots card: readout, then one horizontal scroll container (about 24 h per screen) holding rain per hour
(mm), chance of rain (%), and closed `<details>` for temperature, wind and gusts (mean of sources, plain
line) · "About the numbers" · data credits (the IMS "not a party / no responsibility" wording is required by its terms).
Titles, summaries and the 24 px y-label column are `position: sticky; left: 0`, so they stay put while the
plots scroll together. Tap a plot or use the arrow keys to select an hour.

**Definitions** (hourly in `summarize()`, daily in `daily()`):
- Sources = 13 models + IMS as a 14th source where IMS has a value; IMS is never shown alone. If IMS fails, 13 sources.
- One Open-Meteo request with `forecast_hours=169` (169 so the 7th calendar day is complete even when t_0 is 00:00).
  The hourly side (headline's first sentence, spells, plots, readouts) uses stamps 0..120 only; the daily side all 169.
- Time: stamps t_0..t_168, t_0 = current hour. Precipitation at stamp j is the total of the hour *ending* at t_j, so
  rain interval j = [t_(j-1), t_j], j ≥ 1; stamp 0's rain (already past) is dropped. Readouts label an interval by
  its start. IMS `rain` is **assumed** to follow the same convention (not verified). Temperature and wind are points.
- mm = mean of the sources; chance = share of sources with ≥ 0.2 mm; agree = at least 4 in 5 sources on the same
  side of 0.2 mm (rain or dry), drawn as a filled column; otherwise split, drawn outlined.
- Spell = run of intervals with chance ≥ 30%, runs with gaps of ≤ 2 intervals merged. Starts at t_(a-1), ends at t_b;
  total = sum of mm; chance = share of sources with ≥ 0.2 mm in at least one of its intervals.
- Words from the spell total: < 1 mm drizzle, < 5 light rain, < 20 rainy, < 50 heavy rain, else very heavy rain.
- Daily (first 7 local calendar days): interval j counts on the day it starts (date of t_(j-1)). A source counts for
  a day only if it has a value for every interval of it, so far days rest on fewer sources. Source total = sum over the
  day; mm = mean of the totals; chance = share of sources with ≥ 1 mm; agree = at least 4 in 5 on the same side of
  1 mm. No source → "–". The headline's heaviest day comes from this.

## Data sources (all free, no keys)
- **Open-Meteo** `api.open-meteo.com/v1/forecast`, called from the browser (CORS `*`, non-commercial use).
  Models: `ecmwf_ifs`, `ecmwf_ifs025`, `ecmwf_aifs025_single`, `icon_global`, `icon_eu`, `gfs_global`, `ncep_aigfs025`,
  `meteofrance_arpege_world`, `meteofrance_arpege_europe`, `ukmo_global_deterministic_10km`, `gem_global`, `jma_gsm`,
  `cma_grapes_global`. Empty for Israel (2026-11-30): `gfs_graphcast025`, `kma_gdps`, `bom_access_global`, the regional
  European models. `forecast_hours=169` starts at the current hour. Wind is km/h, same as IMS.
- **IMS** undocumented JSON the ims.gov.il site uses itself (needs a browser User-Agent). 175 forecast points with
  Hebrew names and lat/lon from `locations_info`; lid 2 = Tel Aviv coast (default). Hourly `precise_temperature`,
  `rain` (mm), `rain_chance` (%), `wind_speed` (km/h), plus `country.description` (Hebrew text forecast).
- Documented fallback, not used: `ims.gov.il/sites/default/files/ims_data/xml_files/isr_cities.xml` (15 cities, daily).
- meteoblue is out: paid API, adds only its own NEMS models.

## Deploy
```sh
source <cloudflare env file>   # CLOUDFLARE_API_TOKEN (Pages Edit), account id, NODE_EXTRA_CA_CERTS; path in ~/CONTAINER_NOTES.md
export NODE_EXTRA_CA_CERTS
npx -y wrangler@4.169.1 pages deploy public --project-name rainsus --branch main --commit-dirty=true
```
Run from the repo root (wrangler picks up `functions/` from the cwd). Local test: `npx wrangler pages dev public --port 8788`.
The project was created through the API (`POST /accounts/<id>/pages/projects`), not `wrangler pages project create`,
which scaffolds files into the cwd.

## Git
**Public** repo `roykisluk/Rainsus` (since 2026-12-01), commit to `main`, push with `git sync`. No branches or PRs.
Nothing personal goes in: no names of other people, token or env-file paths, account/team/policy names. Those live in
`~/CONTAINER_NOTES.md` (private).
`tools/clean-check.sh` must pass before every commit (run it after `git add`: it reads tracked files; it exits 0 for a
path that does not exist). It checks every tracked file and the history after the commit that replaced the first name
(`base` in the script): older commits hold names the person chose on 2026-12-01 not to rewrite. The hook is
`tools/pre-push` (`ln -s ../../tools/pre-push .git/hooks/pre-push`); not installed yet, because two lines of this file
name the site's address and the repository, which the check flags until the private allow-list names them (app plan,
Task 10 Step 4). Until then, run the check on each added or changed file by path. A commit that changes lines next to those
two adds them to the history check as diff context, flagged the same way.

## App
An iPhone app with a home-screen and lock-screen widget, beside the site in this repository. Read
`docs/plans/2026-12-14-app-design.md`, then `docs/plans/2026-12-14-app-plan.md` (its "Global constraints" are the rules,
in short below). Later tasks add their commands here.
- Nothing personal in a file or a commit message: no names (write "the person"), e-mail addresses, home paths, team ID,
  bundle IDs, device names or IDs. The site's address goes into no new file. Private values live in the git-ignored
  `app/Local.xcconfig` and under `~/.config/rainsus/`.
- Recorded weather responses are public data and may be committed; nothing else from the person's devices.
- The site does not change for the app: nothing under `public/` or `functions/` is edited, nothing deployed.
- No Swift package from outside; no App Group, no other entitlement.
- Tests call neither Open-Meteo nor IMS (recordings or a stub), except `tools/record.sh` and `HomeScreenTests`.
- Build folder `app/build.noindex` (Spotlight skips it). Xcode's toolchain:
  `export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`. `swift test` under `timeout 600`, UI tests under
  `timeout 900`, in an iPhone simulator only; a timeout is a failure. Run `xcodegen -s app/project.yml` after adding a file.
- Never uninstall the app from the iPhone (its widgets go with it): install over it. The team ID is never printed.
- Swift: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer timeout 600 swift test --package-path app/RainsusCore`
- The page's own answers: `tools/page-answers.mjs <folder>` runs the page's `<script>`, unchanged, in Node on a
  recording and prints what it computed and drew; `tools/variants.mjs <sample> <fixtures>` makes the test variants from
  one recording; `node --test tools/page.test.mjs` checks the page still gives each fixture's `expected.json`. The
  sample is `app/RainsusCore/Sources/RainsusCore/Data/sample/`, the fixtures `app/RainsusCore/Tests/RainsusCoreTests/Fixtures/`.
  After a change to the page's logic: make the answers again (app plan, Task 1 Steps 5 and 6), then the Swift tests.
- Private values: copy `app/Local.example.xcconfig` to `app/Local.xcconfig` (team ID, app bundle ID; the widget's is
  that plus `.widget`, the UI tests' plus `.uitests`). The bundle ID for `simctl`:
  `sed -n 's/^PRODUCT_BUNDLE_IDENTIFIER *= *//p' app/Local.xcconfig`.
- Build: `xcodegen -s app/project.yml`, then `xcodebuild -project app/Rainsus.xcodeproj -scheme Rainsus -destination
  "id=<iPhone 17 simulator>" -derivedDataPath app/build.noindex build` (with `DEVELOPER_DIR`;
  `xcrun simctl list devices available | grep iPhone` lists the simulators).
- UI tests: `timeout 900 xcodebuild ... -derivedDataPath app/build.noindex test`; the real home screen alone:
  `-resultBundlePath app/build.noindex/home.xcresult -only-testing:RainsusUITests/HomeScreenTests test` (delete the
  result bundle first), screenshots with `xcrun xcresulttool export attachments --path app/build.noindex/home.xcresult
  --output-path app/build.noindex/shots`. `HomeScreenTests` reaches the network through the widget.
- Launch arguments (Debug only): `-widgets` shows `WidgetGallery` (the widget's views) instead of the app's screen;
  `-demo` shows the screen on the bundled sample, the clock at its first stamp, no network, no widget reload, the
  home place, and saves no place.
- `AppTests` runs on `-demo` and needs, before the run (simulator booted): `xcrun simctl privacy <sim> grant location
  <bundle ID>` and `xcrun simctl location <sim> set 29.55,34.95`, so "Nearest to me" finds Eilat.
- The icon: `swift tools/icon.swift app/Rainsus/Assets.xcassets/AppIcon.appiconset/icon.png` (edit the script, never
  the PNG).
- **The app's log** (`Diagnostics.swift` in `RainsusCore`; the other apps hold the same file, change them together):
  launches (version, build date, system), front and background, refused or failed requests with their status, crash and
  hang reports from the system. At most 256 KB, never uploaded, no place and no error text in it. On the phone: "Share
  the diagnostics log" at the bottom of the page. From the Mac, run in this repository (phone unlocked, reachable):
  ```
  B=$(sed -n 's/^PRODUCT_BUNDLE_IDENTIFIER *= *//p' app/Local.xcconfig)
  xcrun devicectl device copy from --device "$(cat ~/.config/rainsus/device)" --domain-type appDataContainer \
    --domain-identifier "$B" --source "Library/Application Support/Rainsus/diagnostics.log" --destination /tmp/rainsus.log
  ```
  The widget writes its own: `"$B.widget"` and `Library/Application Support/RainsusWidget/diagnostics.log`. A frame
  `Rainsus+0x…` of a crash line: `xcrun atos -arch arm64 -o <Rainsus.app.dSYM of that build>/Contents/Resources/DWARF/Rainsus -offset 0x…`.

## Lessons that apply every time

The short form of `LESSONS.md`. A date finds the full entries there (`grep -n "2026-12-14" LESSONS.md`).

**The data**
- IMS: ignore a row's `created` (11-30). Its `rain_chance` does not line up with its `rain` (11-30). It answers any User-Agent from the
  Mac (12-14).
- Any status but 200 is a failed fetch: Open-Meteo refuses for a moment now and then (12-14). `uv_index` comes from `gfs_global` only
  (12-15).
- Terms: the page credits IMS prominently, with its "not a party, no responsibility" wording, and the site stays non-commercial
  (12-01).
- The person decided: no credit line on any widget; app and widget keep separate caches (12-15). After a request, answered or
  failed, the same source and place wait 15 minutes (12-14).

**The app**
- Never record `Data/sample` again: dates, fixtures and the gallery's words hang on it. A new need gets a recording of its own,
  as `Data/sample-sky` is (12-15).
- `AppTests` and `WidgetTests` run on a simulator that never had the widget, `HomeScreenTests` on the one that has it. Wait for the
  widget's own phrases, not for "Rain", which the app's name matches (12-14).
- A Swift package's data folder is not called `Resources`: signing fails (12-14). In a chart with number positions use
  `RectangleMark`: `BarMark` with a ratio width draws nothing (12-15).
- Someone else's half-written files break the build: build in a detached worktree outside Downloads, with `Local.xcconfig` (12-14).
- The app's log takes only words from the source, whole numbers and an error's domain and code (12-23).

**The iPhone and the reinstall job**
- After changing `tools/reinstall.sh` or `Local.xcconfig`, run it with `--install` (12-15). An install that fails is mostly a lost
  connection, not the lock (12-25). Never delete a working profile before there is a new one (12-26).
  "No Accounts" in its `build.log` means that the Mac is locked, not that Xcode is signed out (12-30).

**Deploying**
- The deploy token cannot touch DNS: a new custom domain needs its CNAME added by hand (11-30).

## Lesson log

The log is `LESSONS.md`: do not read it whole. Before changing a feature or chasing a bug, search it for the feature, the type or the
symptom and read the entries it finds. After a non-obvious problem, a fix worth keeping or a decision, append an entry at the
bottom: symptom → root cause → fix. Add a line above only if it applies to work on other parts too.
