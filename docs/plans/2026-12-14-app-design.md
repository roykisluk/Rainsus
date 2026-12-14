# Rainsus as an iPhone app with a home-screen widget: design

Status: proposed 2026-12-14, not yet approved. Revised the same evening: the first version was written from a
checkout three commits old, and described the page of 2026-12-01. This one ports the page as it is on `main` since
2026-12-07 (rain only: the mean of 14 sources, spells, five days by the hour and seven by the day).

## Why

Rainsus is a web page. A page cannot put anything on a phone's home screen, so the answer to "will it rain, and do
the models agree?" takes an unlock, a browser and a tab. Wanted: that answer on the home screen and the lock screen,
always there. So the widget is the point of the app. The app's own screen is what opens when the widget is tapped.

The site stays as it is. The app is a new thing beside it, in the same repository.

## What it does

**The widget** (proposal; the look is the person's call, decision 1). The numbers below are the real forecast of
2026-12-14, 18:00, for the Tel Aviv coast, as the page itself computes them.

Small, on the home screen:

    +------------------------+
    | תל-אביב, חוף     18:05 |   the place, and when the data was fetched
    |                        |
    | Rain from              |   the page's first headline line, the largest text
    | Wed 15:00.             |
    |                        |
    | Heavy rain, 23 mm,     |   the spell it speaks of: its word, its total, and the share
    | 100% chance            |   of the 14 sources that show rain in it
    +------------------------+

Medium, on the home screen:

    +------------------------------------------------------+
    | תל-אביב, חוף                                   18:05 |
    | Rain from Wed 15:00. Heaviest Thu, 16 mm.            |
    |                         ███                          |
    |                 ┌─┐     ███                          |   a bar a day, as on the page:
    |   ▁      ▁      └─┘     ███      ▁                   |   filled = the sources agree, outlined = split
    | Today   Tue    Wed     Thu     Fri     Sat     Sun   |
    |  0.2    0.1    8.1     16      0.3     0.0     0.0   |   mm per day
    +------------------------------------------------------+

On the lock screen (one colour):

    Rain from Wed 15:00.
    Heavy rain, 23 mm, 100% chance
    Heaviest Thu, 16 mm.

The first line is always the page's: "Raining now, until tonight 21:00.", "Rain possible now, likely from tonight
19:00.", "Possible rain from tomorrow 23:00." or "No rain in the next 5 days." (then the small widget shows nothing
under it). A forecast more than 24 hours old is not shown: the widget then says "No fresh forecast" and the time of
the last one.

- Each widget has its own place, set in its Edit screen (the system's own, with search), the Tel Aviv coast until
  changed. Two widgets can show two places. The widget does not follow the place shown in the app: the widget is
  "my place", the app is for looking around.
- The widget fetches for itself, about once an hour, and moves on by itself each hour between fetches ("Rain from
  tonight 20:00." becomes "Raining now, until …" at 20:00 with no network).
- A tap opens the app on the widget's place.

**The app's screen** is the page, top to bottom (decision 2):

    +-----------------------------------------------+
    | Rainsus    תל-אביב, חוף ▾                      |  the place: a list with search, "Nearest to me" on top
    | Updated 18:05                                 |  pull down to fetch again
    | Rain from Wed 15:00.                          |  the page's headline
    | Heaviest Thu, 16 mm.                          |
    | When it rains                                 |
    |   Wed 15:00 to Thu 20:00                      |  a row a spell; a tap scrolls the plots there
    |   Heavy rain, 23 mm, 100% chance              |
    | Next 7 days  mm per day                       |
    |   Wed: 8.1 mm, 79% chance, 11 of 14 sources agree
    |   ▁  ▁  ▯  █  ▁  ·  ·                         |  seven columns; a tap picks the day
    |   ■ sources agree (4 in 5 or more)  ▯ sources split
    | Thu 05:00: 1.4 mm, 93% chance, 13 of 14 sources agree
    | Rain per hour mm      ▁▂▅█▇▅▂▁  →             |  five days, about a day a screen, scrolls sideways;
    | Chance of rain %      ▃▅███▇▅▃  →             |  the plots move together; a tap picks the hour
    | ▸ Temperature   ▸ Wind   ▸ Gusts              |  folded: the mean of the sources, a line
    | ▸ About the numbers                           |
    | Data: Open-Meteo …, IMS …                     |  the two credits, as on the page
    +-----------------------------------------------+

It opens with the last forecast it saw and then fetches. Without a connection it shows the last one and says how
old it is.

## How

- **One app, one widget extension, one package.** SwiftUI and WidgetKit, iPhone only, iOS 17 or later (the widget's
  Edit screen needs 17; the phone's version is not known yet). A small Swift package, `RainsusCore`, holds everything
  that is not a view. The app and the widget both link it. No package from outside. The project file is generated by
  XcodeGen, as in Carrel.
- **The model logic is ported, and checked against the page itself.** The page's `summarize()` and `daily()` and the
  words built on them move into `RainsusCore`, quirks included: the mean of the 14 sources, the chance (the share of
  sources with rain), agree or split at 4 in 5, the spells and their words, the seven days, the headline, every
  readout line. The check: a Node script runs the page's own `<script>` (unchanged, straight out of
  `public/index.html`) on recorded API responses and writes what the page computed and drew. The Swift tests must give
  the same numbers and the same text on the same recordings. A second test fails when the page's logic changes and
  the recordings' answers were not made again, so the port cannot fall behind unnoticed. The cases of the page's own
  `selftest()` become Swift tests too. The recordings are public weather data and live in the repository.
- **Data, straight from the two sources.** Open-Meteo is called exactly as the page calls it: 13 models, four
  variables, 169 hours, one request of about 48 KB. IMS is called directly and counts as the 14th source, never shown
  alone, as on the page. On 2026-12-14 its JSON answered this Mac with any User-Agent, and answered a widget extension
  in the simulator, so the app sends the plain one it has and pretends to be nothing. Each copy (the app, the widget)
  keeps the last answer per place and does not ask again within 15 minutes, which is the relay's own cache time. So
  one phone asks IMS at most four times an hour per place. The relay is the written fallback if IMS refuses the phone
  (check 5).
- **Places.** The 175 IMS points (id, Hebrew name, position) are a file in the package, recorded once from IMS by a
  script. The app picks from the list, or takes the nearest point from the phone's position (asked once, when "Nearest
  to me" is tapped; only the IMS point's position ever leaves the phone). The widget picks from the same list in its
  Edit screen. Nothing is shared between app and widget, so no App Group is needed (see Approaches).
- **How the widget stays current.** Its timeline holds one entry per hour for the next 24 hours, each computed from
  the same forecast with the hours already past dropped, then a last entry that says "No fresh forecast". It asks for
  a new timeline after an hour (15 minutes after a failed fetch). WidgetKit grants a widget that is looked at often
  about 40 to 70 refreshes a day; one an hour is well inside that. When the app has fetched, it tells WidgetKit to
  reload the widget; reloads asked for while the app is in front do not count against the budget. One rule is the
  app's own: past midnight an older forecast no longer reaches the end of its seventh day, so that day is left out
  until the next fetch.
- **Plots without a chart library.** The page dropped its chart library on 2026-12-07: it needs a column an hour that
  is filled or outlined, five plots that scroll sideways as one, and labels that stay put. In SwiftUI that is one
  sideways `ScrollView` holding a `Canvas` a plot, with the labels' column beside it. Swift Charts would have to be
  bent the way the page's library was.
- **One colour.** The page's rain blue, light and dark. Agree and split are filled and outlined, never a second
  colour.
- **Credits and terms.** The app shows both credits on its screen, worded as on the page: Open-Meteo (CC BY 4.0,
  averages computed here) and IMS (not a party, bears no responsibility). The widget shows only averages over the
  sources and carries no credit line; a tap opens the app, where both are. No ads, nothing sold, no account:
  non-commercial, as both sources require.
- **Public repository.** Team ID, bundle IDs and the phone's ID live in the git-ignored `app/Local.xcconfig` and
  under `~/.config/rainsus/`. The clean check and its pre-push hook came over from Carrel on 2026-12-14; the person's
  first name in `CLAUDE.md` became "the person", and the history is checked from that commit on (older commits hold
  names the person chose on 2026-12-01 not to rewrite). Three lines of `CLAUDE.md` still name the site's address and
  the repository, and the full check flags them until the person puts both on the private allow-list. Until then the
  hook is not installed, and every task checks its own files by path.
- **One log.** Rules and lessons for the app go into the existing `CLAUDE.md` (its "App" section, the same lesson
  log). No second file.
- **Weekly reinstall.** A free Apple account signs an app for 7 days. A launchd job, a copy of Carrel's, rebuilds
  from `main` and installs on the phone. It tries twice a day (11:40 and 21:40), because a phone is out of the Mac's
  reach more often than an iPad: it needs the cable, or a network on which the Mac can see it. With two days or less
  left it shows a notification on the Mac. **If the 7 days lapse:** the app does not open and the widget stops
  fetching; within a day it says "No fresh forecast". Nothing is lost, since the app keeps only a place and a cached
  forecast. The next install over it (never an uninstall) brings both back.

## Not in the first version

Nothing of today's page is left out. Not built: a widget that follows the phone's position. A widget that follows
the app's place, and one shared cache (both need an App Group). The large widget, and the lock screen's one-line and
round sizes. Refreshing the list of places from IMS at run time. Fetching in the background when neither app nor
widget is asked (the widget's own schedule covers it). Notifications. iPad, Mac, Apple Watch. Hebrew wording. An
icon the person chose (it gets a drawn placeholder). The App Store.

## Approaches considered

| Approach | Why, or why not |
|---|---|
| **Widget fetches for itself, place set in the widget** (proposed) | Works with no entitlement, so nothing depends on what a free account may register. Smallest: no shared storage, no background task |
| App Group: the app fetches, the widget reads a shared file | Allowed on a free account (Apple's table, read 2026-12-14). But it adds an entitlement and a group to register from the command line (not tried), and the widget would be only as fresh as the last time the app ran |
| The site computes the summary, the widget only draws it | One copy of the logic. But the page's logic would have to move out of `index.html` (the site was to stay as it is), and the hour-by-hour entries need the logic on the phone anyway |
| IMS through the site's relay | Works today and is cached at the edge. But the app would stop when the site does, and the site's address would sit in the app's code. Kept as the fallback |
| Swift Charts for the plots | No outlined bar, and five charts would have to be made to scroll as one. The page left its chart library for the same reasons |
| Follow the phone's position in the widget | A second permission and a location-aware widget, for a forecast point that rarely changes |
| A web wrapper, or the page on the home screen | Ruled out by the person on 2026-12-14: neither can have a widget |

## Check first, before building the rest

Done while planning (2026-12-14):

1. The page's own script, as it is on `main`, runs in Node on recorded responses, and what it computed and drew can
   be read out: the headline, the spells, the seven days, every readout. It was run on a fresh 169-hour recording and
   on ten variants made from it; each variant shows the answer it was made for (the plan has the table). So the "same
   answers as the page" check can be built as described.
2. JavaScript's `toFixed` and C's `printf` round exact halves differently, and the page meets exact halves: one of
   eight sources is 12.5%, which the page prints as "13%". A ten-line Swift function that follows JavaScript matched
   it on 15,020 values.
3. A bare app with a widget extension of this shape (a place picked in the Edit screen, the package linked into
   both) builds for the simulator with Xcode 27.2. A UI test added the widget to the simulator's home screen in 40
   seconds, and the widget showed the place and "200" from both sources, fetched by the extension itself. So the
   widget's own fetch, IMS without the relay and the test of the real home screen all work, in the simulator. The
   bare app was a throwaway outside the repository; Task 3 of the plan builds it again here.

On the real iPhone (the person, about 20 minutes, as early as the bare app exists):

4. The free account signs the app and its widget extension from the command line: two more app IDs, and the iPhone
   as a new device. If an app ID cannot be made from the command line: the person opens the project in Xcode once and
   picks the team for both targets. If the device is refused (a free account holds three, and the iPad and the Mac
   may be two of them): stop and ask.
5. On the phone's home screen the widget shows "200" for both sources, on Wi-Fi and on mobile data. If IMS refuses
   the phone: the app asks the site's relay instead (its address then goes into the git-ignored `Local.xcconfig`).
6. A day later: the time on the widget was never much more than an hour old when looked at. If it was: the widget
   fetches through a background URL session, which is the way Apple documents for slow requests. If that fails too:
   the App Group row above, with the app fetching for the widget.

## Tests

- **Swift, no screen** (`swift test`): the same answers as the page on every recording, numbers and words; the
  page's own `selftest()` cases; number formatting against a table made by Node; an IMS answer that is missing, empty
  or broken; the nearest place; a forecast with its first hours dropped, and one carried past midnight; the widget's
  entries (one an hour, the last one stale); the cache (young: no request; fetch failed: the old one; IMS failed: the
  13 models only).
- **Node** (`node --test`): the page's script still gives the recorded answers.
- **Simulator** (XCUITest, an iPhone): the app on the bundled recording shows the page's headline, spells and seven
  days for it; a tap on a spell and on a day; a tap on a plot changes the readout; the place list with search; both
  credits; a screenshot of the three widget sizes drawn inside the app; the widget added to the home screen shows its
  place.
- **Only the person**: checks 4 to 6; the look of the widget in each size and on the lock screen; the Edit screen;
  "Nearest to me" outdoors; how the plots scroll under a finger.

## Needs

Xcode signed in with the free account (done for Margin). The iPhone connected by cable once, trusted, with Developer
Mode on. Two app IDs. The account's limits, read on Apple's membership page on 2026-12-14: 10 app IDs, 3 devices and
3 apps on a device, and each of them lapses after 7 days.

## Not verified

- That `xcodebuild` registers the widget's app ID and the iPhone on the free account with no click in Xcode (it did
  so for Carrel's app ID on 2026-12-14; an extension and a new device were not tried). Check 4.
- Whether the Mac counts as one of the account's three devices, and whether a widget extension counts as one of the
  three apps on a device. Neither is on Apple's page. On the iPhone the app and its widget are two at most.
- How long WidgetKit lets a widget's fetch run on a real phone. Apple's page says only that a request "may not have
  enough time". Checks 5 and 6.
- What the widget shows once the 7-day profile has lapsed. Expected: its last entries, drawn ahead of time, ending
  in "No fresh forecast". Not found in any source.
- That a locked phone takes an install, and that the Mac can reach the phone over the phone's own hotspot.
- That IMS answers a phone on mobile data without a browser's User-Agent (this repository's log of 2026-11-30 says
  it needed one; from this Mac on 2026-12-14 it did not). Check 5.
- Whether IMS's terms want its credit on a widget that shows only an average it is one part of. The terms speak of
  the place where the data is shown; the full sentence is in the app.
- That IMS's hourly `rain` is the hour ending at its stamp, like Open-Meteo's. The page assumes so and says it is
  not verified; the app follows the page.
- A `Canvas` of 120 columns a plot, five plots scrolling as one, under a finger on the phone. Expected to be light.
- The iPhone's iOS version.

## Decisions for the person

The two decisions shown earlier on 2026-12-14 were put in the old page's terms (day cards, trial features) and no
longer apply. These replace them.

1. **What the widget shows.** Proposed: the three sketches above (small: the headline's first line and the spell it
   speaks of; medium: the headline and the seven days as bars; lock screen: three lines). Other ways: (a) the medium
   widget shows the next 24 hours of rain by the hour, filled and outlined as in the page's plot, in place of the
   seven days: the coming day in detail, but nothing of the week; (b) only the small widget in the first version,
   the other two later.
2. **What the app's screen carries.** Proposed: the whole page as it is today. The page was already cut on
   2026-12-07 to what answers "will it rain, when, how sure", and there are no trial features left to choose among.
   Other way: (a) without the three folded plots (temperature, wind, gusts), about 15 minutes less.

Nothing here costs money.

## Size

About 5.5 agent-hours still to do over 10 tasks (`2026-12-14-app-plan.md`; most of Task 1 is done), 3.5 hours on
the clock since some run side by side. Two sittings with the person: 20 minutes early (the iPhone: cable, Developer
Mode, the bare widget) and 15 minutes at the end (looking at the real thing), then one glance a day later. One more
thing only the person can do, in two minutes: two lines in the private allow-list, so the hook can be installed.
