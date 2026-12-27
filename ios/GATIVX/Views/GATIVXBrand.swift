import SwiftUI

enum GATIVXBrand {
    static let acronymPrefix = "GOAL | ACTIVITY | TRACKING | INSIGHT | VITALITY | E"
    static let acronymAccentLetter = "X"
    static let acronymSuffix = "CELLENCE"
    static let acronym = "GOAL | ACTIVITY | TRACKING | INSIGHT | VITALITY | EXCELLENCE"
    static let orange = Color(red: 0.953, green: 0.420, blue: 0.086) // #F36B16
    static let midnightNavy = Color(red: 0.039, green: 0.102, blue: 0.227) // #0A1A3A
    static let pureWhite = Color(red: 1, green: 1, blue: 1) // #FFFFFF
    static let champagneGold = Color(red: 0.773, green: 0.631, blue: 0.416) // #C5A16B
    static let darkSurfacePillText = Color(red: 0.15, green: 0.21, blue: 0.32)
}

/// Renders the unified GATIVX acronym on one line with only the `X` in `EXCELLENCE`
/// scaled one point larger in Midnight Navy (`#0A1A3A`). On dark/navy surfaces, a
/// compact bright capsule preserves legibility for the Midnight Navy `X`.
struct GATIVXAcronymText: View {
    let fontSize: CGFloat
    var weight: Font.Weight = .heavy
    var tracking: CGFloat = 0.2
    var minimumScaleFactor: CGFloat = 0.62
    var baseColor: Color = .primary
    var onDarkSurface: Bool = false

    private var effectiveBaseColor: Color {
        onDarkSurface ? GATIVXBrand.darkSurfacePillText : baseColor
    }

    private var styledText: Text {
        Text(GATIVXBrand.acronymPrefix)
            .font(.system(size: fontSize, weight: weight, design: .rounded))
            .foregroundColor(effectiveBaseColor)
        + Text(GATIVXBrand.acronymAccentLetter)
            .font(.system(size: fontSize + 1, weight: .black, design: .rounded))
            .foregroundColor(Color(red: 0.953, green: 0.420, blue: 0.086))
        + Text(GATIVXBrand.acronymSuffix)
            .font(.system(size: fontSize, weight: weight, design: .rounded))
            .foregroundColor(effectiveBaseColor)
    }

    var body: some View {
        styledText
            .tracking(tracking)
            .lineLimit(1)
            .minimumScaleFactor(minimumScaleFactor)
            .padding(.horizontal, onDarkSurface ? 7 : 0)
            .padding(.vertical, onDarkSurface ? 1.5 : 0)
            .background {
                if onDarkSurface {
                    Capsule()
                        .fill(Color.white.opacity(0.92))
                }
            }
            .accessibilityLabel(GATIVXBrand.acronym)
    }
}

struct GATIVXBrandSignatureView: View {
    let isNight: Bool

    var body: some View {
        VStack(spacing: 5) {
            GATIVXAcronymText(
                fontSize: 8,
                weight: .heavy,
                tracking: 0.25,
                minimumScaleFactor: 0.65,
                baseColor: .primary,
                onDarkSurface: isNight
            )
            Text("Gati = movement, speed, progress")
                .font(.system(size: 9, weight: .medium, design: .rounded))
            Text("Param IT Solutions™, Belgaum")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
        }
        .foregroundStyle(isNight ? Color.white.opacity(0.88) : Color.primary)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("gativx-brand-signature")
    }
}
