import SwiftUI
import UIKit

/// Direction artistique « Première » (voir docs/DESIGN.md et design/premiere/guide-visuel.md).
/// Toutes les cotes sont en points d'un écran 1920 × 1080, comme les maquettes.
///
/// - fond noir chaud à grain, textes ivoire, un seul accent : le vermillon de la sélection ;
/// - Manrope partout, jamais sous 24 points ;
/// - sélection : la surface devient vermillon, sans agrandissement, halo, ombre ni déplacement.
enum Theme {
    enum Palette {
        /// Noir chaud, équivalent moyen du grain (`Fond`).
        static let background = Color(red: 14 / 255, green: 9 / 255, blue: 10 / 255)         // #0E090A
        static let textPrimary = Color(red: 255 / 255, green: 243 / 255, blue: 222 / 255)    // #FFF3DE
        static let textSecondary = Color(red: 203 / 255, green: 191 / 255, blue: 178 / 255)  // #CBBFB2
        /// Vermillon : surface sélectionnée, et rien d'autre.
        static let accent = Color(red: 255 / 255, green: 57 / 255, blue: 21 / 255)           // #FF3915
        static let onAccent = Color.white
        /// Boutons et cases au repos.
        static let surface = Color(red: 48 / 255, green: 42 / 255, blue: 40 / 255)           // #302A28
        static let separator = Color(red: 81 / 255, green: 72 / 255, blue: 66 / 255)         // #514842
    }

    enum Typeface {
        enum Weight: String {
            case medium = "Manrope-Medium"
            case semibold = "Manrope-SemiBold"
            case bold = "Manrope-Bold"
            case extrabold = "Manrope-ExtraBold"
        }

        /// Hauteur de ligne naturelle de Manrope, rapportée à la taille.
        static let naturalLineHeight: CGFloat = 1.366

        /// Taille fixe (un téléviseur n'a pas de réglage de taille du texte), jamais sous 24 points.
        static func font(_ weight: Weight, _ size: CGFloat) -> Font { .custom(weight.rawValue, fixedSize: max(24, size)) }
        static func uiFont(_ weight: Weight, _ size: CGFloat) -> UIFont {
            UIFont(name: weight.rawValue, size: max(24, size)) ?? .systemFont(ofSize: max(24, size), weight: .semibold)
        }

        static func title(_ size: CGFloat = 64) -> Font { font(.extrabold, size) }
        static let section = font(.extrabold, 48)
        static let wordmark = font(.extrabold, 52)
        static let button = font(.bold, 36)
        static let compactButton = font(.bold, 28)
        /// Menu, listes, grille et résumés.
        static let body = font(.semibold, 32)
        static let bodyStrong = font(.bold, 32)
        /// Horaires et métadonnées, chiffres alignés.
        static let meta = font(.medium, 28).monospacedDigit()
        static let small = font(.semibold, 24)
    }

    enum Metrics {
        static let safeHorizontal: CGFloat = 80
        static let safeVertical: CGFloat = 60
        /// Bandeau supérieur ; le contenu des écrans commence dessous.
        static let headerHeight: CGFloat = 140
        static let buttonRadius: CGFloat = 20
        static let rowRadius: CGFloat = 16
        static let rowHeight: CGFloat = 104
        /// Sept affiches et leurs six intervalles tiennent dans 1760 points.
        static let poster = CGSize(width: 237.7, height: 354)
        /// Quatre cartes et leurs trois intervalles.
        static let card = CGSize(width: 428, height: 215)
        static let cardSpacing: CGFloat = 16
    }

    enum Motion {
        static let quick = Animation.easeOut(duration: 0.12)
        static let standard = Animation.easeInOut(duration: 0.24)
    }
}

// MARK: - Fond et emblème

/// Grain fourni, plein cadre, sans répétition.
struct AppBackground: View {
    var body: some View {
        Theme.Palette.background
            .overlay { Image("Fond").resizable().scaledToFill() }
            .clipped()
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Emblème « Le Seuil » : le fichier fourni, proportions conservées (432 × 529).
struct Emblem: View {
    var height: CGFloat = 64

    var body: some View {
        Image("Seuil").resizable().interpolation(.high)
            .frame(width: height * 432 / 529, height: height)
            .accessibilityHidden(true)
    }
}

// MARK: - Retour vers le menu

private struct BackToTopBarKey: EnvironmentKey {
    static var defaultValue: () -> Void { {} }
}

extension EnvironmentValues {
    /// Bouton Retour : remonte le focus vers le menu (comportement tvOS standard des onglets).
    /// Depuis le menu, Retour quitte l'application.
    var backToTopBar: () -> Void {
        get { self[BackToTopBarKey.self] }
        set { self[BackToTopBarKey.self] = newValue }
    }
}

// MARK: - Textes sur une surface sélectionnée

private struct OnAccentKey: EnvironmentKey {
    static let defaultValue = false
}

private struct CardFocusKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Vrai dans un élément sélectionné (fond vermillon) : textes et pictogrammes passent en blanc.
    var onAccent: Bool {
        get { self[OnAccentKey.self] }
        set { self[OnAccentKey.self] = newValue }
    }

    /// Vrai dans une affiche ou une carte sélectionnée : cadre et bandeau vermillon.
    var cardFocused: Bool {
        get { self[CardFocusKey.self] }
        set { self[CardFocusKey.self] = newValue }
    }
}

private struct AdaptiveText: ViewModifier {
    let rest: Color
    @Environment(\.onAccent) private var onAccent

    func body(content: Content) -> some View {
        content.foregroundStyle(onAccent ? Theme.Palette.onAccent : rest)
    }
}

/// Texte de liste : graisse 600 au repos, 700 sélectionné.
private struct ListFont: ViewModifier {
    let size: CGFloat
    @Environment(\.onAccent) private var onAccent

    func body(content: Content) -> some View {
        content.font(Theme.Typeface.font(onAccent ? .bold : .semibold, size))
    }
}

extension View {
    func primaryText() -> some View { modifier(AdaptiveText(rest: Theme.Palette.textPrimary)) }
    func secondaryText() -> some View { modifier(AdaptiveText(rest: Theme.Palette.textSecondary)) }
    func listFont(_ size: CGFloat = 32) -> some View { modifier(ListFont(size: size)) }
}

/// Choix d'une liste (catégorie, groupe, saison, menu) : le choix courant reste en ivoire et en
/// gras quand la sélection est ailleurs.
struct ChoiceLabel: View {
    @Environment(\.onAccent) private var onAccent
    let title: String
    let isCurrent: Bool

    var body: some View {
        Text(title)
            .font(isCurrent || onAccent ? Theme.Typeface.bodyStrong : Theme.Typeface.body)
            .foregroundStyle(onAccent ? Theme.Palette.onAccent : (isCurrent ? Theme.Palette.textPrimary : Theme.Palette.textSecondary))
    }
}

// MARK: - Titres

/// Titre à interligne serré (104 / 108, 64 / 72…). La taille baisse par paliers quand un mot ou le
/// nombre de lignes déborde : un mot n'est jamais coupé, un titre long tient sur deux lignes
/// avant d'être tronqué.
struct TitleText: View {
    let text: String
    var size: CGFloat = 104
    var lineHeight: CGFloat = 108
    let width: CGFloat
    var maxLines = 2
    var minSize: CGFloat = 40

    var body: some View {
        let fit = TitleFitter.fit(text, size: size, width: width, maxLines: maxLines, minSize: minSize)
        let natural = fit.size * Theme.Typeface.naturalLineHeight
        let line = (fit.size * lineHeight / size).rounded()
        // Une vue par ligne, rapprochées : l'interligne serré ne rogne pas les accents.
        VStack(alignment: .leading, spacing: line - natural) {
            ForEach(Array(fit.lines.enumerated()), id: \.offset) { _, content in
                Text(content)
                    .font(Theme.Typeface.title(fit.size))
                    .foregroundStyle(Theme.Palette.textPrimary)
                    .lineLimit(1)
                    .frame(height: natural)
            }
        }
        .padding(.vertical, (line - natural) / 2)
        .frame(width: width, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isHeader)
    }
}

@MainActor
enum TitleFitter {
    struct Fit {
        let size: CGFloat
        let lines: [String]
    }

    private static var cache: [String: Fit] = [:]

    static func fit(_ text: String, size: CGFloat, width: CGFloat, maxLines: Int, minSize: CGFloat) -> Fit {
        let key = "\(size)|\(width)|\(maxLines)|\(text)"
        if let known = cache[key] { return known }
        if cache.count > 400 { cache.removeAll() }
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        var candidate = size
        var result = Fit(size: minSize, lines: [text])
        while true {
            let font = Theme.Typeface.uiFont(.extrabold, candidate)
            // Un titre réduit gagne des lignes, dans la même hauteur.
            let allowed = max(maxLines, Int(CGFloat(maxLines) * size / candidate))
            var lines: [String] = []
            var widestWord: CGFloat = 0
            for word in words {
                widestWord = max(widestWord, measure(word, font))
                if let last = lines.last, measure(last + " " + word, font) <= width {
                    lines[lines.count - 1] = last + " " + word
                } else {
                    lines.append(word)
                }
            }
            if widestWord <= width, lines.count <= allowed {
                result = Fit(size: candidate, lines: lines)
                break
            }
            if candidate <= minSize {
                // Encore trop long : la dernière ligne garde le reste, tronqué par la vue.
                let head = lines.prefix(max(0, allowed - 1))
                result = Fit(size: candidate, lines: head + [lines.dropFirst(head.count).joined(separator: " ")])
                break
            }
            candidate = max(minSize, candidate - 4)
        }
        cache[key] = result
        return result
    }

    private static func measure(_ text: String, _ font: UIFont) -> CGFloat {
        ceil((text as NSString).size(withAttributes: [.font: font]).width)
    }
}

/// « Sève 7 • En direct » : éléments séparés par un point ivoire.
struct DottedLine: View {
    let parts: [String]
    var font: Font = Theme.Typeface.body
    var color: Color = Theme.Palette.textPrimary

    var body: some View {
        HStack(spacing: 20) {
            ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                if index > 0 { Circle().fill(color).frame(width: 12, height: 12) }
                Text(part).font(font).foregroundStyle(color).lineLimit(1)
                    // La plus longue partie est tronquée la première.
                    .layoutPriority(-Double(part.count))
            }
        }
    }
}

// MARK: - Boutons

/// Bouton : anthracite au repos, vermillon sélectionné. 88 points (ou 64 pour les actions secondaires).
struct ActionButtonStyle: ButtonStyle {
    var compact = false
    var horizontalPadding: CGFloat?
    var minWidth: CGFloat?
    var dimsWhenDisabled = true

    func makeBody(configuration: Configuration) -> some View {
        StyledLabel(configuration: configuration, compact: compact, horizontalPadding: horizontalPadding ?? (compact ? 24 : 32),
                    minWidth: minWidth, dimsWhenDisabled: dimsWhenDisabled)
    }

    private struct StyledLabel: View {
        let configuration: ButtonStyleConfiguration
        let compact: Bool
        let horizontalPadding: CGFloat
        let minWidth: CGFloat?
        let dimsWhenDisabled: Bool
        @Environment(\.isFocused) private var isFocused
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .labelStyle(ButtonLabelStyle(spacing: compact ? 12 : 18))
                .font(compact ? Theme.Typeface.compactButton : Theme.Typeface.button)
                .foregroundStyle(isFocused ? Theme.Palette.onAccent : Theme.Palette.textPrimary)
                .lineLimit(1)
                .environment(\.onAccent, isFocused)
                .padding(.horizontal, horizontalPadding)
                .frame(minWidth: minWidth)
                .frame(height: compact ? 64 : 88)
                .background(RoundedRectangle(cornerRadius: compact ? Theme.Metrics.rowRadius : Theme.Metrics.buttonRadius)
                    .fill(isFocused ? Theme.Palette.accent : Theme.Palette.surface))
                .opacity(configuration.isPressed ? 0.8 : (isEnabled || !dimsWhenDisabled ? 1 : 0.5))
                .animation(Theme.Motion.quick, value: isFocused)
        }
    }
}

private struct ButtonLabelStyle: LabelStyle {
    let spacing: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: spacing) {
            configuration.icon
            configuration.title
        }
    }
}

/// Ligne (menu, catégorie, chaîne, réglage) : rien au repos, toute la surface vermillon sélectionnée.
struct RowButtonStyle: ButtonStyle {
    var height: CGFloat? = Theme.Metrics.rowHeight
    var horizontalPadding: CGFloat = 28
    /// Faux : largeur du texte (menu, groupes du guide).
    var fillsWidth = true
    /// Trait de séparation sous la ligne, au repos.
    var separator = false

    func makeBody(configuration: Configuration) -> some View {
        StyledLabel(configuration: configuration, height: height, horizontalPadding: horizontalPadding,
                    fillsWidth: fillsWidth, separator: separator)
    }

    private struct StyledLabel: View {
        let configuration: ButtonStyleConfiguration
        let height: CGFloat?
        let horizontalPadding: CGFloat
        let fillsWidth: Bool
        let separator: Bool
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .environment(\.onAccent, isFocused)
                .padding(.horizontal, horizontalPadding)
                .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
                .frame(minHeight: height, maxHeight: height)
                .background(RoundedRectangle(cornerRadius: Theme.Metrics.rowRadius)
                    .fill(isFocused ? Theme.Palette.accent : Color.clear))
                .overlay(alignment: .bottom) {
                    if separator, !isFocused {
                        Rectangle().fill(Theme.Palette.separator).frame(height: 2)
                            .padding(.horizontal, 12).offset(y: 2)
                    }
                }
                .contentShape(Rectangle())
                .opacity(configuration.isPressed ? 0.8 : 1)
                .animation(Theme.Motion.quick, value: isFocused)
        }
    }
}

/// Affiche ou carte : ne dessine rien lui-même, l'image réagit via `selectionFrame`.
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
                .opacity(configuration.isPressed ? 0.8 : 1)
        }
    }
}

private struct SelectionFrame: ViewModifier {
    let title: String
    @Environment(\.cardFocused) private var isFocused

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if isFocused {
                    Text(title)
                        .font(Theme.Typeface.font(.extrabold, 32)).foregroundStyle(Theme.Palette.onAccent)
                        .lineLimit(1).minimumScaleFactor(0.75)
                        .padding(.horizontal, 14)
                        .frame(maxWidth: .infinity).frame(height: 64)
                        // Sans déborder dans la marge de l'écran, au bord gauche d'une grille.
                        .background(Theme.Palette.accent, ignoresSafeAreaEdges: [])
                }
            }
            .overlay { if isFocused { Rectangle().strokeBorder(Theme.Palette.accent, lineWidth: 6) } }
    }
}

extension View {
    /// Sélection d'un visuel : cadre intérieur vermillon de 6 points et bandeau de 64 points
    /// portant le titre. L'image garde sa taille et sa place.
    func selectionFrame(title: String) -> some View { modifier(SelectionFrame(title: title)) }
}

// MARK: - Progression, séparateurs, messages

/// Barre de progression ivoire, avec curseur dans les lecteurs.
struct ProgressLine: View {
    var progress: Double
    var height: CGFloat = 12
    var knob: CGFloat = 0
    @Environment(\.onAccent) private var onAccent

    var body: some View {
        GeometryReader { proxy in
            let position = proxy.size.width * min(1, max(0, progress))
            ZStack(alignment: .leading) {
                Capsule().fill(onAccent ? Color.white.opacity(0.4) : Theme.Palette.separator).frame(height: height)
                Capsule().fill(onAccent ? Color.white : Theme.Palette.textPrimary)
                    .frame(width: max(height, position), height: height)
                if knob > 0 {
                    Circle().fill(Theme.Palette.textPrimary).frame(width: knob, height: knob)
                        .offset(x: min(proxy.size.width - knob, max(0, position - knob / 2)))
                }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: max(height, knob))
    }
}

struct VerticalSeparator: View {
    var body: some View { Rectangle().fill(Theme.Palette.separator).frame(width: 2) }
}

/// Message plein écran : chargement, liste vide, erreur.
struct StatusMessage: View {
    let title: String
    var detail: String?
    var isLoading = false

    var body: some View {
        VStack(spacing: 24) {
            if isLoading { ProgressView().tint(Theme.Palette.textPrimary).scaleEffect(1.4).padding(.bottom, 12) }
            Text(title).font(Theme.Typeface.section).foregroundStyle(Theme.Palette.textPrimary)
            if let detail { Text(detail).font(Theme.Typeface.body).foregroundStyle(Theme.Palette.textSecondary) }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: 1200)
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
