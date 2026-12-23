import XCTest
@testable import RainsusCore

/// Answers what the test sets; nil = the request fails. Records the address of every request.
final class Stub: URLProtocol {
  static let lock = NSLock()
  static var answer: (URL) -> (Int, Data)? = { _ in nil }
  static var asked: [String] = []
  static var error = URLError.Code.notConnectedToInternet
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func stopLoading() {}
  override func startLoading() {
    let url = request.url!
    let a = Stub.lock.withLock { Stub.asked.append(url.absoluteString); return Stub.answer(url) }
    guard let (code, data) = a else { return client!.urlProtocol(self, didFailWithError: URLError(Stub.error)) }
    client!.urlProtocol(self, didReceive: HTTPURLResponse(url: url, statusCode: code, httpVersion: nil, headerFields: nil)!,
                        cacheStoragePolicy: .notAllowed)
    client!.urlProtocol(self, didLoad: data)
    client!.urlProtocolDidFinishLoading(self)
  }
}

final class SourceTests: XCTestCase {
  let om = ForecastTests.om
  let ims = try! Data(contentsOf: ForecastTests.sampleDir.appendingPathComponent("ims.json"))
  let place = Places.home
  var dir: URL!
  var source: Source!
  var omFile: URL { dir.appendingPathComponent("2.open-meteo.json") }
  var imsFile: URL { dir.appendingPathComponent("2.ims.json") }

  override func setUp() {
    dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [Stub.self]
    source = Source(directory: dir, session: URLSession(configuration: config))
    answer(om: 200, ims: 200)
  }
  override func tearDown() { try? FileManager.default.removeItem(at: dir) }

  /// nil = the request fails
  func answer(om omCode: Int?, ims imsCode: Int?) {
    let (om, ims) = (om, ims)
    Stub.lock.withLock {
      Stub.asked = []
      Stub.error = .notConnectedToInternet
      Stub.answer = { url in
        let code = url.host == "api.open-meteo.com" ? omCode : imsCode
        return code.map { ($0, $0 == 200 ? (url.host == "api.open-meteo.com" ? om : ims) : Data("error".utf8)) }
      }
    }
  }
  var asked: [String] { Stub.lock.withLock { Stub.asked } }

  func testCache() async throws {
    let t0 = Date()
    let f = await source.load(place, now: t0)
    XCTAssertEqual(f?.hasIMS, true)
    XCTAssertEqual(f!.fetched.timeIntervalSince1970, t0.timeIntervalSince1970, accuracy: 0.01)
    XCTAssertEqual(asked.sorted(), [
      "https://api.open-meteo.com/v1/forecast?latitude=\(place.lat)&longitude=\(place.lon)" +
        "&hourly=temperature_2m,precipitation,wind_speed_10m,wind_gusts_10m,cloud_cover,relative_humidity_2m,uv_index&models=\(models.joined(separator: ","))" +
        "&forecast_hours=169&timeformat=unixtime",
      "https://ims.gov.il/he/forecast_data/2"])
    XCTAssert(FileManager.default.fileExists(atPath: omFile.path))
    XCTAssert(FileManager.default.fileExists(atPath: imsFile.path))

    answer(om: 200, ims: 200)
    let g = await source.load(place, now: t0.addingTimeInterval(14 * 60))
    XCTAssertEqual(asked, [])
    XCTAssertEqual(g?.hasIMS, true)
    XCTAssertEqual(g!.fetched.timeIntervalSince1970, t0.timeIntervalSince1970, accuracy: 0.01)

    let h = await source.load(place, now: t0.addingTimeInterval(16 * 60))
    XCTAssertEqual(asked.count, 2)
    XCTAssertEqual(h!.fetched.timeIntervalSince1970, t0.addingTimeInterval(16 * 60).timeIntervalSince1970, accuracy: 0.01)
  }

  func testOpenMeteoFails() async {
    let t0 = Date()
    _ = await source.load(place, now: t0)
    for (i, code) in [nil, 500].enumerated() {
      answer(om: code, ims: 200)
      let f = await source.load(place, now: t0.addingTimeInterval(Double(16 + 15 * i) * 60))  // a failure waits 15 minutes
      XCTAssertEqual(asked.count, 2)
      XCTAssertEqual(f?.hasIMS, true)
      XCTAssertEqual(f!.fetched.timeIntervalSince1970, t0.timeIntervalSince1970, accuracy: 0.01)
    }
  }

  func testIMSFails() async {
    let t0 = Date()
    _ = await source.load(place, now: t0)
    answer(om: 200, ims: 500)
    let f = await source.load(place, now: t0.addingTimeInterval(16 * 60))
    XCTAssertEqual(f?.hasIMS, false)
    XCTAssert(f!.rain[13].allSatisfy { $0 == nil })
    XCTAssertFalse(FileManager.default.fileExists(atPath: imsFile.path))
    let g = await source.load(place, now: t0.addingTimeInterval(17 * 60))
    XCTAssertEqual(g?.hasIMS, false)
  }

  /// After a failed fetch, neither source is asked again for 15 minutes; then both are.
  /// A refused request is in the log with its status, and nothing says which place was asked for.
  func testFailuresAreLogged() async throws {
    let log = dir.appendingPathComponent("diagnostics.log")
    Diagnostics.open(log)
    defer { Diagnostics.open(nil); Diagnostics.flush() }
    answer(om: 500, ims: nil)
    _ = await source.load(place)
    Diagnostics.flush()
    let text = try String(contentsOf: log, encoding: .utf8)
    XCTAssertTrue(text.contains(" open-meteo failed status=500\n"), text)
    XCTAssertTrue(text.contains(" ims failed error=NSURLErrorDomain:-1009\n"), text)
    for word in [place.title, "\(place.lat)", "\(place.lon)", "http"] { XCTAssertFalse(text.contains(word), text) }
  }

  func testWaitAfterFailure() async {
    let t0 = Date()
    answer(om: nil, ims: 200)
    let f = await source.load(place, now: t0)
    XCTAssertNil(f)
    XCTAssertEqual(asked.count, 2)
    answer(om: 200, ims: 200)
    let g = await source.load(place, now: t0.addingTimeInterval(15 * 60 - 1))
    XCTAssert(g == nil)
    XCTAssertEqual(asked, [])
    let h = await source.load(place, now: t0.addingTimeInterval(15 * 60))
    XCTAssertNotNil(h)
    XCTAssertEqual(asked.count, 2)
  }

  /// Two loads of one place at the same moment, through two Sources on one folder (two widgets): one request a source.
  func testTogether() async {
    let other = Source(directory: dir, session: source.session)
    async let a = source.load(place)
    async let b = other.load(place)
    let (f, g) = await (a, b)
    XCTAssertNotNil(f)
    XCTAssertNotNil(g)
    XCTAssertEqual(asked.count, 2)
  }

  /// Why the last fetch failed, in the screen's words: "No connection." for a connection error only, else the page's.
  func testFailureWords() async {
    let t0 = Date()
    func fail(_ om: (Int, Data)?, _ error: URLError.Code, at k: Double) async -> String? {
      Stub.lock.withLock { Stub.error = error; Stub.answer = { $0.host == "api.open-meteo.com" ? om : nil } }
      _ = await source.load(place, now: t0.addingTimeInterval(k * 15 * 60))
      return source.failure(place)
    }
    let offline = await fail(nil, .notConnectedToInternet, at: 0)
    XCTAssertEqual(offline, "No connection.")
    let timeout = await fail(nil, .timedOut, at: 1)
    XCTAssertEqual(timeout, "Open-Meteo error: no data.")
    let refused = await fail((503, Data("error".utf8)), .notConnectedToInternet, at: 2)
    XCTAssertEqual(refused, "Open-Meteo error: no data.")
    let empty = await fail((200, Data("{}".utf8)), .notConnectedToInternet, at: 3)
    XCTAssertEqual(empty, "Open-Meteo error: no data.")
    answer(om: 200, ims: 200)
    _ = await source.load(place, now: t0.addingTimeInterval(4 * 15 * 60))
    XCTAssertNil(source.failure(place))
  }

  func testNothingCached() async {
    answer(om: nil, ims: 200)
    let f = await source.load(place)
    XCTAssertNil(f)
    XCTAssertEqual(asked.count, 2)
  }
}
