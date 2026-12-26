import SwiftUI
import UIKit
import MinuitCore

/// Cache des affiches et fonds : images réduites à leur taille d'affichage (une grille de
/// films en contient des centaines), mémoire bornée en octets, cache HTTP disque.
final class ArtworkCache: @unchecked Sendable {
    static let shared = ArtworkCache()

    private let memory = NSCache<NSString, UIImage>()
    private let session: URLSession

    private init() {
        memory.totalCostLimit = 120 * 1024 * 1024
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = URLCache(memoryCapacity: 4 * 1024 * 1024, diskCapacity: 200 * 1024 * 1024)
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        configuration.timeoutIntervalForRequest = 12
        configuration.httpMaximumConnectionsPerHost = 6
        session = URLSession(configuration: configuration)
    }

    private func key(_ url: URL, _ maxPixel: CGFloat) -> NSString { "\(url.absoluteString)#\(Int(maxPixel))" as NSString }

    func cached(_ url: URL, maxPixel: CGFloat) -> UIImage? { memory.object(forKey: key(url, maxPixel)) }

    func image(for url: URL, maxPixel: CGFloat) async -> UIImage? {
        if let image = cached(url, maxPixel: maxPixel) { return image }
        let image = await Task.detached(priority: .utility) { [session] () -> UIImage? in
            guard let (data, response) = try? await session.data(from: DemoMode.assetURL(for: url)),
                  (response as? HTTPURLResponse).map({ (200..<300).contains($0.statusCode) }) ?? true,
                  let image = UIImage(data: data) else { return nil }
            let scale = min(1, maxPixel / max(image.size.width, image.size.height))
            let target = CGSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
            return image.preparingThumbnail(of: target) ?? image
        }.value
        if let image {
            let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
            memory.setObject(image, forKey: key(url, maxPixel), cost: cost)
        }
        return image
    }
}

/// Image distante (affiche, fond), repli dégradé avec icône.
struct RemoteImage: View {
    let url: URL?
    var placeholderIcon = "film"
    /// Plus grand côté en pixels après réduction.
    var maxPixel: CGFloat = 500

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                LinearGradient(colors: [Theme.Palette.surfaceFocused, Theme.Palette.night], startPoint: .topLeading, endPoint: .bottomTrailing)
                if !placeholderIcon.isEmpty { Image(systemName: placeholderIcon).font(.system(size: 44, weight: .light)).foregroundStyle(Theme.Palette.textTertiary) }
            }
        }
        .task(id: url) {
            guard let url else { image = nil; return }
            if let cached = ArtworkCache.shared.cached(url, maxPixel: maxPixel) { image = cached; return }
            image = await ArtworkCache.shared.image(for: url, maxPixel: maxPixel)
        }
        .accessibilityHidden(true)
    }
}

/// Affiche 2:3. L'affiche porte son propre titre : il n'est écrit dessus que si l'image manque,
/// et dessous dans la recherche (où aucune affiche plein écran ne le rappelle).
struct PosterCard: View {
    @Environment(\.cardFocused) private var isFocused
    let title: String
    let posterURL: URL?
    var progress: Double?
    var finished = false
    var icon = "film"
    var showsTitle = false

    @State private var image: UIImage?

    static let size = CGSize(width: 252, height: 360)
    private static let maxPixel: CGFloat = 540

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ZStack(alignment: .bottomLeading) {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                        .frame(width: Self.size.width, height: Self.size.height)
                        .clipped()
                } else {
                    LinearGradient(colors: [Theme.Palette.surfaceFocused, Theme.Palette.nightRaised, Theme.Palette.night],
                                   startPoint: .topTrailing, endPoint: .bottomLeading)
                    Image(systemName: icon).font(.system(size: 40, weight: .light)).foregroundStyle(Theme.Palette.textTertiary.opacity(0.6))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(20)
                    Text(title).font(Theme.Typeface.programme(33)).foregroundStyle(Theme.Palette.textPrimary)
                        .lineLimit(4).minimumScaleFactor(0.7)
                        .padding(18)
                        .padding(.bottom, 6)
                }
            }
            .frame(width: Self.size.width, height: Self.size.height)
            .overlay(alignment: .bottom) {
                if let progress, progress > 0 { EdgeProgress(progress: progress) }
            }
            .overlay(alignment: .topTrailing) {
                if finished {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 30))
                        .foregroundStyle(.white, Theme.Palette.moon).padding(12)
                }
            }
            .artworkFocus(cornerRadius: 18)
            if showsTitle {
                Text(title).font(Theme.Typeface.label(21)).foregroundStyle(Theme.Palette.textPrimary).lineLimit(1)
                    .offset(y: isFocused ? 8 : 0)
                    .animation(Theme.Motion.focus, value: isFocused)
            }
        }
        .frame(width: Self.size.width)
        .task(id: posterURL) {
            guard let posterURL else { image = nil; return }
            if let cached = ArtworkCache.shared.cached(posterURL, maxPixel: Self.maxPixel) { image = cached; return }
            image = await ArtworkCache.shared.image(for: posterURL, maxPixel: Self.maxPixel)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
    }
}

/// Carte « Reprendre la lecture » (accueil), au format des cartes du direct : l'affiche nette
/// sur elle-même floutée, avancement au bord, titre et temps restant dessous.
struct ContinueCard: View {
    @Environment(\.cardFocused) private var isFocused
    let entry: WatchProgress.Entry

    private static let size = CGSize(width: 404, height: 222)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                RemoteImage(url: entry.imageURL, placeholderIcon: "")
                    .frame(width: Self.size.width, height: Self.size.height)
                    .blur(radius: 26)
                    .overlay(Theme.Palette.night.opacity(0.35))
                RemoteImage(url: entry.imageURL, placeholderIcon: entry.kind == .movie ? "film" : "tv")
                    .frame(width: 148, height: Self.size.height)
                    .clipped()
                    .shadow(color: .black.opacity(0.4), radius: 18)
            }
            .frame(width: Self.size.width, height: Self.size.height)
            .clipped()
            .overlay(alignment: .bottom) {
                if !entry.queued { EdgeProgress(progress: entry.fraction) }
            }
            .artworkFocus()
            VStack(alignment: .leading, spacing: 6) {
                Text(entry.title).font(Theme.Typeface.programme(27)).foregroundStyle(Theme.Palette.textPrimary).lineLimit(1)
                Text(caption).font(Theme.Typeface.body(21)).foregroundStyle(Theme.Palette.textSecondary).lineLimit(1)
            }
            .padding(.top, 18)
            .offset(y: isFocused ? 8 : 0)
            .animation(Theme.Motion.focus, value: isFocused)
        }
        .frame(width: Self.size.width, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var caption: String {
        if entry.queued { return ["À suivre", entry.subtitle].compactMap { $0 }.joined(separator: " · ") }
        return VODFormat.remaining(position: entry.position, duration: entry.duration)
    }
}

enum VODFormat {
    /// « Reste 42 min ».
    static func remaining(position: Double, duration: Double) -> String {
        guard duration > 0 else { return "" }
        let minutes = max(1, Int((duration - position) / 60))
        return minutes >= 60 ? "Reste \(minutes / 60) h \(String(format: "%02d", minutes % 60))" : "Reste \(minutes) min"
    }

    /// « 1:02:05 » ou « 12:05 ».
    static func clock(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.isFinite ? seconds : 0))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    /// Ligne d'informations d'une fiche : « 2019 · Drame · 1 h 49 · ★ 7,4 ».
    static func meta(year: Int?, genre: String?, duration: Int?, rating: Double?) -> String {
        var parts: [String] = []
        if let year { parts.append(String(year)) }
        if let genre = genre?.split(separator: ",").prefix(2).map({ $0.trimmingCharacters(in: .whitespaces) }).joined(separator: ", "), !genre.isEmpty {
            parts.append(genre)
        }
        if let label = VODText.durationLabel(duration) { parts.append(label) }
        if let rating { parts.append("★ " + String(format: "%.1f", rating).replacingOccurrences(of: ".", with: ",")) }
        return parts.joined(separator: " · ")
    }
}
