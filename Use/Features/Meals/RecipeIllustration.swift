import SwiftUI

/// Original, locally rendered editorial-style vector artwork for the curated
/// dishes. There are deliberately no external photos, assets or downloads.
/// The illustration is decorative: the recipe's real title remains visible.
struct RecipeIllustration: View {
    let recipeID: String

    private let cream = Color(red: 0.97, green: 0.92, blue: 0.79)
    private let gold = Color(red: 0.91, green: 0.65, blue: 0.24)
    private let red = Color(red: 0.79, green: 0.27, blue: 0.21)
    private let green = Color(red: 0.25, green: 0.49, blue: 0.27)
    private let brown = Color(red: 0.48, green: 0.27, blue: 0.16)
    private let coral = Color(red: 0.94, green: 0.47, blue: 0.35)

    var body: some View {
        let kind = RecipeIllustrationKind(recipeID: recipeID)
        Canvas { canvas, size in
            var context = canvas
            context.scaleBy(x: size.width / 320, y: size.height / 180)
            context.fill(Path(CGRect(x: 0, y: 0, width: 320, height: 180)),
                         with: .color(background(kind)))
            // Offset rings give a softly textured tabletop and ceramic plate.
            ellipse(&context, 74, 24, 178, 145, .black.opacity(0.10))
            ellipse(&context, 70, 17, 180, 145, cream)
            ellipse(&context, 83, 29, 154, 121, .white.opacity(0.82))
            ellipse(&context, 94, 40, 132, 99, cream)
            switch kind {
            case .eggs:
                for i in 0..<12 {
                    let x = 119.0 + Double(i % 4) * 22, y = 52.0 + Double(i / 4) * 25
                    ellipse(&context, x, y, 35, 29, i.isMultiple(of: 3) ? cream : gold)
                }
                garnish(&context)
            case .tomatoPasta, .mushroomPasta:
                for i in 0..<9 {
                    let x = 110.0 + Double(i % 3) * 31, y = 45.0 + Double(i / 3) * 28
                    noodle(&context, x, y, kind == .tomatoPasta ? red : gold)
                }
                if kind == .tomatoPasta {
                    ellipse(&context, 125, 61, 20, 17, red)
                    ellipse(&context, 178, 95, 20, 17, red)
                } else {
                    for (x, y) in [(123.0, 60.0), (175, 83), (148, 105)] {
                        ellipse(&context, x, y, 24, 16, brown)
                        ellipse(&context, x + 8, y + 9, 8, 15, cream)
                    }
                }
                garnish(&context)
            case .meatballs:
                for (x, y) in [(117.0, 56.0), (154, 47), (178, 84), (129, 94)] {
                    ellipse(&context, x, y, 38, 35, brown)
                    ellipse(&context, x + 5, y + 4, 25, 16, gold.opacity(0.35))
                }
                garnish(&context)
            case .mashedPotatoes:
                for i in 0..<8 {
                    ellipse(&context, 108 + Double(i % 4) * 23, 55 + Double(i / 4) * 28,
                            42, 37, i.isMultiple(of: 2) ? cream : gold.opacity(0.76))
                }
                rounded(&context, 147, 63, 23, 20, 5, gold)
                garnish(&context)
            case .chickenRice:
                grains(&context, color: cream, count: 28)
                for i in 0..<5 {
                    rounded(&context, 125 + Double(i % 3) * 27, 54 + Double(i / 3) * 30,
                            26, 22, 8, gold)
                }
                garnish(&context)
            case .stirFry, .tunaSalad:
                for i in 0..<18 {
                    let x = 108.0 + Double((i * 19) % 98), y = 48.0 + Double((i * 37) % 69)
                    let palette = kind == .stirFry ? [green, red, gold] : [green, cream, coral]
                    rounded(&context, x, y, 16, 11, 5, palette[i % palette.count])
                }
                if kind == .tunaSalad {
                    for i in 0..<4 { noodle(&context, 119 + Double(i % 2) * 49, 58 + Double(i / 2) * 33, gold) }
                }
            case .salmon:
                rounded(&context, 111, 54, 80, 57, 14, coral)
                for i in 0..<4 {
                    rounded(&context, 120 + Double(i) * 16, 63, 5, 37, 2, cream)
                }
                ellipse(&context, 190, 85, 23, 20, gold)
                ellipse(&context, 170, 104, 24, 20, gold)
                garnish(&context)
            case .curry, .soup:
                ellipse(&context, 101, 42, 118, 94, kind == .soup ? red : gold)
                if kind == .curry {
                    grains(&context, color: cream, count: 25)
                } else {
                    for i in 0..<7 {
                        ellipse(&context, 132 + Double(i) * 8, 67 + Double((i * 11) % 30), 12, 8, cream)
                    }
                }
                garnish(&context)
            case .omelette:
                ellipse(&context, 109, 49, 106, 83, gold)
                rounded(&context, 136, 88, 52, 16, 7, cream)
                garnish(&context)
            case .neutral:
                // Neutral decorative empty ceramic plate for unknown IDs.
                ellipse(&context, 113, 56, 95, 66, .white.opacity(0.72))
            }
        }
        .accessibilityHidden(true)
    }

    private func background(_ kind: RecipeIllustrationKind) -> Color {
        switch kind {
        case .tomatoPasta, .soup: Color(red: 0.74, green: 0.42, blue: 0.34)
        case .stirFry, .tunaSalad, .curry: Color(red: 0.43, green: 0.59, blue: 0.42)
        case .salmon, .mushroomPasta: Color(red: 0.41, green: 0.56, blue: 0.60)
        default: Color(red: 0.77, green: 0.64, blue: 0.46)
        }
    }

    private func ellipse(_ c: inout GraphicsContext, _ x: Double, _ y: Double,
                         _ w: Double, _ h: Double, _ color: Color) {
        c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h)), with: .color(color))
    }

    private func rounded(_ c: inout GraphicsContext, _ x: Double, _ y: Double,
                         _ w: Double, _ h: Double, _ radius: Double, _ color: Color) {
        c.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h),
                    cornerRadius: radius), with: .color(color))
    }

    private func noodle(_ c: inout GraphicsContext, _ x: Double, _ y: Double, _ color: Color) {
        var path = Path()
        path.move(to: CGPoint(x: x, y: y))
        path.addCurve(to: CGPoint(x: x + 27, y: y + 18),
                      control1: CGPoint(x: x + 25, y: y - 11),
                      control2: CGPoint(x: x - 8, y: y + 22))
        c.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 7, lineCap: .round))
    }

    private func grains(_ c: inout GraphicsContext, color: Color, count: Int) {
        for i in 0..<count {
            let x = 114.0 + Double((i * 23) % 91), y = 50.0 + Double((i * 41) % 73)
            ellipse(&c, x, y, 11, 7, color)
        }
    }

    private func garnish(_ c: inout GraphicsContext) {
        ellipse(&c, 149, 76, 19, 9, green)
        ellipse(&c, 165, 82, 9, 18, green)
        ellipse(&c, 143, 92, 12, 7, green)
    }
}
