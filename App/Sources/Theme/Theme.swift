import SwiftUI
import UIKit

/// Direction artistique « Éclipse » (voir docs/DESIGN.md).
/// Toutes les cotes sont en points d'un écran 1920 × 1080.
///
/// - fond bleu nuit, l'image du direct en décor, surfaces translucides ;
/// - Geist partout, jamais sous 24 points ;
/// - sélection : la surface devient blanche, texte à l'encre ; l'or de l'éclipse marque le temps
///   (progression, heure actuelle), et rien d'autre.
enum Theme {
    enum Palette {
        /// Bleu nuit, sous toutes les images.
        static let background = Color(red: 7 / 255, green: 10 / 255, blue: 22 / 255)         // #070A16
        static let textPrimary = Color.white
        static let textSecondary = Color.white.opacity(0.66)
        /// Surface sélectionnée, et rien d'autre.
        static let accent = Color.white
        /// Encre, sur une surface sélectionnée.
        static let onAccent = Color(red: 11 / 255, green: 14 / 255, blue: 28 / 255)          // #0B0E1C
        /// Or de l'éclipse : temps écoulé et heure actuelle.
        static let glow = Color(red: 255 / 255, green: 207 / 255, blue: 143 / 255)           // #FFCF8F
        /// Boutons, cartes et cases au repos.
        static let surface = Color.white.opacity(0.14)
        static let separator = Color.white.opacity(0.16)
    }

    enum Typeface {
        enum Weight: String {
            case medium = "Geist-Medium"
            case semibold = "Geist-SemiBold"
            case bold = "Geist-Bold"
            /// Graisse 650, approche resserrée de 2,8 % dans le fichier lui-même.
            case title = "GeistTitre-Bold"
        }

        /// Hauteur de ligne naturelle de Geist, rapportée à la taille.
        static let naturalLineHeight: CGFloat = 1.3

        /// Taille fixe (un téléviseur n'a pas de réglage de taille du texte), jamais sous 24 points.
        static func font(_ weight: Weight, _ size: CGFloat) -> Font { .custom(weight.rawValue, fixedSize: max(24, size)) }
        static func uiFont(_ weight: Weight, _ size: CGFloat) -> UIFont {
            UIFont(name: weight.rawValue, size: max(24, size)) ?? .systemFont(ofSize: max(24, size), weight: .semibold)
        }

        static func title(_ size: CGFloat = 64) -> Font { font(.title, size) }
        static let section = font(.title, 44)
        static let wordmark = font(.title, 52)
        static let button = font(.semibold, 32)
        static let compactButton = font(.semibold, 26)
        /// Menu, listes, grille et résumés.
        static let body = font(.medium, 30)
        static let bodyStrong = font(.semibold, 30)
        /// Horaires et métadonnées, chiffres alignés.
        static let meta = font(.medium, 27).monospacedDigit()
        static let small = font(.medium, 24)
    }

    enum Metrics {
        static let safeHorizontal: CGFloat = 80
        static let safeVertical: CGFloat = 60
        /// Bandeau supérieur ; le contenu des écrans commence dessous.
        static let headerHeight: CGFloat = 140
        static let buttonRadius: CGFloat = 20
        static let rowRadius: CGFloat = 18
        static let rowHeight: CGFloat = 104
        /// Sept affiches et leurs six intervalles tiennent dans 1760 points.
        static let poster = CGSize(width: 237.7, height: 354)
        static let cardSpacing: CGFloat = 16
    }

    enum Motion {
        static let quick = Animation.easeOut(duration: 0.12)
        static let standard = Animation.easeInOut(duration: 0.24)
    }
}

// MARK: - Fond et emblème

/// Bleu nuit, éclairé par le haut.
struct AppBackground: View {
    var body: some View {
        Theme.Palette.background
            .overlay {
                RadialGradient(colors: [Color(red: 32 / 255, green: 44 / 255, blue: 92 / 255), .clear],
                               center: UnitPoint(x: 0.6, y: -0.1), startRadius: 0, endRadius: 1300)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Emblème « Éclipse » : anneau de lumière, éclat à minuit.
struct Emblem: View {
    var height: CGFloat = 64

    var body: some View {
        Image("Eclipse").resizable().interpolation(.high)
            .frame(width: height, height: height)
            .accessibilityHidden(true)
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
    /// Vrai dans un élément sélectionné (fond blanc) : textes et pictogrammes passent à l'encre.
    var onAccent: Bool {
        get { self[OnAccentKey.self] }
        set { self[OnAccentKey.self] = newValue }
    }

    /// Vrai dans une affiche sélectionnée : elle se soulève et montre son titre.
    var cardFocused: Bool {
        get { self[CardFocusKey.self] }
        set { self[CardFocusKey.self] = newValue }
    }
}

private struct AdaptiveText: ViewModifier {
    let rest: Color
    @Environment(\.onAccent) private var onAccent

    func body(content: Content) -> some View {
        content.foregroundStyle(onAccent ? Theme.Palette.onAccent.opacity(rest == Theme.Palette.textPrimary ? 1 : 0.65) : rest)
    }
}

/// Texte de liste : un peu plus gras quand il est sélectionné.
private struct ListFont: ViewModifier {
    let size: CGFloat
    @Environment(\.onAccent) private var onAccent

    func body(content: Content) -> some View {
        content.font(Theme.Typeface.font(onAccent ? .semibold : .medium, size))
    }
}

extension View {
    func primaryText() -> some View { modifier(AdaptiveText(rest: Theme.Palette.textPrimary)) }
    func secondaryText() -> some View { modifier(AdaptiveText(rest: Theme.Palette.textSecondary)) }
    func listFont(_ size: CGFloat = 30) -> some View { modifier(ListFont(size: size)) }
}

/// Choix d'une liste (catégorie, groupe, saison, menu) : le choix courant reste en blanc et en
/// gras quand la sélection est ailleurs.
struct ChoiceLabel: View {
    @Environment(\.onAccent) private var onAccent
    let title: String
    let isCurrent: Bool
    var size: CGFloat = 30

    var body: some View {
        Text(title)
            .font(Theme.Typeface.font(isCurrent || onAccent ? .semibold : .medium, size))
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
            let font = Theme.Typeface.uiFont(.title, candidate)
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

/// « Sève 7 • En direct » : éléments séparés par un point.
struct DottedLine: View {
    let parts: [String]
    var font: Font = Theme.Typeface.body
    var color: Color = Theme.Palette.textPrimary

    var body: some View {
        HStack(spacing: 16) {
            ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                if index > 0 { Circle().fill(color.opacity(0.5)).frame(width: 7, height: 7) }
                Text(part).font(font).foregroundStyle(color).lineLimit(1)
                    // La plus longue partie est tronquée la première.
                    .layoutPriority(-Double(part.count))
            }
        }
    }
}

// MARK: - Boutons

/// Bouton en capsule : translucide au repos, blanc et soulevé sélectionné. 80 points (ou 60 pour les
/// actions secondaires).
struct ActionButtonStyle: ButtonStyle {
    var compact = false
    var horizontalPadding: CGFloat?
    var minWidth: CGFloat?
    var dimsWhenDisabled = true

    func makeBody(configuration: Configuration) -> some View {
        StyledLabel(configuration: configuration, compact: compact, horizontalPadding: horizontalPadding ?? (compact ? 28 : 36),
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
                .frame(height: compact ? 60 : 80)
                .background {
                    // Ombre de la capsule seule : posée sur l'ensemble, elle grise aussi le texte.
                    Capsule().fill(isFocused ? Theme.Palette.accent : Theme.Palette.surface)
                        .shadow(color: .black.opacity(isFocused ? 0.45 : 0), radius: 18, y: 10)
                }
                .scaleEffect(isFocused ? 1.05 : 1)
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

/// Ligne (catégorie, chaîne, réglage) : rien au repos, toute la surface blanche sélectionnée.
struct RowButtonStyle: ButtonStyle {
    var height: CGFloat? = Theme.Metrics.rowHeight
    var horizontalPadding: CGFloat = 28
    /// Faux : largeur du texte (menu, groupes du guide).
    var fillsWidth = true
    /// Trait de séparation sous la ligne, au repos.
    var separator = false
    /// Carte : surface visible au repos, légèrement soulevée sélectionnée.
    var isCard = false
    /// Capsule (catégories, groupes du guide) ; le choix courant garde une surface.
    var isCapsule = false
    var isCurrent = false

    func makeBody(configuration: Configuration) -> some View {
        StyledLabel(configuration: configuration, height: height, horizontalPadding: horizontalPadding,
                    fillsWidth: fillsWidth, separator: separator, isCard: isCard, radius: isCapsule ? 40 : Theme.Metrics.rowRadius,
                    isCurrent: isCurrent)
    }

    private struct StyledLabel: View {
        let configuration: ButtonStyleConfiguration
        let height: CGFloat?
        let horizontalPadding: CGFloat
        let fillsWidth: Bool
        let separator: Bool
        let isCard: Bool
        let radius: CGFloat
        let isCurrent: Bool
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .environment(\.onAccent, isFocused)
                .padding(.horizontal, horizontalPadding)
                .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
                .frame(minHeight: height, maxHeight: height)
                .background {
                    RoundedRectangle(cornerRadius: radius)
                        .fill(isFocused ? Theme.Palette.accent : (isCard || isCurrent ? Theme.Palette.surface : Color.clear))
                        .shadow(color: .black.opacity(isCard && isFocused ? 0.45 : 0), radius: 18, y: 10)
                }
                .overlay(alignment: .bottom) {
                    if separator, !isFocused {
                        Rectangle().fill(Theme.Palette.separator).frame(height: 2)
                            .padding(.horizontal, 12).offset(y: 2)
                    }
                }
                .contentShape(Rectangle())
                .scaleEffect(isCard && isFocused ? 1.025 : 1)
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
                .shadow(color: .black.opacity(isFocused ? 0.55 : 0), radius: 22, y: 14)
                .scaleEffect(isFocused ? 1.06 : 1)
                .opacity(configuration.isPressed ? 0.8 : 1)
                .animation(.easeOut(duration: 0.18), value: isFocused)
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
                        .font(Theme.Typeface.font(.semibold, 28)).foregroundStyle(.white)
                        .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.86)
                        .padding(.horizontal, 14).padding(.bottom, 14).padding(.top, 70)
                        .frame(maxWidth: .infinity)
                        // Sans déborder dans la marge de l'écran, au bord gauche d'une grille.
                        .background(LinearGradient(colors: [.black.opacity(0), .black.opacity(0.85)], startPoint: .top, endPoint: .bottom),
                                    ignoresSafeAreaEdges: [])
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14).strokeBorder(.white.opacity(isFocused ? 0.9 : 0.1), lineWidth: isFocused ? 4 : 1)
            }
    }
}

extension View {
    /// Affiche : coins arrondis ; sélectionnée, filet blanc et titre sur l'image.
    func selectionFrame(title: String) -> some View { modifier(SelectionFrame(title: title)) }
}

// MARK: - Progression, séparateurs, messages

/// Barre de progression dorée, avec curseur dans les lecteurs.
struct ProgressLine: View {
    var progress: Double
    var height: CGFloat = 12
    var knob: CGFloat = 0
    @Environment(\.onAccent) private var onAccent

    var body: some View {
        GeometryReader { proxy in
            let position = proxy.size.width * min(1, max(0, progress))
            ZStack(alignment: .leading) {
                Capsule().fill(onAccent ? Theme.Palette.onAccent.opacity(0.18) : Color.white.opacity(0.24)).frame(height: height)
                Capsule().fill(onAccent ? Theme.Palette.onAccent : Theme.Palette.glow)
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
