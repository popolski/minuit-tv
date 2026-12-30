import SwiftUI
import UIKit
import MinuitCore

/// Logo prêt à l'affichage : image décodée et rendu choisi une seule fois.
struct PreparedLogo {
    let image: UIImage
    let tile: LogoTile.Style
    /// Logo sombre d'une seule couleur : dessiné en blanc (illisible sur le fond sombre sinon), à l'encre sur une sélection.
    let isTinted: Bool
}

/// Cache des logos : mémoire (NSCache) + cache HTTP disque (URLCache, dans Caches).
/// Les logos sont publics (aucun identifiant dans leurs URL).
final class LogoCache: @unchecked Sendable {
    static let shared = LogoCache()

    private final class Box {
        let value: PreparedLogo
        init(_ value: PreparedLogo) { self.value = value }
    }

    private let memory = NSCache<NSURL, Box>()
    private let session: URLSession
    private var inflight: [URL: Task<PreparedLogo?, Never>] = [:]
    private let lock = NSLock()

    private init() {
        memory.countLimit = 800
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = URLCache(memoryCapacity: 8 * 1024 * 1024, diskCapacity: 80 * 1024 * 1024)
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        configuration.timeoutIntervalForRequest = 10
        configuration.httpMaximumConnectionsPerHost = 6
        session = URLSession(configuration: configuration)
    }

    func cached(_ url: URL) -> PreparedLogo? { memory.object(forKey: url as NSURL)?.value }

    func logo(for url: URL) async -> PreparedLogo? {
        if let logo = cached(url) { return logo }
        let task: Task<PreparedLogo?, Never> = lock.withLock {
            if let existing = inflight[url] { return existing }
            let task = Task<PreparedLogo?, Never>.detached(priority: .utility) { [session] in
                guard let (data, response) = try? await session.data(from: DemoMode.assetURL(for: url)),
                      (response as? HTTPURLResponse).map({ (200..<300).contains($0.statusCode) }) ?? true,
                      let image = UIImage(data: data) else { return nil }
                let prepared = image.preparingForDisplay() ?? image
                let stats = LogoAnalyzer.statistics(of: prepared)
                return PreparedLogo(image: prepared, tile: stats.map(LogoTile.style(for:)) ?? .light,
                                    isTinted: stats.map(LogoTile.canBeTinted) ?? false)
            }
            inflight[url] = task
            return task
        }
        let logo = await task.value
        lock.withLock { inflight[url] = nil }
        if let logo { memory.setObject(Box(logo), forKey: url as NSURL) }
        return logo
    }
}

/// Analyse des pixels d'un logo (réduit à 32×32) pour choisir son rendu.
enum LogoAnalyzer {
    static func statistics(of image: UIImage) -> LogoTile.Statistics? {
        guard let cgImage = image.cgImage else { return nil }
        let side = 32
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let drawn: Bool = pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8,
                                          bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.interpolationQuality = .medium
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else { return nil }

        func rgba(_ x: Int, _ y: Int) -> (r: Double, g: Double, b: Double, a: Double) {
            let i = (y * side + x) * 4
            let a = Double(pixels[i + 3]) / 255
            guard a > 0 else { return (0, 0, 0, 0) }
            // Dé-prémultiplication.
            return (Double(pixels[i]) / 255 / a, Double(pixels[i + 1]) / 255 / a, Double(pixels[i + 2]) / 255 / a, a)
        }

        var edge: [(r: Double, g: Double, b: Double)] = []
        var edgeTotal = 0
        var content: [(r: Double, g: Double, b: Double)] = []
        for y in 0..<side {
            for x in 0..<side {
                let p = rgba(x, y)
                if p.a > 0.5 { content.append((p.r, p.g, p.b)) }
                if x == 0 || y == 0 || x == side - 1 || y == side - 1 {
                    edgeTotal += 1
                    if p.a > 0.9 { edge.append((p.r, p.g, p.b)) }
                }
            }
        }
        let border = average(edge)
        let body = average(content)
        return LogoTile.Statistics(edgeOpacity: Double(edge.count) / Double(max(1, edgeTotal)),
                                   edgeColor: border.mean, edgeVariance: border.spread,
                                   contentLuminance: content.isEmpty ? 0.5 : body.mean.luminance,
                                   contentSpread: content.isEmpty ? 1 : body.spread)
    }

    /// Couleur moyenne et écart moyen à cette couleur.
    private static func average(_ pixels: [(r: Double, g: Double, b: Double)]) -> (mean: LogoTile.RGB, spread: Double) {
        let count = Double(max(1, pixels.count))
        let mean = LogoTile.RGB(r: pixels.map(\.r).reduce(0, +) / count,
                                g: pixels.map(\.g).reduce(0, +) / count,
                                b: pixels.map(\.b).reduce(0, +) / count)
        let spread = pixels.map { abs($0.r - mean.r) + abs($0.g - mean.g) + abs($0.b - mean.b) }.reduce(0, +) / count / 3
        return (mean, spread)
    }
}

extension Color {
    init(_ rgb: LogoTile.RGB) { self.init(red: rgb.r, green: rgb.g, blue: rgb.b) }
}

/// Logo de chaîne, sans cadre sur le fond de l'application. Un logo sombre d'une seule couleur
/// passe en blanc ; un logo livré avec son propre fond le garde ; un logo sombre à plusieurs
/// couleurs est posé sur un fond blanc pour rester lisible. Sans logo : le nom de la chaîne.
struct ChannelLogoView: View {
    let channel: Channel
    var size = CGSize(width: 160, height: 64)
    /// Agrandissement maximal d'un petit logo (grands visuels) : au-delà, il deviendrait flou.
    var maxUpscale: CGFloat = 3
    var alignment: Alignment = .center
    /// Police du nom, sans logo ; par défaut celle de l'application.
    var nameFont: Font?

    @State private var logo: PreparedLogo?
    @Environment(\.onAccent) private var onAccent

    init(channel: Channel, size: CGSize = CGSize(width: 160, height: 64), alignment: Alignment = .center, nameFont: Font? = nil) {
        self.channel = channel
        self.size = size
        self.alignment = alignment
        self.nameFont = nameFont
        _logo = State(initialValue: channel.logoURL.flatMap { LogoCache.shared.cached($0) })
    }

    var body: some View {
        Group {
            if let logo { picture(logo) } else { name }
        }
        .frame(width: size.width, height: size.height, alignment: alignment)
        .task(id: channel.logoURL) {
            guard let url = channel.logoURL else { logo = nil; return }
            logo = await LogoCache.shared.logo(for: url)
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder private func picture(_ logo: PreparedLogo) -> some View {
        let fitted = fit(logo.image)
        if logo.isTinted {
            Image(uiImage: logo.image).renderingMode(.template).resizable().interpolation(.high)
                .frame(width: fitted.width, height: fitted.height)
                .foregroundStyle(onAccent ? Theme.Palette.onAccent : Theme.Palette.textPrimary)
        } else {
            let image = Image(uiImage: logo.image).resizable().interpolation(.high)
            switch logo.tile {
            case .solid:
                image.frame(width: fitted.width, height: fitted.height)
                    .clipShape(RoundedRectangle(cornerRadius: min(16, fitted.height * 0.12)))
            case .dark where onAccent:
                // Logo clair fait pour un fond sombre : il disparaîtrait sur la sélection blanche.
                image.frame(width: fitted.width * 0.84, height: fitted.height * 0.84)
                    .padding(.horizontal, fitted.width * 0.08).padding(.vertical, fitted.height * 0.08)
                    .background(RoundedRectangle(cornerRadius: min(16, fitted.height * 0.12)).fill(Theme.Palette.onAccent))
            case .dark:
                image.frame(width: fitted.width, height: fitted.height)
            case .light:
                image.frame(width: fitted.width * 0.84, height: fitted.height * 0.84)
                    .padding(.horizontal, fitted.width * 0.08).padding(.vertical, fitted.height * 0.08)
                    .background(RoundedRectangle(cornerRadius: min(16, fitted.height * 0.12)).fill(Color.white))
            }
        }
    }

    private func fit(_ image: UIImage) -> CGSize {
        let pixels = CGSize(width: max(1, image.size.width * image.scale), height: max(1, image.size.height * image.scale))
        let scale = min(size.width / pixels.width, size.height / pixels.height, maxUpscale)
        return CGSize(width: pixels.width * scale, height: pixels.height * scale)
    }

    private var name: some View {
        Text(ChannelNameCleaner.clean(channel.name))
            .font(nameFont ?? Theme.Typeface.title(min(size.height * 0.5, 150)))
            .foregroundStyle(onAccent ? Theme.Palette.onAccent : Theme.Palette.textPrimary)
            .multilineTextAlignment(alignment == .leading ? .leading : .center)
            .lineLimit(2)
            .minimumScaleFactor(0.3)
            .frame(width: size.width, height: size.height, alignment: alignment)
    }
}

/// Programme sans image : logo de la chaîne centré sur la couleur de la chaîne. Un logo livré
/// avec un fond de couleur prolonge ce fond dans toute la carte.
struct ChannelPlate: View {
    let channel: Channel
    let size: CGSize
    @State private var ownColor: LogoTile.RGB?

    init(channel: Channel, size: CGSize) {
        self.channel = channel
        self.size = size
        _ownColor = State(initialValue: channel.logoURL.flatMap { LogoCache.shared.cached($0) }.flatMap(Self.color))
    }

    var body: some View {
        ZStack {
            Color(ownColor ?? ChannelColor.color(for: channel.name))
            // Hauteur choisie pour que le bandeau de sélection d'une carte ne coupe pas le logo.
            ChannelLogoView(channel: channel, size: CGSize(width: size.width * 0.62, height: size.height * (ownColor == nil ? 0.4 : 0.5)))
        }
        .task(id: channel.logoURL) {
            guard let url = channel.logoURL else { ownColor = nil; return }
            ownColor = await LogoCache.shared.logo(for: url).flatMap(Self.color)
        }
        .frame(width: size.width, height: size.height)
        // Dans une ligne ou une carte sélectionnée, le visuel garde ses couleurs.
        .environment(\.onAccent, false)
    }

    /// Ni fond noir (la carte disparaîtrait), ni fond blanc (éblouissant en grand).
    private static func color(_ logo: PreparedLogo) -> LogoTile.RGB? {
        guard case .solid(let color) = logo.tile, (0.05...0.8).contains(color.luminance) else { return nil }
        return color
    }
}

/// Visuel d'un programme : son image (guide XMLTV), lumineuse et à angles droits, sinon la
/// couleur et le logo de la chaîne, aux mêmes dimensions.
struct ProgrammeVisual: View {
    let channel: Channel
    let programme: Programme?
    let size: CGSize

    @State private var artwork: UIImage?

    init(channel: Channel, programme: Programme?, size: CGSize) {
        self.channel = channel
        self.programme = programme
        self.size = size
        // Image déjà en mémoire : affichée tout de suite, sans passer par le logo.
        _artwork = State(initialValue: programme?.imageURL.flatMap { ArtworkCache.shared.cached($0, maxPixel: Self.maxPixel(size)) })
    }

    var body: some View {
        ZStack {
            if let artwork {
                Image(uiImage: artwork).resizable().interpolation(.high).scaledToFill()
                    .frame(width: size.width, height: size.height).clipped()
            } else {
                ChannelPlate(channel: channel, size: size)
            }
        }
        .frame(width: size.width, height: size.height)
        .task(id: programme?.imageURL) {
            guard let url = programme?.imageURL else { artwork = nil; return }
            let image = await ArtworkCache.shared.image(for: url, maxPixel: Self.maxPixel(size))
            if !Task.isCancelled { artwork = image }
        }
        .accessibilityHidden(true)
    }

    /// Deux tailles en mémoire : cartes et grands visuels.
    static func maxPixel(_ size: CGSize) -> CGFloat { size.width > 500 ? 1920 : 900 }
}
