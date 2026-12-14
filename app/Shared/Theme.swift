import SwiftUI

enum Theme {
  /// The page's one colour, `--rain` in `:root` of public/index.html: #1565c0 in light, #4c9bf0 in dark.
  static let rain = Color(UIColor { $0.userInterfaceStyle == .dark
    ? UIColor(red: 0x4c / 255, green: 0x9b / 255, blue: 0xf0 / 255, alpha: 1)
    : UIColor(red: 0x15 / 255, green: 0x65 / 255, blue: 0xc0 / 255, alpha: 1) })
  /// A split column, as on the page: the rain colour at this opacity inside, and a stroke this wide.
  static let splitOpacity = 0.14
  static let splitStroke: CGFloat = 1.5
}
