import SwiftUI
import Charts
import RainsusCore

/// A column a day: a bar standing on a hairline, filled where the sources agree, outlined where they split; under it
/// the label and the millimetres (and the chance, unless compact). Used by the medium widget and the app.
struct DayColumns: View {
  let summary: Summary
  let compact: Bool
  init(_ summary: Summary, compact: Bool) { self.summary = summary; self.compact = compact }

  var body: some View {
    HStack(spacing: 0) {
      ForEach(summary.days.indices, id: \.self) { i in
        let c = summary.dayColumn(i)
        VStack(spacing: 2) {
          GeometryReader { g in
            VStack(spacing: 0) {
              Spacer(minLength: 0)
              if let bar = c.bar {
                let shape = UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3)
                Group {
                  if summary.days[i].agree {
                    shape.fill(Theme.rain)
                  } else {
                    shape.fill(Theme.rain.opacity(Theme.splitOpacity))
                      .overlay(shape.strokeBorder(Theme.rain, lineWidth: Theme.splitStroke))
                  }
                }
                .frame(height: g.size.height * bar)
              }
            }
            .padding(.horizontal, 5)
          }
          .overlay(alignment: .bottom) { Rectangle().fill(.separator).frame(height: 1) }
          Text(c.label).fontWeight(.semibold)
          Text(compact ? c.mm.replacingOccurrences(of: " mm", with: "") : c.mm)
          if !compact { Text(c.chance).foregroundStyle(.secondary) }
        }
        .font(compact ? .caption2 : .caption)
        .lineLimit(1)
        .frame(maxWidth: .infinity)
      }
    }
  }
}

/// The place, and when the forecast was fetched.
struct TopRow: View {
  let place: Place
  let fetched: Date?
  let now: Date
  var body: some View {
    HStack {
      Text(place.title).lineLimit(1).minimumScaleFactor(0.7)
      Spacer(minLength: 4)
      if let fetched { Text(clock(fetched, at: now)) }
    }
    .font(.caption)
    .foregroundStyle(.secondary)
  }
}

/// "No fresh forecast", and since when.
struct NoForecast: View {
  let fetched: Date?
  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text("No fresh forecast").font(.headline)
      if let fetched { Text("since \(clock(fetched, weekday: true))").font(.caption).foregroundStyle(.secondary) }
    }
  }
}

struct SmallWidget: View {
  let place: Place
  let summary: Summary?
  let fetched: Date?
  let now: Date
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      TopRow(place: place, fetched: fetched, now: now)
      if let summary {
        Text(summary.headline[0]).font(.title3.weight(.semibold)).lineLimit(3).minimumScaleFactor(0.7)
        if let s = summary.hourly.spells.first {
          Text(summary.spellDetail(s)).font(.footnote).foregroundStyle(.secondary).lineLimit(2)
        }
      } else {
        NoForecast(fetched: fetched)
      }
      Spacer(minLength: 0)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

struct MediumWidget: View {
  let place: Place
  let summary: Summary?
  let fetched: Date?
  let now: Date
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      TopRow(place: place, fetched: fetched, now: now)
      if let summary {
        Text(summary.headline.joined(separator: " ")).font(.subheadline.weight(.semibold)).lineLimit(2)
        DayColumns(summary, compact: true)
      } else {
        NoForecast(fetched: fetched)
        Spacer(minLength: 0)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// The large size: the place, the temperature now and the headline, then a column a day: the weekday's initial, a
/// symbol from the day's rain, the high and the low with a bar between them on the week's range, and the chance, its
/// drop filled where the sources agree and outlined where they split, and the day's rain in mm under it (the number alone: seven "x mm" do not fit side by side).
struct LargeWidget: View {
  let place: Place
  let summary: Summary?
  let fetched: Date?
  let now: Date
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      TopRow(place: place, fetched: fetched, now: now)
      if let summary {
        Text(degrees(summary.temp[0])).font(.system(size: 44, weight: .semibold)).lineLimit(1)
        if let line = summary.conditions { Text(line).font(.footnote).foregroundStyle(.secondary).lineLimit(1) }
        Text(summary.headline[0]).font(.subheadline.weight(.semibold)).lineLimit(2)   // not the "Heaviest" line
        Spacer(minLength: 6)
        WeekColumns(summary: summary)
      } else {
        NoForecast(fetched: fetched)
        Spacer(minLength: 0)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// rain symbols in the rain colour, the sun in orange, clouds and the dry drop in grey
func symbolStyle(_ name: String) -> AnyShapeStyle {
  name.hasSuffix("rain") || name.hasSuffix("drizzle") ? AnyShapeStyle(Theme.rain)
    : name == "sun.max" ? AnyShapeStyle(Color.orange) : AnyShapeStyle(.secondary)
}

/// "17°", "0°" for a -0.4, "–" for nil
func degrees(_ x: Double?) -> String {
  guard let x else { return "\u{2013}" }
  let s = fixed(x)
  return (s == "-0" ? "0" : s) + "°"
}

/// One column a day, big: the weekday's initial, the sky and rain symbol, the high and the low, the day's highest UV
/// index, and the chance with its drop (filled where the sources agree) and the rain in mm.
struct WeekColumns: View {
  let summary: Summary
  var body: some View {
    HStack(spacing: 0) {
      ForEach(summary.days.indices, id: \.self) { i in
        let day = summary.days[i], hi = summary.high[i], lo = summary.low[i]
        VStack(spacing: 0) {
          Text(summary.dayInitial(i)).font(.callout).fontWeight(.semibold).foregroundStyle(.secondary)
          Spacer(minLength: 2)
          Group {
            if let name = summary.daySymbol(i) {
              Image(systemName: name).foregroundStyle(symbolStyle(name))
            } else { Text("\u{2013}").foregroundStyle(.secondary) }
          }
          .font(.title2)
          Spacer(minLength: 2)
          Text(degrees(hi)).font(.title3).fontWeight(.semibold)
          Text(degrees(lo)).font(.title3).foregroundStyle(.secondary)
          Spacer(minLength: 2)
          Text(summary.uvDay[i].map { "UV \(fixed($0))" } ?? "UV \u{2013}").font(.caption2).foregroundStyle(.secondary)
          Rectangle().fill(.separator).frame(height: 1).padding(.horizontal, 4).padding(.vertical, 3)
          HStack(spacing: 1) {
            if day.n > 0 { Image(systemName: day.agree ? "drop.fill" : "drop").font(.system(size: 8)).foregroundStyle(Theme.rain) }
            Text(summary.dayColumn(i).chance).font(.caption)
          }
          Text(day.n > 0 ? mmText(day.mm) : "\u{2013}").font(.caption2).foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity)
      }
    }
  }
}

/// The rain widget's charts: a bar an hour for the next 24, from `value` (mm or %), the hours the sources split on
/// paler. The axis names the hour every `every` hours: as often as the width lets the labels stand apart.
struct HourChart: View {
  let title: String, unit: String
  let hours: [(hour: String, mm: Double, chance: Double, agree: Bool)]
  let percent: Bool
  var every = 2
  var body: some View {
    let value = { (h: (hour: String, mm: Double, chance: Double, agree: Bool)) in percent ? h.chance : h.mm }
    let top = percent ? 100 : max(1, (hours.map(value).max() ?? 0).rounded(.up))
    let ticks = hours.indices.filter { (Int(hours[$0].hour.prefix(2)) ?? 1) % every == 0 }
    VStack(alignment: .leading, spacing: 2) {
      (Text(title).fontWeight(.semibold) + Text(" \(unit)").foregroundStyle(.secondary)).font(.caption)
      Chart {
        ForEach(hours.indices, id: \.self) { i in
          RectangleMark(xStart: .value("From", Double(i) - 0.4), xEnd: .value("To", Double(i) + 0.4),
                        yStart: .value("Zero", 0), yEnd: .value(unit, value(hours[i])))
            .foregroundStyle(Theme.rain.opacity(hours[i].agree ? 1 : 0.4))
        }
      }
      .chartXScale(domain: -0.5...(Double(max(hours.count, 24)) - 0.5))
      .chartYScale(domain: 0...top)
      .chartXAxis {
        AxisMarks(values: ticks) { v in
          AxisGridLine()
          AxisValueLabel { if let i = v.as(Int.self) { Text(String(hours[i].hour.prefix(2))) } }
        }
      }
      .chartYAxis {
        AxisMarks(values: percent ? [0, 50, 100] : Array(stride(from: 0, through: Int(top), by: max(1, Int(top) / 2)))) { _ in
          AxisGridLine(); AxisValueLabel()
        }
      }
      .font(.caption2)
    }
  }
}

/// The rain widget, large: the place, then rain per hour in mm and the chance of rain in %, one under the other.
struct RainLargeWidget: View {
  let place: Place
  let summary: Summary?
  let fetched: Date?
  let now: Date
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      TopRow(place: place, fetched: fetched, now: now)
      if let summary {
        let hours = summary.rainHours()
        HourChart(title: "Rain per hour", unit: "mm", hours: hours, percent: false)
        HourChart(title: "Chance of rain", unit: "%", hours: hours, percent: true)
      } else {
        NoForecast(fetched: fetched)
        Spacer(minLength: 0)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// The rain widget, medium: the same two charts side by side, smaller.
struct RainMediumWidget: View {
  let place: Place
  let summary: Summary?
  let fetched: Date?
  let now: Date
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      TopRow(place: place, fetched: fetched, now: now)
      if let summary {
        let hours = summary.rainHours()
        HStack(spacing: 10) {
          HourChart(title: "Rain", unit: "mm/h", hours: hours, percent: false, every: 3)
          HourChart(title: "Chance", unit: "%", hours: hours, percent: true, every: 3)
        }
      } else {
        NoForecast(fetched: fetched)
        Spacer(minLength: 0)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// The lock screen's: the headline (two lines if need be), the spell and the heaviest day; no colours.
struct LockWidget: View {
  let summary: Summary?
  let fetched: Date?
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if let summary {
        // the lines under it take their room first; the headline wraps and shrinks into the rest, so its hour is never cut
        Text(summary.headline[0]).font(.headline).lineLimit(2)
        Group {
          if let s = summary.hourly.spells.first { Text(summary.spellDetail(s)) }
          if summary.headline.count > 1 { Text(summary.headline[1]) }
        }
        .font(.footnote)
        .layoutPriority(1)
      } else {
        NoForecast(fetched: fetched)
      }
    }
    .lineLimit(1)
    .minimumScaleFactor(0.6)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// The widget's views drawn inside the app, under the launch argument -widgets (Debug only): the four sizes on the
/// sample (the large first, so a screenshot holds it whole), then the view without a forecast.
struct WidgetGallery: View {
  let summary = Summary(.sample)
  let fetched = Forecast.sample.fetched
  let place = Places.home

  var body: some View {
    ScrollView {
      VStack(spacing: 16) {
        frame(338, 354) { LargeWidget(place: place, summary: summary, fetched: fetched, now: fetched) }
        frame(158, 158) { SmallWidget(place: place, summary: summary, fetched: fetched, now: fetched) }
        frame(338, 158) { MediumWidget(place: place, summary: summary, fetched: fetched, now: fetched) }
        frame(160, 72, padding: 0) { LockWidget(summary: summary, fetched: fetched) }
        frame(158, 158) { SmallWidget(place: place, summary: nil, fetched: fetched, now: fetched) }
      }
      .padding()
    }
  }

  /// A widget's frame, with the margins and background the system gives it.
  func frame(_ w: CGFloat, _ h: CGFloat, padding: CGFloat = 16, @ViewBuilder _ content: () -> some View) -> some View {
    content().padding(padding).frame(width: w, height: h).background(.fill.tertiary, in: .rect(cornerRadius: 20))
  }
}

/// Under the launch argument -widgets-sky (Debug only): the large widget on the later recording that has cloud cover and
/// humidity, so its icons and its conditions line can be seen and tested.
struct SkyGallery: View {
  var body: some View {
    let f = Forecast.skySample
    LargeWidget(place: Places.home, summary: Summary(f), fetched: f.fetched, now: f.fetched)
      .padding(16).frame(width: 338, height: 354).background(.fill.tertiary, in: .rect(cornerRadius: 20))
  }
}

/// Under -widgets-rain (Debug only): the rain widget's two sizes on the same recording.
struct RainGallery: View {
  var body: some View {
    // the recording from 6 hours before its first rain, so the charts have bars to show
    let all = Forecast.skySample, f = all.from(max(0, (Summary(all).hourly.spells.first?.a ?? 7) - 7)), summary = Summary(f)
    VStack(spacing: 16) {
      frame(338, 354) { RainLargeWidget(place: Places.home, summary: summary, fetched: f.fetched, now: f.fetched) }
      frame(338, 158) { RainMediumWidget(place: Places.home, summary: summary, fetched: f.fetched, now: f.fetched) }
    }
  }
  func frame(_ w: CGFloat, _ h: CGFloat, @ViewBuilder _ content: () -> some View) -> some View {
    content().padding(16).frame(width: w, height: h).background(.fill.tertiary, in: .rect(cornerRadius: 20))
  }
}
