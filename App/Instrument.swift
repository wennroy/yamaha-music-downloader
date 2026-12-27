import SwiftUI

/// Schematic of the front rail, red felt and all 88 keys of the P-125.
struct Instrument: View {
  var body: some View {
    Canvas { context, size in
      let scale = min(size.width / 720, size.height / 172)
      context.translateBy(x: (size.width - 720 * scale) / 2, y: (size.height - 172 * scale) / 2)
      context.scaleBy(x: scale, y: scale)
      func block(
        _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ colors: [Color]
      ) {
        let box = Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
        context.fill(
          box,
          with: .linearGradient(
            Gradient(colors: colors), startPoint: CGPoint(x: x, y: y),
            endPoint: CGPoint(x: x, y: y + h)))
      }
      func gray(_ n: Double) -> Color { Color(white: n) }
      block(2, 17, 716, 144, 10, [gray(0.34), gray(0.08), gray(0.03)])
      block(2, 12, 716, 142, 9, [gray(0.34), gray(0.17), gray(0.12)])
      block(11, 14, 698, 58, 3, [gray(0.19), gray(0.125)])
      for x0: CGFloat in [24, 559] {
        for y in 0...9 {
          for x in 0...73 {
            let p = CGRect(
              x: x0 + CGFloat(x) * 1.86, y: 22 + CGFloat(y) * 1.72, width: 1.1, height: 1.1)
            context.fill(Path(ellipseIn: p), with: .color(.black.opacity(0.78)))
          }
        }
      }
      context.draw(
        Text("YAMAHA").font(.system(size: 8.4, weight: .bold)).tracking(1.2).foregroundColor(
          gray(0.72)), at: CGPoint(x: 360, y: 31))
      context.draw(
        Text("P-125").font(.system(size: 7, weight: .medium)).italic().foregroundColor(gray(0.63)),
        at: CGPoint(x: 671, y: 54))
      block(24, 49, 10, 10, 5, [gray(0.35), gray(0.06)])
      block(43, 52, 42, 3, 1, [gray(0.03)])
      block(62, 48, 7, 11, 1, [gray(0.39), gray(0.05)])
      for i in 0..<20 {
        let x = 107 + CGFloat(i) * 18 + (i >= 6 ? 15 : 0) + (i >= 10 ? 15 : 0)
        block(x, 51, 13, 7, 2, [gray(0.36), gray(0.065)])
        block(x + 3, 47, 7, 0.8, 0, [gray(0.48)])
        if [3, 11].contains(i) { block(x + 5, 51, 3, 2, 0.5, [Color.red]) }
      }
      block(19, 66, 682, 86, 2, [.black])
      block(22, 67, 676, 2, 0, [Color(red: 0.69, green: 0.10, blue: 0.13)])
      for i in 0..<52 {
        let left = 22 + CGFloat(i) * 13
        block(left, 69, 12.6, 81, 1.6, [gray(0.86), gray(0.99), gray(0.93), gray(0.74)])
        block(left, 69, 12.6, 76, 1.4, [gray(0.74), gray(0.95), gray(0.98), .white])
      }
      for i in 0..<51 where ![1, 4].contains(i % 7) {
        let left = 31 + CGFloat(i) * 13
        block(left + 0.9, 69, 8.2, 49, 1, [.black.opacity(0.3)])
        block(left, 69, 7.9, 48, 1.2, [.black, gray(0.1), .black])
        block(left + 0.6, 69, 6.6, 43, 0.7, [gray(0.015), gray(0.13), gray(0.24)])
      }
    }.aspectRatio(720 / 172, contentMode: .fit)
      .shadow(color: .black.opacity(0.27), radius: 8, x: 0, y: 7)
      .accessibilityLabel("Yamaha P-125")
  }
}
