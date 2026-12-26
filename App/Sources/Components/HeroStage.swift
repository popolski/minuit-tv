import SwiftUI
import UIKit
import MinuitCore

/// Illustration plein écran : image large, affiche verticale, ou logo de la chaîne à défaut.
struct HeroArtwork: Equatable {
    enum Kind {
        case landscape(UIImage)
        case portrait(UIImage)
        case logo(PreparedLogo)
    }

    let id: String
    let kind: Kind

    static func == (lhs: HeroArtwork, rhs: HeroArtwork) -> Bool { lhs.id == rhs.id }

    /// Première image disponible parmi `urls`, sinon le logo.
    @MainActor
    static func load(urls: [URL], logoURL: URL?) async -> HeroArtwork? {
        for url in urls {
            guard let image = await ArtworkCache.shared.image(for: url, maxPixel: 1920), image.size.height > 0 else { continue }
            let isLandscape = image.size.width / image.size.height >= 1.2
            return HeroArtwork(id: url.absoluteString, kind: isLandscape ? .landscape(image) : .portrait(image))
        }
        if let logoURL, let logo = await LogoCache.shared.logo(for: logoURL) {
            return HeroArtwork(id: "logo-\(logoURL.absoluteString)", kind: .logo(logo))
        }
        return nil
    }
}

/// Illustration du fond de l'application, décidée par l'écran affiché (accueil, films, séries).
/// Elle vit à la racine : l'image passe ainsi derrière la barre du haut et le menu.
@MainActor
@Observable
final class HeroStage {
    enum Owner { case home, movies, series }

    struct Scene: Equatable {
        var urls: [URL]
        var logoURL: URL?
    }

    private(set) var artwork: HeroArtwork?
    @ObservationIgnored private var owner: Owner?
    @ObservationIgnored private var scene: Scene?
    @ObservationIgnored private var task: Task<Void, Never>?

    /// Affiche une nouvelle illustration ; l'ancienne reste jusqu'à ce que l'image soit prête.
    func show(_ scene: Scene, owner: Owner) {
        self.owner = owner
        guard scene != self.scene else { return }
        self.scene = scene
        task?.cancel()
        task = Task { [weak self] in
            // Défilement rapide : on ne charge que l'image sur laquelle on s'arrête.
            try? await Task.sleep(nanoseconds: 160_000_000)
            guard !Task.isCancelled else { return }
            let artwork = await HeroArtwork.load(urls: scene.urls, logoURL: scene.logoURL)
            guard !Task.isCancelled, let self else { return }
            self.artwork = artwork
        }
    }

    /// L'écran quitté retire son illustration (sauf si un autre écran a déjà pris la main).
    func leave(_ owner: Owner) {
        guard self.owner == owner else { return }
        task?.cancel()
        self.owner = nil
        scene = nil
        artwork = nil
    }
}

/// Rendu de l'illustration, calé en haut à droite d'un écran 1920 × 1080 et fondu dans la nuit
/// à gauche (titre) et en bas (rangées).
struct HeroArtworkView: View {
    let artwork: HeroArtwork

    private static let size = CGSize(width: 1640, height: 922)

    var body: some View {
        ZStack(alignment: .topTrailing) {
            switch artwork.kind {
            case .landscape(let image):
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: Self.size.width, height: Self.size.height)
                    .clipped()
                    // Vignette du guide très agrandie : un léger flou évite l'effet de blocs.
                    .blur(radius: image.size.width * image.scale < 640 ? 5 : 0)
                    .mask { fade }
            case .portrait(let image):
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: Self.size.width, height: Self.size.height)
                    .clipped()
                    .blur(radius: 60)
                    .opacity(0.6)
                    .mask { fade }
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(height: 900)
                    .mask {
                        LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.3),
                                               .init(color: .black, location: 0.75), .init(color: .clear, location: 1)],
                                       startPoint: .leading, endPoint: .trailing)
                    }
                    .mask { verticalFade }
                    .padding(.trailing, 90)
            case .logo(let logo):
                RadialGradient(colors: [logo.tile.glow.opacity(0.75), logo.tile.glow.opacity(0)],
                               center: UnitPoint(x: 0.68, y: 0.36), startRadius: 0, endRadius: 820)
                    .frame(width: Self.size.width, height: Self.size.height)
                    .mask { fade }
                ZStack {
                    RoundedRectangle(cornerRadius: 40, style: .continuous).fill(logo.tile.background)
                        .shadow(color: .black.opacity(0.4), radius: 40, y: 20)
                    Image(uiImage: logo.image)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .padding(.horizontal, 70)
                        .padding(.vertical, 50)
                }
                .frame(width: 560, height: 315)
                .padding(.top, 210)
                .padding(.trailing, 190)
            }
            // Barre du haut lisible sur une image claire.
            LinearGradient(colors: [Theme.Palette.night.opacity(0.7), Theme.Palette.night.opacity(0)], startPoint: .top, endPoint: .bottom)
                .frame(width: Self.size.width, height: 200)
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topTrailing)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var fade: some View {
        LinearGradient(stops: [.init(color: .clear, location: 0),
                               .init(color: .black.opacity(0.16), location: 0.2),
                               .init(color: .black.opacity(0.6), location: 0.45),
                               .init(color: .black, location: 0.72)],
                       startPoint: .leading, endPoint: .trailing)
            .mask { verticalFade }
    }

    private var verticalFade: some View {
        LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.45),
                               .init(color: .black.opacity(0.35), location: 0.75), .init(color: .clear, location: 1)],
                       startPoint: .top, endPoint: .bottom)
    }
}

/// Bloc de titre d'une affiche : grand titre, ligne d'informations, résumé.
struct HeroText: View {
    let title: String
    var meta: String?
    var summary: String?
    var titleSize: CGFloat = 92
    var summaryLines = 2

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HeroTitle(text: title, size: titleSize)
            if let meta, !meta.isEmpty {
                Text(meta).font(Theme.Typeface.label(27)).foregroundStyle(Theme.Palette.textSecondary)
                    .lineLimit(1).padding(.top, 20)
            }
            if let summary, !summary.isEmpty {
                HeroSummary(text: summary, lines: summaryLines).padding(.top, 16)
            }
        }
    }
}

struct HeroTitle: View {
    let text: String
    var size: CGFloat = 92

    var body: some View {
        Text(text)
            .font(Theme.Typeface.hero(size))
            .foregroundStyle(Theme.Palette.textPrimary)
            .lineLimit(2)
            .minimumScaleFactor(0.55)
            .frame(maxWidth: 1000, alignment: .leading)
            .shadow(color: Theme.Palette.night.opacity(0.6), radius: 18)
    }
}

struct HeroSummary: View {
    let text: String
    var lines = 2

    var body: some View {
        Text(text)
            .font(Theme.Typeface.body(27))
            .foregroundStyle(Theme.Palette.textSecondary)
            .lineSpacing(5)
            .lineLimit(lines)
            .frame(maxWidth: 820, alignment: .leading)
            .shadow(color: Theme.Palette.night.opacity(0.8), radius: 10)
    }
}
