import Foundation

/// Fetches a place's forecast from Open-Meteo and IMS, keeping the last answers as files in `directory`
/// (`<id>.open-meteo.json`, `<id>.ims.json`; a file's date is when it was fetched). Asks at most once in 15 minutes.
public struct Source: Sendable {
  let directory: URL
  let session: URLSession
  public init(directory: URL, session: URLSession = .shared) { self.directory = directory; self.session = session }

  public func load(_ place: Place, now: Date = Date()) async -> Forecast? {
    let fm = FileManager.default
    let omFile = directory.appendingPathComponent("\(place.id).open-meteo.json")
    let imsFile = directory.appendingPathComponent("\(place.id).ims.json")
    let old = (try? Data(contentsOf: omFile)).flatMap { om in
      ((try? fm.attributesOfItem(atPath: omFile.path))?[.modificationDate] as? Date).flatMap { date in
        try? Forecast(openMeteo: om, ims: try? Data(contentsOf: imsFile), fetched: date)
      }
    }
    if let old, now.timeIntervalSince(old.fetched) < 15 * 60 { return old }

    // the page's address, exactly
    let omURL = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=\(place.lat)&longitude=\(place.lon)" +
      "&hourly=temperature_2m,precipitation,wind_speed_10m,wind_gusts_10m&models=\(models.joined(separator: ","))" +
      "&forecast_hours=169&timeformat=unixtime")!
    async let omData = get(omURL)
    async let imsData = get(URL(string: "https://ims.gov.il/he/forecast_data/\(place.id)")!)
    let (om, ims) = await (omData, imsData)
    guard let om, let f = try? Forecast(openMeteo: om, ims: ims, fetched: now) else { return old }

    // 13 models only rather than a mix of ages: an IMS answer that failed removes the old one
    try? fm.createDirectory(at: directory, withIntermediateDirectories: true)
    for (data, file) in [(om, omFile), (ims, imsFile)] {
      if let data, (try? data.write(to: file, options: .atomic)) != nil {
        try? fm.setAttributes([.modificationDate: now], ofItemAtPath: file.path)
      } else { try? fm.removeItem(at: file) }
    }
    return f
  }

  /// The body of a 2xx answer (the page's `r.ok`), else nil.
  func get(_ url: URL) async -> Data? {
    guard let (data, response) = try? await session.data(for: URLRequest(url: url, timeoutInterval: 15)),
          let code = (response as? HTTPURLResponse)?.statusCode, (200..<300).contains(code) else { return nil }
    return data
  }
}
