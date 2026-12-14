import SwiftUI
import RainsusCore

/// "18:05", or "Mon 18:05" with the weekday: in Israel's time, as the forecast's own words are.
func clock(_ date: Date, weekday: Bool = false) -> String {
  let f = DateFormatter()
  f.locale = Locale(identifier: "en_US_POSIX")
  f.timeZone = TimeZone(identifier: "Asia/Jerusalem")
  f.dateFormat = weekday ? "EEE HH:mm" : "HH:mm"
  return f.string(from: date)
}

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
  var body: some View {
    HStack {
      Text(place.name).lineLimit(1).minimumScaleFactor(0.7)
      Spacer(minLength: 4)
      if let fetched { Text(clock(fetched)) }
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
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      TopRow(place: place, fetched: fetched)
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
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      TopRow(place: place, fetched: fetched)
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

/// The lock screen's: up to three lines, no colours.
struct LockWidget: View {
  let summary: Summary?
  let fetched: Date?
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if let summary {
        Text(summary.headline[0]).font(.headline)
        Group {
          if let s = summary.hourly.spells.first { Text(summary.spellDetail(s)) }
          if summary.headline.count > 1 { Text(summary.headline[1]) }
        }
        .font(.footnote)
      } else {
        NoForecast(fetched: fetched)
      }
    }
    .lineLimit(1)
    .minimumScaleFactor(0.6)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// The widget's views drawn inside the app, under the launch argument -widgets (Debug only): the three sizes on the
/// sample, then the view without a forecast.
struct WidgetGallery: View {
  let summary = Summary(.sample)
  let fetched = Forecast.sample.fetched
  let place = Places.home

  var body: some View {
    ScrollView {
      VStack(spacing: 16) {
        frame(158, 158) { SmallWidget(place: place, summary: summary, fetched: fetched) }
        frame(338, 158) { MediumWidget(place: place, summary: summary, fetched: fetched) }
        frame(160, 72, padding: 0) { LockWidget(summary: summary, fetched: fetched) }
        frame(158, 158) { SmallWidget(place: place, summary: nil, fetched: fetched) }
      }
      .padding()
    }
  }

  /// A widget's frame, with the margins and background the system gives it.
  func frame(_ w: CGFloat, _ h: CGFloat, padding: CGFloat = 16, @ViewBuilder _ content: () -> some View) -> some View {
    content().padding(padding).frame(width: w, height: h).background(.fill.tertiary, in: .rect(cornerRadius: 20))
  }
}
