import Foundation

/// Fetches a place's forecast from Open-Meteo and IMS, keeping the last answers as files in `directory`
/// (`<id>.open-meteo.json`, `<id>.ims.json`; a file's date is when it was fetched). Asks at most once in 15 minutes,
/// whether the last fetch worked or failed (`<id>.failed`, dated when it failed).
public struct Source: Sendable {
  let directory: URL
  let session: URLSession
  public init(directory: URL, session: URLSession = .shared) { self.directory = directory; self.session = session }

  /// No request within this long of the last one, answered or failed: the relay's own cache time, so each copy (the
  /// app, the widget) asks each source at most four times an hour per place, as the design promises.
  public static let wait: TimeInterval = 15 * 60

  /// Loads of one place at the same moment (two widgets of it) share one fetch.
  public func load(_ place: Place, now: Date = Date()) async -> Forecast? {
    await Self.running.join(directory.appendingPathComponent(place.id).path) { await fetch(place, now: now) }
  }
  static let running = Running()
  actor Running {
    var tasks: [String: Task<Forecast?, Never>] = [:]
    func join(_ key: String, _ work: @escaping @Sendable () async -> Forecast?) async -> Forecast? {
      if let t = tasks[key] { return await t.value }
      let t = Task { await work() }
      tasks[key] = t
      defer { tasks[key] = nil }
      return await t.value
    }
  }

  func fetch(_ place: Place, now: Date) async -> Forecast? {
    let fm = FileManager.default
    let omFile = directory.appendingPathComponent("\(place.id).open-meteo.json")
    let imsFile = directory.appendingPathComponent("\(place.id).ims.json")
    let failedFile = directory.appendingPathComponent("\(place.id).failed")
    let date = { (file: URL) in (try? fm.attributesOfItem(atPath: file.path))?[.modificationDate] as? Date }
    let old = (try? Data(contentsOf: omFile)).flatMap { om in
      date(omFile).flatMap { date in
        try? Forecast(openMeteo: om, ims: try? Data(contentsOf: imsFile), fetched: date)
      }
    }
    if let old, now.timeIntervalSince(old.fetched) < Self.wait { return old }
    if let failed = date(failedFile), now.timeIntervalSince(failed) < Self.wait { return old }

    // the page's address, exactly
    let omURL = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=\(place.lat)&longitude=\(place.lon)" +
      "&hourly=temperature_2m,precipitation,wind_speed_10m,wind_gusts_10m&models=\(models.joined(separator: ","))" +
      "&forecast_hours=169&timeformat=unixtime")!
    async let omData = get(omURL)
    async let imsData = get(URL(string: "https://ims.gov.il/he/forecast_data/\(place.id)")!)
    let (om, ims) = await (omData, imsData)
    try? fm.createDirectory(at: directory, withIntermediateDirectories: true)
    guard let om, let f = try? Forecast(openMeteo: om, ims: ims, fetched: now) else {
      if (try? Data().write(to: failedFile)) != nil { try? fm.setAttributes([.modificationDate: now], ofItemAtPath: failedFile.path) }
      return old
    }
    try? fm.removeItem(at: failedFile)

    // 13 models only rather than a mix of ages: an IMS answer that failed removes the old one
    for (data, file) in [(om, omFile), (ims, imsFile)] {
      if let data, (try? data.write(to: file, options: .atomic)) != nil {
        try? fm.setAttributes([.modificationDate: now], ofItemAtPath: file.path)
      } else { try? fm.removeItem(at: file) }
    }
    return f
  }

  /// The body of a 200 answer, else nil.
  func get(_ url: URL) async -> Data? {
    guard let (data, response) = try? await session.data(for: URLRequest(url: url, timeoutInterval: 15)),
          let code = (response as? HTTPURLResponse)?.statusCode, code == 200 else { return nil }
    return data
  }
}
