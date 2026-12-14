import SwiftUI
import RainsusCore

/// The page's plots card (plot(), cols, line, drawPlots(), select()): the readout, then one sideways scroll view in
/// which the plots stand one under another and move together, about a day a screen. The scale column, the titles and
/// the readouts stay put while the plots scroll, as the page's `position: sticky; left: 0`.
struct Plots: View {
  let model: Model
  /// the scroll view's width, the page's vw
  @State private var width: CGFloat = 0
  @State private var open = [false, false, false]
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    if let s = model.summary {
      let W = max(12, (width - 24) / 24), r = s.hourReadout(model.hour)
      let m = (s.hourly.mm.dropFirst().compactMap { $0 }.max() ?? 0).rounded(.up)
      let t = s.temp.compactMap { $0 }
      let ten = { (a: [Double?]) in max(10, ((a.compactMap { $0 }.max() ?? 0) / 10).rounded(.up) * 10) }
      let folded = [
        ("Temperature", "°C", "t", "Temperature in degrees Celsius, average of all sources", s.temp,
         ((t.min() ?? 0) - 1).rounded(.down), ((t.max() ?? 0) + 1).rounded(.up)),
        ("Wind", "km/h", "w", "Wind speed in km/h, average of all sources", s.wind, 0, ten(s.wind)),
        ("Gusts", "km/h", "g", "Wind gusts in km/h, average of all sources", s.gusts, 0, ten(s.gusts)),
      ]
      VStack(alignment: .leading, spacing: 8) {
        readout(r[0]).accessibilityIdentifier("hour-readout")
        ScrollViewReader { proxy in
          ScrollView(.horizontal) {
            ZStack(alignment: .topLeading) {
              // where a jump scrolls to: marker k at x = k × W
              HStack(spacing: 0) { ForEach(0..<s.last, id: \.self) { Color.clear.frame(width: W, height: 0).id($0) } }
              VStack(alignment: .leading, spacing: 4) {
                title("Rain per hour", "mm").font(.headline).pinned(width)
                plot(s, W, "plot-rain", "Rain per hour in millimetres, averaged over all sources, one column per hour; filled where sources agree, outlined where they split",
                     138, 0, max(2, m + m.truncatingRemainder(dividingBy: 2)), columns(s, W, s.hourly.mm, 0.05))
                title("Chance of rain", "%").font(.headline).pinned(width)
                plot(s, W, "plot-chance", "Chance of rain per hour in percent, one column per hour; filled where sources agree, outlined where they split",
                     122, 0, 100, columns(s, W, s.hourly.chance, 1e-6))
                ForEach(0..<3, id: \.self) { k in
                  let f = folded[k]
                  Divider().pinned(width)
                  DisclosureGroup(isExpanded: $open[k]) {
                    readout(r[k + 1]).accessibilityIdentifier("readout-\(f.2)")
                      .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 4)
                  } label: {
                    title(f.0, f.1).fontWeight(.semibold).frame(minHeight: 44)
                  }
                  .tint(.primary)
                  .pinned(width)
                  if open[k] { plot(s, W, "plot-\(f.2)", f.3, 122, f.5, f.6, line(W, f.4)) }
                }
              }
            }
            .frame(width: 24 + CGFloat(s.last) * W, alignment: .leading)
          }
          .scrollIndicators(.hidden)
          .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
          .task(id: model.jump) {
            guard let j = model.jump else { return }
            withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo(min(max(0, j - 2), s.last - 1), anchor: .leading) }
            model.jump = nil
          }
        }
      }
      .card()
    }
  }

  func readout(_ s: String) -> some View { Text(s).font(.caption).monospacedDigit().foregroundStyle(.secondary) }

  func title(_ name: String, _ unit: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 6) {
      Text(name)
      Text(unit).font(.subheadline).fontWeight(.regular).foregroundStyle(.secondary)
    }
  }

  /// The page's plot(): the scale column beside a plot `h` high, from lo to hi. The drawing area runs from 20 under the
  /// top to `b`, 22 over the bottom; `marks` draws the columns or the line, given y(v) and b.
  func plot(_ s: Summary, _ W: CGFloat, _ id: String, _ label: String, _ h: CGFloat, _ lo: Double, _ hi: Double,
            _ marks: @escaping (inout GraphicsContext, (Double) -> CGFloat, CGFloat) -> Void) -> some View {
    let b = h - 22, w = CGFloat(s.last) * W, mid = (lo + hi) / 2, sel = model.hour
    let y = { (v: Double) in b - CGFloat((v - lo) / (hi - lo)) * (b - 20) }
    let small = Font.system(size: 10), axis = GraphicsContext.Shading.color(.secondary.opacity(0.7))
    return HStack(spacing: 0) {
      Canvas { c, _ in
        for v in [hi, mid, lo] {   // one decimal at most, no trailing zero
          let n = fixed(v, 1)
          c.draw(Text(n.hasSuffix(".0") ? String(n.dropLast(2)) : n).font(small).foregroundStyle(.secondary),
                 at: CGPoint(x: 19, y: y(v)), anchor: .trailing)
        }
      }
      .frame(width: 24, height: h)
      .background(Color(.secondarySystemGroupedBackground))
      .pinned()
      .zIndex(1)
      .accessibilityHidden(true)
      Canvas { c, _ in
        c.fill(Path(CGRect(x: CGFloat(sel - 1) * W, y: 16, width: W, height: b - 16)), with: .color(.primary.opacity(0.07)))
        var grid = Path()
        for v in [lo, mid, hi] { grid.move(to: CGPoint(x: 0, y: y(v))); grid.addLine(to: CGPoint(x: w, y: y(v))) }
        c.stroke(grid, with: .style(.separator), lineWidth: 1)
        var midnights = Path(), ticks = Path()
        let step = CGFloat([1, 2, 3, 6].first { CGFloat($0) * W >= 36 } ?? 6)
        var m0: Int?
        for (i, k) in s.keys.enumerated() {
          let x = CGFloat(i) * W, hr = Int(k.dropFirst(11).prefix(2))!, major = hr % Int(step) == 0
          ticks.move(to: CGPoint(x: x, y: b)); ticks.addLine(to: CGPoint(x: x, y: b + (major ? 5 : 3)))
          if major && x > 8 && x < w - 8 {
            c.draw(Text(k.dropFirst(11).prefix(2)).font(small).foregroundStyle(.secondary), at: CGPoint(x: x, y: b + 18),
                   anchor: .bottom)
          }
          if hr == 0 {
            m0 = m0 ?? i
            midnights.move(to: CGPoint(x: x, y: 0)); midnights.addLine(to: CGPoint(x: x, y: b))
            if x < w - 50 { day(&c, s.dayName(k), x + 5) }
          }
        }
        if m0 != 0 && (m0 == nil || CGFloat(m0!) * W >= 60) { day(&c, s.dayName(s.keys[0]), 4) }
        c.stroke(midnights, with: axis, lineWidth: 1)
        marks(&c, y, b)
        c.stroke(ticks, with: axis, lineWidth: 1)
      }
      .frame(width: w, height: h)
      .contentShape(Rectangle())
      .onTapGesture { p in model.hour = min(s.last, max(1, Int(p.x / W) + 1)) }
      .accessibilityElement()
      .accessibilityLabel(label)
      .accessibilityAddTraits(.isImage)
      .accessibilityIdentifier(id)
    }
  }

  /// a day's name at the top of a plot
  func day(_ c: inout GraphicsContext, _ name: String, _ x: CGFloat) {
    c.draw(Text(name).font(.system(size: 10, weight: .semibold)).foregroundStyle(.primary), at: CGPoint(x: x, y: 13),
           anchor: .bottomLeading)
  }

  /// The page's cols: a column an interval from `min`, filled where the sources agree, outlined (inset by half the
  /// stroke) where they split.
  func columns(_ s: Summary, _ W: CGFloat, _ vals: [Double?], _ min: Double) -> (inout GraphicsContext, (Double) -> CGFloat, CGFloat) -> Void {
    { c, y, b in
      for j in 1...s.last {
        guard let v = vals[j], v >= min else { continue }
        let x = CGFloat(j - 1) * W, top = y(v)
        if s.hourly.agree[j] {
          c.fill(Path(roundedRect: CGRect(x: x + 1, y: top, width: W - 2, height: b - top), cornerRadius: 2), with: .color(Theme.rain))
        } else {
          let r = Path(roundedRect: CGRect(x: x + 1.75, y: top + 0.75, width: W - 3.5, height: Swift.max(0, b - top - 1.5)), cornerRadius: 2)
          c.fill(r, with: .color(Theme.rain.opacity(Theme.splitOpacity)))
          c.stroke(r, with: .color(Theme.rain), lineWidth: Theme.splitStroke)
        }
      }
    }
  }

  /// The page's line: a 2-point line through the means at x = i × W, broken where a mean is nil.
  func line(_ W: CGFloat, _ vals: [Double?]) -> (inout GraphicsContext, (Double) -> CGFloat, CGFloat) -> Void {
    { c, y, _ in
      var p = Path(), gap = true
      for (i, v) in vals.enumerated() {
        guard let v else { gap = true; continue }
        let pt = CGPoint(x: CGFloat(i) * W, y: y(v))
        if gap { p.move(to: pt) } else { p.addLine(to: pt) }
        gap = false
      }
      c.stroke(p, with: .color(Theme.rain), lineWidth: 2)
    }
  }
}

private extension View {
  /// Stays at the scroll view's left edge while the plots scroll (the page's `position: sticky; left: 0`); with a
  /// width, as wide as the scroll view.
  func pinned(_ width: CGFloat? = nil) -> some View {
    frame(width: width, alignment: .leading)
      .visualEffect { c, p in c.offset(x: -p.frame(in: .scrollView(axis: .horizontal)).minX) }
  }
}
