import SwiftUI
import MinuitCore

/// Fiche programme (depuis le guide) : description, disponibilité réelle du replay, actions.
///
/// La fiche est présentée par-dessus le guide : le lecteur (plein écran) ne peut s'ouvrir qu'une fois la fiche
/// refermée, sinon tvOS ignore la présentation et la lecture part sans image. L'action choisie
/// est donc remise à l'appelant, qui la lance après la fermeture.
struct ProgrammeDetailView: View {
    enum Choice { case replay, live }

    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let programme: Programme
    let channel: Channel
    let onChoose: (Choice) -> Void

    var body: some View {
        let now = Date().addingTimeInterval(app.session?.server.clockSkew ?? 0)
        let availability = CatchupEvaluator.evaluate(programme: programme, channel: channel, now: now, settings: app.settings.catchup)
        HStack(alignment: .top, spacing: 40) {
            VStack(alignment: .leading, spacing: 0) {
                DottedLine(parts: [app.displayName(channel),
                                   DayLabel.label(for: programme.start, relativeTo: Date(), timeZone: .current),
                                   "\(programme.start.clockText) – \(programme.end.clockText)"], font: Theme.Typeface.meta)
                    .frame(height: 42)
                TitleText(text: programme.title, size: 84, lineHeight: 90, width: 760, maxLines: 3, minSize: 48).padding(.top, 12)
                if let subtitle = programme.subtitle {
                    Text(subtitle).font(Theme.Typeface.bodyStrong).foregroundStyle(Theme.Palette.textPrimary).lineLimit(2).padding(.top, 12)
                }
                if let category = programme.category {
                    Text(category).font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textSecondary).padding(.top, 12)
                }
                if let summary = programme.summary {
                    Text(summary).font(Theme.Typeface.body).foregroundStyle(Theme.Palette.textPrimary)
                        .padding(.top, 24).layoutPriority(-1)
                }
                Text(availabilityLabel(availability)).font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textSecondary)
                    .lineLimit(2).padding(.top, 24)
                VStack(alignment: .leading, spacing: 16) {
                    if availability.window != nil {
                        Button {
                            onChoose(.replay)
                            dismiss()
                        } label: {
                            Label(programme.isAiring(at: now) ? "Reprendre au début" : "Regarder en replay", systemImage: "play.fill")
                        }
                    }
                    Button("Regarder la chaîne en direct") {
                        onChoose(.live)
                        dismiss()
                    }
                }
                .buttonStyle(ActionButtonStyle())
                .padding(.top, 32)
            }
            .frame(width: 760, height: 900, alignment: .topLeading)
            ProgrammeVisual(channel: channel, programme: programme, size: CGSize(width: 960, height: 540))
                .clipShape(RoundedRectangle(cornerRadius: 28))
        }
        .padding(.top, 100)
        .frame(width: 1920, height: 1080, alignment: .top)
        .ignoresSafeArea()
        .background { AppBackground() }
        .onExitCommand { dismiss() }
    }

    private func availabilityLabel(_ availability: CatchupAvailability) -> String {
        switch availability {
        case .available(_, let expiresAt):
            return "Replay annoncé jusqu'au \(expiresAt.formatted(date: .abbreviated, time: .shortened)), vérifié au lancement"
        case .startOver:
            return "En cours : reprise depuis le début possible si le fournisseur l'enregistre"
        default:
            return availability.userLabel
        }
    }
}
