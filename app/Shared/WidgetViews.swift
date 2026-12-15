import SwiftUI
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

struct WeekColumns: View {
  let summary: Summary
  var body: some View {
    let top = summary.high.compactMap { $0 }.max() ?? 0, bottom = summary.low.compactMap { $0 }.min() ?? 0
    HStack(spacing: 0) {
      ForEach(summary.days.indices, id: \.self) { i in
        let day = summary.days[i], hi = summary.high[i], lo = summary.low[i]
        VStack(spacing: 3) {
          Text(summary.dayInitial(i)).fontWeight(.semibold).foregroundStyle(.secondary)
          Group {
            if let name = summary.daySymbol(i) {
              Image(systemName: name).foregroundStyle(symbolStyle(name))
            } else { Text("\u{2013}").foregroundStyle(.secondary) }
          }
          .font(.body).frame(height: 24)
          GeometryReader { g in
            let label: CGFloat = 16, room = max(0, g.size.height - 2 * label - 4)
            let span = max(top - bottom, 1), y = { (t: Double) in room * CGFloat((top - t) / span) }
            VStack(spacing: 2) {
              if let hi, let lo {
                Text(degrees(hi)).frame(height: label)
                Capsule().fill(.secondary).frame(width: 5, height: max(5, y(lo) - y(hi)))
                Text(degrees(lo)).frame(height: label).foregroundStyle(.secondary)
              } else {
                Text("\u{2013}").foregroundStyle(.secondary)
              }
            }
            .frame(maxWidth: .infinity)
            .offset(y: hi.map(y) ?? room / 2)
          }
          Rectangle().fill(.separator).frame(height: 1).padding(.horizontal, 4)
          HStack(spacing: 1) {
            if day.n > 0 { Image(systemName: day.agree ? "drop.fill" : "drop").font(.system(size: 8)).foregroundStyle(Theme.rain) }
            Text(summary.dayColumn(i).chance)
          }
          Text(day.n > 0 ? mmText(day.mm) : "\u{2013}").font(.caption2).foregroundStyle(.secondary)
        }
        .font(.caption)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity)
      }
    }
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
