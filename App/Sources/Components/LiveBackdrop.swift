import SwiftUI
import UIKit
import MinuitCore

/// Image d'une chaîne en décor : le direct sans le son dès qu'il est prêt ; d'ici là, l'image du
/// programme ou la couleur de la chaîne. Utilise l'unique lecteur : le clic ne recharge pas le flux.
/// Partagé par l'accueil, l'écran « Chaînes » et le guide.
struct LiveBackdrop: View {
    /// Où l'écran pose ses textes : l'image s'efface dessous.
    enum Style { case home, list, guide }

    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    @Environment(\.scenePhase) private var scenePhase
    let channel: Channel
    /// Programme montré ; `nil` : celui en cours.
    var programme: Programme?
    let style: Style
    /// Faux : jamais de vidéo (réglage « Aperçu dans le guide »).
    var plays = true
    var isDimmed = false
    @State private var artwork: UIImage?
    @State private var appearance = 0

    /// Haut de la grille du guide : dessous, le fond est uni (ses en-têtes collants sont opaques).
    static let guideEdge: CGFloat = 470

    private struct Request: Hashable {
        let channel: ChannelID
        let isActive: Bool
        let appearance: Int
    }

    var body: some View {
        let controller = app.playback
        let now = Date()
        let isOnAir = plays && controller.isPreview && controller.displayedChannel == channel.id
        // Un programme à venir montre son image, s'il en a une, plutôt que le direct.
        let showsVideo = isOnAir && (programme?.isAiring(at: now) ?? true || programme?.imageURL == nil)
        let imageURL = (programme ?? app.epg.nowNext(channel.id, at: now).now)?.imageURL
        Theme.Palette.background
            .overlay(alignment: .top) {
                Color.clear
                    .overlay {
                        if let artwork {
                            Image(uiImage: artwork).resizable().scaledToFill()
                        } else {
                            LinearGradient(colors: [Color(ChannelColor.color(for: channel.name)).opacity(0.7), Theme.Palette.background],
                                           startPoint: .topTrailing, endPoint: .bottomLeading)
                        }
                    }
                    .overlay {
                        if isOnAir {
                            PreviewHost(controller: controller)
                                .opacity(showsVideo && controller.phase == .playing ? 1 : 0)
                                .animation(.easeInOut(duration: 0.4), value: controller.phase == .playing)
                        }
                    }
                    // Guide : seul le haut est visible, l'image est cadrée dans cette partie.
                    .frame(height: style == .guide ? 760 : 1080)
                    .clipped()
            }
            .overlay { shade }
            .overlay { Theme.Palette.background.opacity(isDimmed ? 0.75 : 0) }
            .clipped()
            .ignoresSafeArea()
            .accessibilityHidden(true)
            .task(id: imageURL) {
                guard let imageURL else { artwork = nil; return }
                let image = await ArtworkCache.shared.image(for: imageURL, maxPixel: 1920)
                if !Task.isCancelled { artwork = image }
            }
            .onAppear { appearance += 1 }
            .onDisappear { controller.stopPreview() }
            // Le flux ne change que si la sélection reste une seconde sur une chaîne.
            .task(id: Request(channel: channel.id, isActive: plays && scenePhase == .active && !router.isPlayerPresented && router.vodItem == nil,
                              appearance: appearance)) {
                guard plays, scenePhase == .active else { return }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled, !router.isPlayerPresented, router.vodItem == nil else { return }
                controller.startPreview(channel.id)
            }
    }

    @ViewBuilder private var shade: some View {
        switch style {
        case .home:
            fade([(0.94, 0), (0.74, 0.36), (0, 0.7)], from: .bottom, to: .top)
        case .list:
            fade([(0.97, 0), (0.92, 0.5), (0.3, 0.82), (0.1, 1)], from: .leading, to: .trailing)
            fade([(0.96, 0), (0.75, 0.42), (0, 0.72)], from: .bottom, to: .top)
        case .guide:
            let edge = 1 - Self.guideEdge / 1080
            fade([(1, 0), (1, edge), (0.5, edge + 0.18), (0.15, 1)], from: .bottom, to: .top)
            fade([(0.8, 0), (0, 0.62)], from: .leading, to: .trailing)
        }
    }

    private func fade(_ stops: [(opacity: Double, location: CGFloat)], from start: UnitPoint, to end: UnitPoint) -> some View {
        LinearGradient(stops: stops.map { .init(color: Theme.Palette.background.opacity($0.opacity), location: $0.location) },
                       startPoint: start, endPoint: end)
    }
}

/// Chaîne et programme en grand : badge, nom, horaires, temps restant, puis le titre.
struct LiveHeadline: View {
    @Environment(AppModel.self) private var app
    let channel: Channel
    let programme: Programme?
    var size: CGFloat = 88
    let width: CGFloat
    var maxLines = 1

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 16) {
                    badge(at: context.date)
                    // Colonne étroite : le temps restant disparaît plutôt que d'être coupé.
                    ViewThatFits(in: .horizontal) {
                        line(times(at: context.date) + remaining(at: context.date))
                        line(times(at: context.date))
                    }
                }
                .frame(height: 38)
                TitleText(text: programme?.title ?? app.displayName(channel), size: size, lineHeight: (size * 1.08).rounded(),
                          width: width, maxLines: maxLines, minSize: 48)
            }
        }
    }

    private func line(_ times: String) -> some View {
        (Text(app.displayName(channel)).foregroundStyle(Theme.Palette.textPrimary)
            + Text(times).foregroundStyle(Theme.Palette.textSecondary))
            .font(Theme.Typeface.font(.semibold, 28).monospacedDigit())
            .lineLimit(1)
    }

    @ViewBuilder private func badge(at now: Date) -> some View {
        let isLive = programme?.isAiring(at: now) ?? true
        Text(isLive ? "DIRECT" : programme.map { DayLabel.label(for: $0.start, relativeTo: now, timeZone: .current) } ?? "")
            .font(Theme.Typeface.font(.bold, 24))
            .foregroundStyle(isLive ? Theme.Palette.onAccent : Theme.Palette.textPrimary)
            .padding(.horizontal, 13).frame(height: 36)
            .background(isLive ? Color.white : Theme.Palette.surface, in: .rect(cornerRadius: 9))
            .fixedSize()
    }

    /// « · 20:45 – 22:50 »
    private func times(at now: Date) -> String {
        guard let programme else { return "  ·  Programme non communiqué" }
        return "  ·  \(programme.start.clockText) – \(programme.end.clockText)"
    }

    /// « · encore 1 h 58 », pour un programme en cours.
    private func remaining(at now: Date) -> String {
        guard let programme, programme.isAiring(at: now) else { return "" }
        let minutes = max(1, Int(programme.end.timeIntervalSince(now) / 60))
        return minutes < 60 ? "  ·  encore \(minutes) min" : "  ·  encore \(minutes / 60) h \(String(format: "%02d", minutes % 60))"
    }
}
