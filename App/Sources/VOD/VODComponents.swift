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

/// Affiche 2:3, sept par rangée. L'affiche porte son propre titre : il n'est écrit que si l'image
/// manque, et dans le bandeau vermillon quand elle est sélectionnée.
struct PosterCard: View {
    @Environment(\.cardFocused) private var isFocused
    let title: String
    let posterURL: URL?
    var progress: Double?
    var finished = false

    @State private var image: UIImage?

    static let size = Theme.Metrics.poster
    private static let maxPixel: CGFloat = 720

    init(title: String, posterURL: URL?, progress: Double? = nil, finished: Bool = false) {
        self.title = title
        self.posterURL = posterURL
        self.progress = progress
        self.finished = finished
        _image = State(initialValue: posterURL.flatMap { ArtworkCache.shared.cached($0, maxPixel: Self.maxPixel) })
    }

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().interpolation(.high).scaledToFill()
                    .frame(width: Self.size.width, height: Self.size.height).clipped()
            } else {
                Color(ChannelColor.color(for: title))
                if !isFocused {
                    Text(title).font(Theme.Typeface.font(.extrabold, 36)).foregroundStyle(Theme.Palette.textPrimary)
                        .multilineTextAlignment(.center).lineLimit(5).minimumScaleFactor(0.67)
                        .padding(18)
                }
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .overlay(alignment: .bottom) {
            if let progress, progress > 0 {
                ProgressLine(progress: progress, height: 8).padding(14).padding(.bottom, isFocused ? 64 : 0)
            }
        }
        .overlay(alignment: .topTrailing) {
            if finished {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 36))
                    .foregroundStyle(Theme.Palette.background, Theme.Palette.textPrimary).padding(14)
            }
        }
        .selectionFrame(title: title)
        .task(id: posterURL) {
            guard let posterURL else { image = nil; return }
            image = await ArtworkCache.shared.image(for: posterURL, maxPixel: Self.maxPixel)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
    }
}

/// Grand visuel d'une fiche : image large, sinon l'affiche entière sur un fond sobre, sinon le titre.
struct DetailVisual: View {
    /// Images possibles, de la plus large à l'affiche ; vide tant que la fiche charge.
    let urls: [URL]
    let title: String
    let size: CGSize
    var isLoading = false

    @State private var image: UIImage?
    @State private var isLoaded = false

    var body: some View {
        ZStack {
            if let image, image.size.width / max(1, image.size.height) >= 1.2 {
                Image(uiImage: image).resizable().interpolation(.high).scaledToFill()
                    .frame(width: size.width, height: size.height).clipped()
            } else if let image {
                Color(ChannelColor.color(for: title))
                Image(uiImage: image).resizable().interpolation(.high).scaledToFit()
                    .frame(height: size.height)
            } else if isLoaded, !isLoading {
                Color(ChannelColor.color(for: title))
                Text(title).font(Theme.Typeface.title(84)).foregroundStyle(Theme.Palette.textPrimary)
                    .multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.5).padding(60)
            } else {
                Theme.Palette.surface
            }
        }
        .frame(width: size.width, height: size.height)
        .task(id: "\(isLoading)|" + urls.map(\.absoluteString).joined(separator: "|")) {
            guard !isLoading else { return }
            for url in urls {
                let loaded = await ArtworkCache.shared.image(for: url, maxPixel: 1920)
                guard !Task.isCancelled else { return }
                if let loaded { image = loaded; break }
            }
            isLoaded = true
        }
        .accessibilityHidden(true)
    }
}

/// Carte « Reprendre la lecture » (accueil), au format des cartes du direct : l'affiche entière
/// sur un fond sobre, l'avancement et le titre.
struct ContinueCard: View {
    @Environment(\.cardFocused) private var isFocused
    let entry: WatchProgress.Entry
    @State private var image: UIImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                Color(ChannelColor.color(for: entry.title))
                if let image {
                    let isLandscape = image.size.width / max(1, image.size.height) >= 1.2
                    Image(uiImage: image).resizable().interpolation(.high)
                        .aspectRatio(contentMode: isLandscape ? .fill : .fit)
                        .frame(width: Theme.Metrics.card.width, height: Theme.Metrics.card.height).clipped()
                } else if !isFocused {
                    Text(entry.title).font(Theme.Typeface.font(.extrabold, 40)).foregroundStyle(Theme.Palette.textPrimary)
                        .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.6).padding(24)
                }
            }
            .frame(width: Theme.Metrics.card.width, height: Theme.Metrics.card.height)
            .overlay(alignment: .bottom) {
                if !entry.queued {
                    ProgressLine(progress: entry.fraction, height: 8).padding(14).padding(.bottom, isFocused ? 64 : 0)
                }
            }
            .selectionFrame(title: entry.title)
            CardCaption(text: entry.title)
        }
        .task(id: entry.imageURL) {
            guard let url = entry.imageURL else { image = nil; return }
            image = await ArtworkCache.shared.image(for: url, maxPixel: 900)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([entry.title, entry.subtitle].compactMap { $0 }.joined(separator: ", "))
    }
}

/// Titre sous une carte ; il s'efface quand le bandeau de sélection le porte déjà.
struct CardCaption: View {
    @Environment(\.cardFocused) private var isFocused
    let text: String

    var body: some View {
        Text(text).font(Theme.Typeface.body).foregroundStyle(Theme.Palette.textPrimary).lineLimit(1)
            .frame(width: Theme.Metrics.card.width, height: 42, alignment: .leading)
            .opacity(isFocused ? 0 : 1)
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

    /// Informations d'une fiche : « 2019 », « Drame », « 1 h 49 », « ★ 7,4 ».
    static func meta(year: Int?, genre: String?, duration: Int?, rating: Double?) -> [String] {
        var parts: [String] = []
        if let year { parts.append(String(year)) }
        if let genre = genre?.split(separator: ",").prefix(2).map({ $0.trimmingCharacters(in: .whitespaces) }).joined(separator: ", "), !genre.isEmpty {
            parts.append(genre)
        }
        if let label = VODText.durationLabel(duration) { parts.append(label) }
        if let rating { parts.append("★ " + String(format: "%.1f", rating).replacingOccurrences(of: ".", with: ",")) }
        return parts
    }
}
