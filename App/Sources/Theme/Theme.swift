import SwiftUI

/// Première — unités du canevas tvOS 1920 × 1080.
enum Theme {
    enum Palette {
        static func rgb(_ value: Int) -> Color {
            Color(red: Double(value >> 16) / 255, green: Double((value >> 8) & 255) / 255,
                  blue: Double(value & 255) / 255)
        }
        static let night = rgb(0x0E090A)
        static let surface = rgb(0x302A28)
        static let nightRaised = surface
        static let surfaceFocused = rgb(0x453A35)
        static let stroke = rgb(0x514842)
        static let glass = surface
        static let glassSelected = surfaceFocused
        static let focusFill = rgb(0xFF3915)
        static let onFocus = Color.white
        static let onFocusSecondary = Color.white
        static let textPrimary = rgb(0xFFF3DE)
        static let textSecondary = rgb(0xCBBFB2)
        static let textTertiary = textSecondary
        static let moon = textPrimary
        static let ember = focusFill
        static let archive = rgb(0x985140)
        static let danger = rgb(0xFF8067)
        static let backdrop = night
        static let scrimBottom = LinearGradient(colors: [.clear, night], startPoint: .top, endPoint: .bottom)
        static let scrimTop = LinearGradient(colors: [night, .clear], startPoint: .top, endPoint: .bottom)
        static let scrimLeading = LinearGradient(colors: [night, .clear], startPoint: .leading, endPoint: .trailing)

        static func station(_ name: String) -> Color {
            let hues = [0x620010, 0x215548, 0xAB3D22, 0x592938, 0x525C1B, 0x6C4331]
            let index = name.utf8.reduce(0) { ($0 * 31 + Int($1)) % hues.count }
            return rgb(hues[index])
        }
    }

    enum Typeface {
        private static func face(_ weight: String, _ size: CGFloat) -> Font {
            .custom("Manrope-" + weight, fixedSize: max(24, size))
        }
        static func hero(_ size: CGFloat = 104) -> Font { face("ExtraBold", size).leading(.tight) }
        static func display(_ size: CGFloat) -> Font { face("ExtraBold", size) }
        static func title(_ size: CGFloat = 38) -> Font { face("Bold", size) }
        static func programme(_ size: CGFloat = 32) -> Font { face("SemiBold", size) }
        static func body(_ size: CGFloat = 32) -> Font { face("Medium", size) }
        static func label(_ size: CGFloat = 32) -> Font { face("SemiBold", size) }
        static func caption(_ size: CGFloat = 24) -> Font { face("Medium", size) }
        static func section(_ size: CGFloat = 32) -> Font { face("ExtraBold", size) }
        static func time(_ size: CGFloat = 28) -> Font { face("Medium", size).monospacedDigit() }
    }

    enum Metrics {
        static let safeHorizontal: CGFloat = 80
        static let railWidth: CGFloat = 414
        static let contentLeading: CGFloat = 80
        static let safeVertical: CGFloat = 60
        static let corner: CGFloat = 18
        static let cornerSmall: CGFloat = 16
        static let logoSize = CGSize(width: 120, height: 72)
        static let rowLogo = CGSize(width: 150, height: 84)
    }

    enum Motion {
        static let quick = Animation.easeOut(duration: 0.16)
        static let focus = Animation.spring(response: 0.32, dampingFraction: 0.78)
        static let standard = Animation.easeInOut(duration: 0.28)
        static let panel = Animation.spring(response: 0.38, dampingFraction: 0.88)
        static let backdrop = Animation.easeInOut(duration: 0.6)
    }
}

// MARK: - Retour vers la barre du haut

private struct BackToTopBarKey: EnvironmentKey {
    static var defaultValue: () -> Void { {} }
}

extension EnvironmentValues {
    /// Bouton Retour : remonte le focus vers la capsule de navigation (comportement tvOS
    /// standard des onglets). Depuis la capsule, Retour quitte l'application.
    var backToTopBar: () -> Void {
        get { self[BackToTopBarKey.self] }
        set { self[BackToTopBarKey.self] = newValue }
    }
}

// MARK: - Focus inversé

private struct OnFocusKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var onFocusPill: Bool {
        get { self[OnFocusKey.self] }
        set { self[OnFocusKey.self] = newValue }
    }
}

private struct AdaptiveText: ViewModifier {
    enum Level { case primary, secondary, tertiary }
    let level: Level
    @Environment(\.onFocusPill) private var onPill

    func body(content: Content) -> some View {
        content.foregroundStyle(color)
    }

    private var color: Color {
        switch (level, onPill) {
        case (.primary, false): return Theme.Palette.textPrimary
        case (.secondary, false): return Theme.Palette.textSecondary
        case (.tertiary, false): return Theme.Palette.textTertiary
        case (.primary, true): return Theme.Palette.onFocus
        case (.secondary, true), (.tertiary, true): return Theme.Palette.onFocusSecondary
        }
    }
}

extension View {
    func primaryText() -> some View { modifier(AdaptiveText(level: .primary)) }
    func secondaryText() -> some View { modifier(AdaptiveText(level: .secondary)) }
    func tertiaryText() -> some View { modifier(AdaptiveText(level: .tertiary)) }

    func sectionHeader() -> some View {
        self.font(Theme.Typeface.section())
            .foregroundStyle(Theme.Palette.textTertiary)
    }
}

struct GlassRowButtonStyle: ButtonStyle {
    var isSelected = false
    var cornerRadius: CGFloat = Theme.Metrics.cornerSmall
    var horizontalPadding: CGFloat = 22
    var verticalPadding: CGFloat = 12

    func makeBody(configuration: Configuration) -> some View {
        StyledLabel(configuration: configuration, isSelected: isSelected, cornerRadius: cornerRadius,
             horizontalPadding: horizontalPadding, verticalPadding: verticalPadding)
    }

    private struct StyledLabel: View {
        let configuration: ButtonStyleConfiguration
        let isSelected: Bool
        let cornerRadius: CGFloat
        let horizontalPadding: CGFloat
        let verticalPadding: CGFloat
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .environment(\.onFocusPill, isFocused)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: min(cornerRadius, 20), style: .continuous)
                        .fill(isFocused ? Theme.Palette.focusFill : (isSelected ? Theme.Palette.glassSelected : Theme.Palette.glass))
                )
                .animation(Theme.Motion.quick, value: isFocused)
                .animation(Theme.Motion.quick, value: configuration.isPressed)
        }
    }
}

struct PlainRowButtonStyle: ButtonStyle {
    var isSelected = false
    var cornerRadius: CGFloat = 16
    var horizontalPadding: CGFloat = 18
    var verticalPadding: CGFloat = 14

    func makeBody(configuration: Configuration) -> some View {
        StyledLabel(configuration: configuration, isSelected: isSelected, cornerRadius: cornerRadius,
                    horizontalPadding: horizontalPadding, verticalPadding: verticalPadding)
    }

    private struct StyledLabel: View {
        let configuration: ButtonStyleConfiguration
        let isSelected: Bool
        let cornerRadius: CGFloat
        let horizontalPadding: CGFloat
        let verticalPadding: CGFloat
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .environment(\.onFocusPill, isFocused)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: min(cornerRadius, 20), style: .continuous)
                        .fill(isFocused ? Theme.Palette.focusFill : (isSelected ? Theme.Palette.glass : Color.clear))
                )
                .animation(Theme.Motion.quick, value: isFocused)
                .animation(Theme.Motion.quick, value: configuration.isPressed)
        }
    }
}

// MARK: - Images focalisables

private struct CardFocusKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var cardFocused: Bool {
        get { self[CardFocusKey.self] }
        set { self[CardFocusKey.self] = newValue }
    }
}

/// Bouton « image » : ne dessine rien lui-même, l'image réagit via `artworkFocus`.
struct ArtworkButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        StyledLabel(configuration: configuration)
    }

    private struct StyledLabel: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .environment(\.cardFocused, isFocused)
                .animation(Theme.Motion.quick, value: configuration.isPressed)
        }
    }
}

private struct ArtworkFocus: ViewModifier {
    let cornerRadius: CGFloat
    let glow: Color
    @Environment(\.cardFocused) private var isFocused

    func body(content: Content) -> some View {
        content
            .clipShape(RoundedRectangle(cornerRadius: min(cornerRadius, 20), style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Theme.Palette.focusFill, lineWidth: 6)
                    .opacity(isFocused ? 1 : 0)
            )
            .animation(Theme.Motion.focus, value: isFocused)
    }
}

extension View {
    func artworkFocus(cornerRadius: CGFloat = 20, glow: Color = Theme.Palette.moon) -> some View {
        modifier(ArtworkFocus(cornerRadius: 0, glow: glow))
    }

    func shelfFade() -> some View { clipped() }

    /// Liste verticale qui s'efface en haut et en bas de l'écran.
    func listFade(top: CGFloat = 16, bottom: CGFloat = 90) -> some View {
        mask(
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: top)
                Rectangle()
                LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: bottom)
            }
        )
    }
}

/// « ● En direct », en braise.
struct LiveMark: View {
    var size: CGFloat = 26

    var body: some View {
        HStack(spacing: size * 0.38) {
            Circle().fill(Theme.Palette.textPrimary).frame(width: size * 0.46, height: size * 0.46)
            Text("En direct").font(Theme.Typeface.label(size)).foregroundStyle(Theme.Palette.textPrimary)
        }
        .fixedSize()
    }
}

/// Fine barre de progression.
struct ProgressLine: View {
    var progress: Double
    var tint: Color = Theme.Palette.textPrimary
    var height: CGFloat = 4
    @Environment(\.onFocusPill) private var onPill

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(onPill ? Theme.Palette.onFocus.opacity(0.15) : Color.white.opacity(0.16))
                Capsule().fill(tint).frame(width: max(height, proxy.size.width * min(1, max(0, progress))))
            }
        }
        .frame(height: height)
    }
}

/// Pastille d'état (« DIRECT », « REPLAY »).
struct StatusBadge: View {
    enum Kind { case live, replay, startOver }
    var kind: Kind

    var body: some View {
        Text(label)
            .font(Theme.Typeface.caption(19).weight(.bold))
            .tracking(1.2)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(Capsule().fill(color))
            .foregroundStyle(.white)
    }

    private var label: String {
        switch kind {
        case .live: return "DIRECT"
        case .replay: return "REPLAY"
        case .startOver: return "DEPUIS LE DÉBUT"
        }
    }

    private var color: Color {
        switch kind {
        case .live: return Theme.Palette.ember
        case .replay, .startOver: return Theme.Palette.archive.opacity(0.9)
        }
    }
}

/// Petite étiquette de métadonnée (« FHD », « Replay 7 j »).
struct MetaTag: View {
    let text: String
    var systemImage: String?
    @Environment(\.onFocusPill) private var onPill

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage { Image(systemName: systemImage) }
            Text(text)
        }
        .font(Theme.Typeface.caption(18).weight(.semibold))
        .padding(.horizontal, 10)
        .padding(.vertical, 3)
        .background(Capsule().fill(onPill ? Theme.Palette.onFocus.opacity(0.1) : Color.white.opacity(0.12)))
        .foregroundStyle(onPill ? Theme.Palette.onFocusSecondary : Theme.Palette.textSecondary)
    }
}

private let clockFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "fr_FR")
    formatter.dateFormat = "HH:mm"
    return formatter
}()

extension Date {
    /// « 20:45 » (24 h) dans le fuseau de l'appareil, quelle que soit la langue de l'Apple TV.
    var clockText: String {
        clockFormatter.timeZone = .current
        return clockFormatter.string(from: self)
    }
}

struct MinuitMark: View {
    var size: CGFloat
    var body: some View {
        Image("LeSeuil").resizable().scaledToFit()
            .frame(width: size * 52 / 64, height: size)
            .accessibilityHidden(true)
    }
}

/// Triangle « lecture » aux coins adoucis.
struct PlayTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let corner = min(rect.width, rect.height) * 0.12
        let a = CGPoint(x: rect.minX, y: rect.minY)
        let b = CGPoint(x: rect.minX, y: rect.maxY)
        let c = CGPoint(x: rect.maxX, y: rect.midY)
        path.move(to: CGPoint(x: (a.x + c.x) / 2, y: (a.y + c.y) / 2))
        path.addArc(tangent1End: a, tangent2End: b, radius: corner)
        path.addArc(tangent1End: b, tangent2End: c, radius: corner)
        path.addArc(tangent1End: c, tangent2End: a, radius: corner)
        path.closeSubpath()
        return path
    }
}
