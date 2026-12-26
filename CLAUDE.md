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
`tools/pre-push` (`ln -s ../../tools/pre-push .git/hooks/pre-push`); not installed yet, because three lines of this file
name the site's address and the repository, which the check flags until the private allow-list names them (app plan,
Task 10 Step 4). Until then, run the check on each added or changed file by path. A commit that changes lines next to those
three adds them to the history check as diff context, flagged the same way.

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
- **2026-11-30 — first deploy: what the deploy token can and can't do.** The Pages-Edit token created the Pages project
  and deployed (relay included: IMS does not block Cloudflare). It cannot see the DNS zone or Access apps, so the custom
  domain's DNS needs the person. `gh` on the container cannot create repos or change
  their visibility (403 "Resource not accessible by personal access token", 2026-12-01), so the person does both on the Mac.
- **2026-11-30 — custom domain.** Adding the custom domain through the API did **not** create the DNS record; a proxied
  CNAME `rainsus` → `rainsus.pages.dev` was added by hand, then the domain went `active` in ~3.5 min.
- **2026-11-30 — uPlot `setScale` is applied a moment later, not at once.** *Symptom:* a test that clicked a day card and
  read `u.scales.x` straight after saw the 72 h range, so zoom looked broken. *Cause:* uPlot commits scale changes
  asynchronously. *Fix:* none needed in the app; tests wait ~300 ms before reading. Zoom also resets each value line
  to the zoomed day's first hour (`zoomStart()`), since the hook's no-cursor default had been hour 0.
- **2026-12-01 — plots redone; IMS and Open-Meteo terms checked before going public.** *Symptom (the person's screenshot):*
  rain shading washed most of every plot blue in a wet week (looked like the plot background, same hue as the median),
  midnight ticks read "00", the x-axis reserved 50 px for 20 px of labels, rotated unit labels ate width, and hourly rain
  was drawn as smooth lines. *Fix:* wet hours = 4 px strip under the plot; faint line + weekday label at each midnight;
  unit moved into the title; x-axis 30 px; rain as steps (models) and bars (IMS), median drawn on top.
  *Terms:* IMS (ims.gov.il/he/termOfuse, loads by JS, read with a headless browser) allows copying, public display and
  derived works if the page says **prominently** that the source is IMS, that IMS bears no responsibility and is not a
  party to it; no commercial or scraping clause. Open-Meteo free API = non-commercial, data CC BY 4.0 (credit + say what
  was changed). Both credits now sit under the plot key. Keep the site non-commercial.
- **2026-12-01 — site and repo made public (the person).** Cloudflare Access app removed from the Mac. Curl after 30 s: `rainsus.roykisluk.com`, `rainsus.pages.dev` and a
  `<hash>.rainsus.pages.dev` deploy all → 200, no login. Data credits (IMS, Open-Meteo) are on the page. Repo made public after
  scrubbing this file; older commits still hold two first names, team/policy names and an env-file path (no secrets);
  The person chose not to rewrite history.
- **2026-12-07 — page cut to rain aggregates; uPlot replaced by inline SVG; precipitation is hour-ending.** *Symptom:*
  the page was too busy (day cards, day table, 8 trial features, 5 ensemble plots, IMS text) to answer "will it rain,
  when, how sure". *Root cause:* every idea was kept side by side. *Fix:* rebuilt to one headline, a spell list and
  rain/chance column plots with temperature, wind and gusts folded away; IMS now counts as one more source. uPlot went:
  with 71 marks per plot the design needed per-column styling (filled vs outlined), a native scroll container with
  sticky HTML axis labels, and five plots scrolling together, which plain SVG strings do in less code than fighting a
  canvas library. *Also fixed:* the old page treated Open-Meteo `precipitation` at stamp j as the hour starting at t_j;
  it is the hour ending at t_j, so rain windows were named one hour late. Spells now start at t_(a-1).
- **2026-12-07 — hourly range 72 h → 120 h, plus a 7-day daily view.** *Symptom:* the page stopped at 3 days while
  the models run further. *Root cause of the shape chosen:* source coverage thins with lead time, so an hourly
  consensus far out rests on few sources. Measured today at the Tel Aviv coast point, last hour with precipitation
  data per model: ARPEGE World and Europe 93, ICON-EU and CMA 111, UK Met Office 153, ICON 165, GEM 225, JMA 237,
  ECMWF IFS (both) 345, ECMWF AIFS 351, GFS and NOAA AIGFS 375; IMS hourly rain reaches about 6 days. Sources with data
  (counting IMS): 14 to +93 h, 10 at +120 h, 8 at +168 h. *Fix:* hourly plots and spells stop at 120 h; days 1–7 get
  daily totals from only the sources that cover the whole day, with the source count in the readout.
- **2026-12-14 — the clean check on this repository.** *Symptom:* Carrel's clean check flagged a first name (5 lines of
  this file after the 12-07 commits), the site's address and the repository's owner/name (3 lines), and older commits.
  *Fix:* the first name became "the person" (one commit); the history is checked only after that commit; the
  address and owner/name stay, and are flagged until the private allow-list names them, so the hook waits.
- **2026-12-14 — IMS answers any User-Agent.** From the Mac, `curl`'s own, a browser's and an app's all got 200, and a
  widget extension in the simulator fetched it with `URLSession`'s default. The 11-30 note above ("needs a browser
  User-Agent") no longer holds there; a phone on mobile data is not checked yet.
- **2026-12-14 — a Swift package folder named `Resources` breaks signing.** *Symptom:* copied into the bundle with
  `.copy("Resources")`, the app failed to sign ("bundle format unrecognized, invalid, or unsuitable"). *Fix:* the
  package's data folder is `Data`.
- **2026-12-14 — the app plan was written against a page three commits old.** *Symptom:* the plan's
  `page-answers.mjs` gave the plan's headline on the page of 12-01 and stopped on today's (`location is not defined`;
  `D.days`, `D.windows`, `quantile` and `columns` are gone). *Root cause:* the planning checkout had not pulled the 12-07
  rewrite (mean of 14 sources, spells, 120 h hourly and 7 days, no uPlot); the design and plan port the old page, and
  the recording given for the sample has the old page's 72 hours. *Fix:* pending the person's choice of which page the
  app ports. Task 1's Steps 5 to 7 and the sample wait; Task 2's port spec must be redone if it is today's page.
- **2026-12-14 — the app ports the page as it is on `main`.** The design and plan were revised the same evening for
  the 12-07 page (mean of 14 sources, spells, 120 h by the hour, 7 days), and the sample is a fresh 169-hour recording.
  `page-answers.mjs` and `variants.mjs` gave on it the answers in the plan's table, and `page.test.mjs` checks them.
- **2026-12-14 — the shell (app plan, Task 3) and the real home screen in the simulator.** The widget, added by
  `HomeScreenTests` to the iPhone 17 simulator's home screen (iOS 27.2) in 40 s, showed the place, "OM 200 47K 1.4s ·
  IMS 200 69K 0.3s" and the time: the extension fetched the full 169-hour Open-Meteo request and IMS by itself.
  *Symptom avoided:* the planner's throwaway stub was still installed on that simulator, with the same widget kind,
  display name and place text. *Root cause:* the test skips the adding when the place's name is already on the home
  screen, and the gallery's search would have listed two "Rainsus". *Fix:* the stub was uninstalled from the simulator
  first, and the test waits for "OM 200" and "IMS 200" in one label (the stub said "200 0K 200 70K"), so an old
  widget cannot pass it. A widget left by an earlier run of this app's tests is meant to be reused.
  Seen once, minutes later: the app's own probe got "OM 503 0K 0.3s" while IMS gave 200, and `curl` of the same
  address a minute after got 200. Open-Meteo can refuse for a moment with an HTTP status, not a thrown error: a fetch
  must count any status but 200 as failed.
- **2026-12-14 — the model logic (app plan, Task 2): an IMS value the plan does not cover.** *Symptom:* the plan
  says nil for null, "" and ≤ −999, and nothing about a string that is not a number. *Root cause:* the page's `num`
  gives NaN there (`+"abc"`), which still counts as a source, becomes 0 in every sum (`v || 0`) and fails every
  comparison. *Fix:* the port reads such a string as 0, which gives the same answers. Also kept from the page:
  `hasIMS` is JavaScript's truthiness of `ims.data` (`{"data":5}` counts, with no values). All 11 fixture folders
  give the page's answers. The tests read the fixtures through `#filePath`, so `Package.swift` is unchanged; SwiftPM's
  "30 unhandled files" warning is about them and does no harm.
- **2026-12-14 — the app's screen (app plan, Task 6): what the UI tests can and cannot see.** *Symptom avoided:*
  a SwiftUI `Button` holding two `Text`s is one element to XCUITest, with a label of its own making (how it joins
  them was not checked), so a spell row could not be compared with the page's "title detail". *Fix:* each row's
  accessibility label is the two lines joined by a space, with the identifier `spell-<i>`. The place is a button
  (`place`, labelled with the name), and `staticTexts[<name>]` still finds the name inside it (checked), so
  `HomeScreenTests`' first wait holds. Found working: markdown links inside one `Text` are `links["Open-Meteo.com"]`
  to XCUITest; `typeText` types Hebrew into the search field from the English keyboard; `simctl privacy grant
  location` survives xcodebuild's reinstall; the first asset catalog compiled in Downloads with no actool error.
  `DayColumns` draws its bars in a `GeometryReader`, so in the app's `ScrollView` it needs a height: 88 points for
  the bars, as on the page, plus 56 scaled with the caption text for its lines.
- **2026-12-14 — the widget (app plan, Task 5): what the home-screen test must not match, and the lock screen.**
  *Symptom avoided:* a wait for a static text beginning with "Rain" passes with any widget at all: the app's icon and
  the name under the widget both say "Rainsus". *Root cause:* Springboard exposes the app icon's name and the name
  label under a widget as static texts beside the widget's own. *Fix:* `HomeScreenTests` waits for the widget's own phrases ("Rain
  from", "Raining now", "Rain possible", "Possible rain", "No rain", "No fresh") with `CONTAINS`, plus the place's
  name. Task 6's screen shows the place as a button, so the test's first check looks for any element whose label holds
  the name. *Found working:* XCUITest can put the lock-screen widget on the simulator: the private `pressLockButton`
  twice, a long press, Customize, Lock Screen, Add Widget, scroll the list to the Rainsus cell, tap the
  `Rainsus, Rainsus` button, swipe the sheet's grabber down, Done (a tap after that picked another wallpaper).
  *Also:* while Task 6 had files half-written in the same tree, the build broke on them; a detached `git worktree`
  of HEAD outside Downloads (plus `app/Local.xcconfig` copied in) built and tested cleanly beside it.
- **2026-12-14 — the plots (app plan, Task 7): the page's sticky labels in SwiftUI, and what XCUITest sees.**
  *Symptom avoided:* a `DisclosureGroup` in the plots' wide scroll content (24 + 120 × W, 1,700 points on an iPhone
  Air) puts its chevron and the middle of its button far off screen. *Root cause:* everything in a sideways
  `ScrollView` is as wide as the content unless given a width. *Fix:* the titles, readouts, dividers and the 24-point
  scale column get the scroll view's width (`onGeometryChange`) and a `visualEffect` offset of minus their x in
  `.scrollView(axis: .horizontal)` space, the page's `position: sticky; left: 0`; the scale column also gets the
  card's colour and `zIndex(1)`. The hit area follows that offset: `AppTests` opens Wind and Gusts after a spell has
  scrolled the plots. *Found working:* a `Canvas` with `.accessibilityElement()` and an identifier is found by
  `descendants(matching: .any)[id]`, and its frame is the whole plot, off-screen part included, so W = width / `last`;
  a jump is `ScrollViewReader.scrollTo` on clear markers W apart, which scrolled only the sideways view. One
  `press(forDuration:thenDragTo:withVelocity:...)` took about two seconds. The Release build cannot run the `-demo`
  tests (Debug only), so the sideways drags were run in Debug and Release was only built.
- **2026-12-14 — the review's fixes (M1, M2, M3, M5, L1 to L6).** *M1:* the app showed a forecast days old under a
  plain headline, cut down to what was left of it. *Fix:* `current(_:at:)` applies the widget's 24-hour limit on the
  screen too ("No fresh forecast", "since Mon 18:05"). *M3:* a failed fetch set no wait, and two widgets of one place
  fetched twice. *Fix:* a failure is dated in `<id>.failed` (holding why) and nothing is asked within `Source.wait` of
  the last request, answered or failed: **15 minutes**, the same as after a success, because a shorter wait lets a
  copy ask 60 / wait times an hour during an outage, over the design's four. Its cost: after a failure, a pull or
  "Try again" does nothing for 15 minutes. Loads of one place at the same moment share one fetch (an actor keyed by
  the file path, since `Source` is rebuilt for every load). *Worst case after the fix,* per source, per place, per
  hour: the app 4, the widgets 4 whatever their number K (they share the extension's cache folder, and one fetch when
  they load together in one process; extensions in separate processes were not seen and not tested), so **8 for the
  phone**. The design's "one phone asks IMS at most four times an hour per place" holds for each copy, not for the
  phone: app and widget keep separate caches (no App Group). *L3:* "No connection." only for a connection error
  (not connected, connection lost, data not allowed, roaming off, host or DNS not found); a timeout, a status but 200
  or a 200 without data gives the page's own "Open-Meteo error: no data." *L4:* a failed location fix says
  "Location: not found." *M5:* the lock widget's one-line headline lost its hour on the long forms. A first try,
  `lineLimit(2)` plus `layoutPriority(1)` on the headline, wrapped it at full size and pushed the widget past its
  72 points. *Fix:* `lineLimit(2)` on the headline and `layoutPriority(1)` on the lines under it, so the headline
  shrinks into what they leave. *L1:* the app's drop of a last day the forecast does not finish now fires only when
  hours were cut (`time[0] > fetched`); a whole forecast across the autumn clock change keeps 7 days, as on the page.
  *L5:* a widget left on a simulator fetches when the app is installed for a test run. *Fix:* `AppTests` and
  `WidgetTests` run on a simulator that has never had the widget, and `HomeScreenTests` and the widget screenshots on
  the one that has it. Whether one has it: the widget's bundle ID appears in its `SpringBoard/IconState.plist` (home)
  or in a PosterKit `complicationLayout.plist` (lock screen).
- **2026-12-14 — where the app stands at the end of its first day.** Done: Tasks 1 to 3, 5 to 7 and 9, and the
  review's fixes. Open, all with the person: Task 4 (the first sitting; the device build ahead of it succeeded, so
  both app IDs exist), Task 8 (the reinstall job, which needs the phone's ID), Task 10. Decisions waiting for the
  person: a short credit on the widget (the review read the terms above as asking for one wherever the data shows);
  the request budget (a phone with widgets can make 8 requests per source, per place, per hour, where the design says
  4: a cache shared by app and widget, a 30-minute wait, or accept it); and the hook, which stays uninstalled while
  three lines of this file trip the full check (the private allow-list was not changed).
- **2026-12-15 — the first sitting, and the person's decisions.** The iPhone (iOS 27.2.1) was paired already; the
  Developer Mode switch appeared only after an install attempt was refused ("developer mode is not enabled"), then the
  current `main` (not the probe) was built naming the phone and installed: the device was registered with no click.
  A build or install fails while the phone is locked ("needs to be unlocked", error 10003): Auto-Lock Never for a
  sitting. In `devicectl list devices --json-output` the phone's `hardwareProperties.reality` is null, so Task 4 Step
  2's filter found nothing; select by `deviceType == "iPhone"`, not simulated, paired. The person: "it works", the
  checks of Tasks 4 and 10 left to normal use (they will say what fails). Decided: **no credit line on any widget**;
  **separate caches stay** (up to 8 requests per source per place per hour for a phone with widgets; a shared cache
  needs an App Group and gains about 1.5 s at the app's opening); the app fetches only when opened, the widget
  about hourly in the background.
- **2026-12-15 — the large widget (asked for by the person, after another app's 7-day widget).** Place and time, the
  current temperature, the medium widget's headline, then 7 day columns: initial, a rain symbol, high and low with a
  bar on the week's range, the day's chance with a drop filled (agree) or outlined (split). *Symptom avoided:* the
  days' high and low from `Summary.temp` would leave days 6 and 7 partial or empty. *Cause:* `temp` stops at stamp
  120. *Fix:* `high`/`low` come from all 169 stamps in `Summary.init`, each stamp on its own date (temperature is a
  point). Today's high and low cover only the hours ahead. No cloud data, so a dry day shows a crossed-out drop, not
  a sun; heavy rain needs ≥ 50% chance and ≥ 20 mm. *Found working:* on the iOS 27.2 simulator the large size is
  page 3 of the gallery's size pager (two `swipeLeft`s); XCUITest reaches Edit → Customize → Default/Dark/Clear/
  Tinted on Springboard; `simctl io screenshot` needs the simulator booted (xcodebuild shuts down one it booted).
- **2026-12-15 — large widget: sun/cloud icons and a conditions line (the person's decision).** The app's Open-Meteo
  request now also asks `cloud_cover,relative_humidity_2m` (the page's request, `public/` and `functions/` are
  unchanged; `Source.swift`, `tools/record.sh` and the URL test follow). `Forecast.cloud`/`humidity` hold the 13
  models' rows (empty on an older cache); `Summary.cloudDay` is the mean over a date's stamps, `humidityNow` the mean
  now. `daySymbol`: rain words as before, with the sun behind the rain under 60% cloud (not heavy rain); a dry day is
  `sun.max` under 20%, `cloud.sun` under 60%, else `cloud`; no cloud data keeps the dry drop. `conditions` is the line
  "Humidity N% · Wind N km/h" under the temperature (mean of the models; wind is `wind[0]`). Not added: feels-like,
  per-day wind. *Trap:* re-recording `Data/sample` would break the hard-coded dates, every fixture variant and the
  gallery's words, so a second recording, `Data/sample-sky` (`Forecast.skySample`, recorded with `tools/record.sh`),
  feeds the launch argument `-widgets-sky` and `WidgetTests.testSkyLarge`; the page-answer fixtures are untouched.
- **2026-12-15 — the reinstall job (plan Task 8).** `tools/reinstall.sh --install` copies the script and `Local.xcconfig`
  to `~/.local/state/rainsus/`, clones `main` there and writes `app.rainsus.reinstall`: 11:40 and 21:40 daily, log
  `~/.local/state/rainsus/reinstall.log` (build output in `build.log`), the earlier of the app's and the widget's
  profile expiry in `expiry`. Run `--install` again after changing the script or `Local.xcconfig`. It stops with a
  message when `~/.config/rainsus/device` is missing; the file holds the phone's hardware UDID, which is also what the
  profile's device list holds. *Checked:* a run through `launchctl kickstart` with the phone reachable (Wi-Fi) built,
  installed and wrote the expiry (about 100 s with a warm cache); with a made-up ID it logged "The iPhone was not
  reachable" and exited. *Not seen:* a profile with under 6 days left (the fresh-profile rebuild) and a phone whose
  registration lapsed (the `id=` rebuild); both branches are as the plan says, untested until day 6. When the 7 days
  lapse the app and its widget stop opening; the next successful run brings them back (the design's "Weekly
  reinstall"); under 3 days left a failed run shows a notification.

- **2026-12-15 — the person's changes to the large widget and the names.** The widget's headline is the first line only
  ("Rain from…"; the "Heaviest…" line stays on the app's screen and the medium widget), each day column has its rain in
  mm under the chance, and places show IMS's English name (`Place.en`, recorded by `tools/record.sh places` from
  `/en/locations_info`, joined on the id; `Place.title` is English, else Hebrew; the picker's search matches both).
  The UI tests' `home` and picker target are English now. *Trap:* IMS timed out for minutes at one point (every endpoint), then answered; `record.sh places` now writes
  a temporary file and moves it over `places.json` only when both answers came.
- **2026-12-15 — the large widget without bars, and the 24-hour rain widget (the person's decisions).** The week's
  temperature bars are gone: each day column is big (initial, symbol, high, low), then the day's highest UV and the chance
  with the rain in mm. UV: Open-Meteo has `uv_index` from `gfs_global` only (checked on all 13 models), so the app's
  request asks for it with the others and `Summary.uvDay` is that one model's daily maximum, not a mean of models. New
  widget kind `RainsusRain` (the first, `Rainsus`, and `PlaceIntent` are unchanged; the extension's `@main` is now
  `RainsusBundle`): large = "Rain per hour mm" and "Chance of rain %" one under the other, medium = the two side by side
  (my reading of "mm/% for the medium size, one each"). A bar an hour for the next 24 (`Summary.rainHours`), the hours the
  sources split on paler, the hour named every 6 hours. *Trap:* `BarMark(x: Int, width: .ratio)` draws nothing (the
  ratio is for categories); `RectangleMark(xStart:xEnd:yStart:yEnd:)` does. The gallery `-widgets-rain` starts the
  recording 6 hours before its first rain, since the next 24 hours of a later recording can be dry. The new widget has to
  be added on the phone by hand (Edit Home Screen, "Rain, next 24 hours").
- **2026-12-15 — the rain widget's hour labels (the person's request: as many as fit).** `HourChart(every:)`: large every
  2 hours (12 labels, apart), medium every 3 (8 labels; in the Chance chart they almost touch). Every hour does not fit:
  24 two-digit labels need about twice the large chart's width. Checked in `testRainWidgets`'s screenshot.
- **2026-12-23 — the app's log (the person's request: a log in every app, to help fix bugs).** The system's own log is not
  enough: on iOS `OSLogStore` reads only the running process, so nothing is left after a crash or a relaunch; hence a
  file. MetricKit gives the crash and hang reports at the next launch, and the log writes them down. `note()` takes only
  words from the source, whole numbers and an error's domain and code, so a place or an address cannot get in
  (`testFailuresAreLogged`, `testAnErrorsTextStaysOut`). *Checked:* Swift tests, a run in the simulator, the
  11 UI tests (2026-12-24), the widget's log read back from the phone. No real crash report has been seen in the log yet.
- 2026-12-25. `tools/reinstall.sh` said "Installing failed: unlock …" for any install error; the real cause was lost connections on
  weak Wi-Fi. It now tries up to 6 times and says so. A locked device takes an install (measured with Margin on the iPad).
- 2026-12-26. The same fault as Margin's installer had, fixed here before it struck. `tools/reinstall.sh` deleted the working profiles before it had
  new ones, so one failed renewal left every later build with none; and with no device registered at Apple ("Your team has no devices")
  the first build, for `generic/platform=iOS`, failed before the one that registers the device again. Now a build that names the device
  follows a failed one, and the old profiles are put aside and go back when no new ones can be made. Tried with stand-ins for
  Apple's tools in a made-up home (renewal with and without a registration, signed out, no profile at all), not yet with Apple.
