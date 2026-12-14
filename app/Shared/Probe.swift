import Foundation
import RainsusCore

/// Temporary (Tasks 5 and 6 delete it): asks the two addresses tools/record.sh asks for the place, and says how each
/// went, as in "OM 200 48K 0.5s · IMS 200 70K 0.6s" ("failed" for a request that threw).
func probe(_ place: Place) async -> String {
  let models = "ecmwf_ifs,ecmwf_ifs025,ecmwf_aifs025_single,icon_global,icon_eu,gfs_global,ncep_aigfs025,"
    + "meteofrance_arpege_world,meteofrance_arpege_europe,ukmo_global_deterministic_10km,gem_global,jma_gsm,cma_grapes_global"
  async let om = ask("OM", "https://api.open-meteo.com/v1/forecast?latitude=\(place.lat)&longitude=\(place.lon)"
    + "&hourly=temperature_2m,precipitation,wind_speed_10m,wind_gusts_10m&models=\(models)&forecast_hours=169&timeformat=unixtime")
  async let ims = ask("IMS", "https://ims.gov.il/he/forecast_data/\(place.id)")
  return await "\(om) · \(ims)"
}

private func ask(_ name: String, _ address: String) async -> String {
  let start = Date()
  guard let (data, response) = try? await URLSession.shared.data(from: URL(string: address)!) else { return "\(name) failed" }
  let status = (response as? HTTPURLResponse)?.statusCode ?? 0
  return "\(name) \(status) \(data.count / 1024)K " + String(format: "%.1fs", Date().timeIntervalSince(start))
}
