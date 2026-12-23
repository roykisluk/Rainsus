import SwiftUI
import RainsusCore

/// The page, top to bottom: the place and status, the headline, the spells, the seven days, the plots, "About the
/// numbers" and the credits.
struct ForecastScreen: View {
  let model: Model
  @State private var picking = false
  @Environment(\.scenePhase) private var phase
  /// the day columns' three lines under the bars (88 points high, as on the page)
  @ScaledMetric(relativeTo: .caption) private var labels = 56.0

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        HStack(spacing: 12) {
          Text("Rainsus").font(.title3.bold())
          Button { picking = true } label: {
            HStack(spacing: 4) { Text(model.place.title); Image(systemName: "chevron.down").imageScale(.small) }
          }
          .accessibilityLabel(model.place.title)
          .accessibilityIdentifier("place")
        }
        status
        if let s = model.summary {
          VStack(alignment: .leading, spacing: 2) {
            ForEach(s.headline, id: \.self) { Text($0) }
          }
          .font(.title2.weight(.semibold))
          if !s.hourly.spells.isEmpty { spells(s) }
          if !s.days.isEmpty { days(s) }
          Plots(model: model)
        }
        about
        Text("Data: [Open-Meteo.com](https://open-meteo.com/) (CC BY 4.0; averages computed here) and the [Israel Meteorological Service](https://ims.gov.il/) (IMS). The IMS is not a party to this app and bears no responsibility for it or for any use of its data.")
          .font(.caption).foregroundStyle(.secondary)
        ShareLink("Share the diagnostics log", item: Diagnostics.file).font(.caption)
      }
      .padding()
    }
    .background(Color(.systemGroupedBackground))
    .refreshable { await model.load() }
    .task { await model.load() }
    .task {  // the hour moves on while the screen stays in front
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(3601 - model.now.timeIntervalSince1970.truncatingRemainder(dividingBy: 3600)))
        model.recut()
      }
    }
    .onChange(of: phase) { if phase == .active { model.recut(); Task { await model.load() } } }
    .onChange(of: model.place) { Task { await model.load() } }
    .sheet(isPresented: $picking) { PlacePicker(model: model) }
  }

  @ViewBuilder var status: some View {
    VStack(alignment: .leading, spacing: 4) {
      if let f = model.forecast, model.summary == nil {  // 24 hours old or more: the widget's words
        NoForecast(fetched: f.fetched)
        if let p = model.problem { Text(p) }
      } else if let f = model.forecast {
        Text(model.problem.map { "\($0) Showing the forecast of \(clock(f.fetched, weekday: true))." }
             ?? "Updated \(clock(f.fetched))")
        if let s = model.summary, !s.status.isEmpty { Text(s.status) }
      } else if let p = model.problem {
        Text(p)
        Button("Try again") { Task { await model.load() } }
      } else {
        Text("Loading…")
      }
    }
    .font(.footnote).foregroundStyle(.secondary)
  }

  func spells(_ s: Summary) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("When it rains").font(.headline).padding(.bottom, 6)
      ForEach(Array(s.hourly.spells.enumerated()), id: \.offset) { i, spell in
        Divider()
        Button { model.hour = spell.a; model.jump = spell.a } label: {
          VStack(alignment: .leading, spacing: 2) {
            Text(s.spellTitle(spell)).fontWeight(.semibold)
            Text(s.spellDetail(spell)).font(.subheadline).foregroundStyle(.secondary)
          }
          .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(s.spellTitle(spell) + " " + s.spellDetail(spell))
        .accessibilityIdentifier("spell-\(i)")
      }
    }
    .card()
  }

  func days(_ s: Summary) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        Text("Next 7 days").font(.headline)
        Text("mm per day").font(.subheadline).foregroundStyle(.secondary)
      }
      Text(s.dayReadout(model.day)).font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("day-readout")
      DayColumns(s, compact: false).frame(height: 88 + labels)
        .background { cells(s) { i in
          RoundedRectangle(cornerRadius: 6).fill(i == model.day ? Color.primary.opacity(0.07) : .clear)
        } }
        .overlay { cells(s) { i in
          Button {
            model.day = i
            if s.days[i].a <= s.last { model.hour = s.days[i].a; model.jump = s.days[i].a }
          } label: { Color.clear.contentShape(Rectangle()) }
          .accessibilityLabel(s.dayReadout(i))
          .accessibilityIdentifier("day-\(i)")
        } }
      ViewThatFits {
        HStack(spacing: 14) { legend }
        VStack(alignment: .leading, spacing: 4) { legend }
      }
      .font(.caption).foregroundStyle(.secondary)
    }
    .card()
  }

  /// One equal cell a day, the width of DayColumns' columns, for the selection behind them and the taps over them.
  func cells(_ s: Summary, _ cell: @escaping (Int) -> some View) -> some View {
    HStack(spacing: 0) { ForEach(s.days.indices, id: \.self) { cell($0).frame(maxWidth: .infinity) } }
  }

  @ViewBuilder var legend: some View {
    HStack(spacing: 5) { Swatch(split: false); Text("sources agree (4 in 5 or more)") }
    HStack(spacing: 5) { Swatch(split: true); Text("sources split") }
  }

  var about: some View {
    DisclosureGroup {
      VStack(alignment: .leading, spacing: 10) {
        Text("Sources: 13 weather models from Open-Meteo (ECMWF IFS 9 km and 0.25°, ECMWF AIFS (AI), DWD ICON and ICON-EU, NOAA GFS and AIGFS (AI), Météo-France ARPEGE World and Europe, UK Met Office 10 km, Canada GEM, JMA GSM, CMA GRAPES), plus the Israel Meteorological Service's own forecast for the chosen point.")
        Text("Rain per hour is the average of the sources. Chance of rain is the share of sources showing at least 0.2 mm in that hour.")
        Text("A filled column means at least 4 in 5 sources say the same thing, rain or dry. An outlined column means they are split.")
        Text("The hourly plots cover the next 5 days. The daily view counts a day as rainy for a source from 1 mm, and uses only the sources that cover the whole day, so the last days rest on fewer sources.")
        Text("A rain spell is a run of hours where at least 30% of sources show rain; short gaps are merged. Its chance is the share of sources with rain at some point in the spell.")
        Text("Words, as a rough guide to the spell's total: drizzle under 1 mm (ground barely wet), light rain 1 to 5 mm (wet streets), rainy 5 to 20 mm (puddles, take an umbrella), heavy rain 20 to 50 mm (local flooding possible), very heavy rain above 50 mm.")
      }
      .font(.footnote).foregroundStyle(.secondary)
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.top, 8)
    } label: {
      Text("About the numbers").fontWeight(.semibold)
    }
    .tint(.primary)
    .card()
  }
}

/// The legend's swatch: filled where the sources agree, outlined where they split.
struct Swatch: View {
  let split: Bool
  var body: some View {
    let r = RoundedRectangle(cornerRadius: 2)
    r.fill(Theme.rain.opacity(split ? Theme.splitOpacity : 1))
      .overlay { if split { r.strokeBorder(Theme.rain, lineWidth: Theme.splitStroke) } }
      .frame(width: 10, height: 12)
  }
}

extension View {
  /// A card of the page: the system's grouped background, rounded corners.
  func card() -> some View {
    padding(12).frame(maxWidth: .infinity, alignment: .leading)
      .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
  }
}
