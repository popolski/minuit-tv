import SwiftUI
import MinuitCore

/// Connexion Xtream : à gauche la saisie à la télécommande, à droite la configuration
/// depuis le téléphone (QR code, code à 6 chiffres). Aucun secret affiché en clair hors
/// du champ mot de passe sécurisé.
struct LoginView: View {
    @Environment(AppModel.self) private var app
    let message: String?

    @State private var server = ""
    @State private var username = ""
    @State private var password = ""
    @State private var isWorking = false
    @FocusState private var field: Field?

    enum Field { case server, username, password, submit }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 16) {
                    Emblem()
                    Text("Minuit").font(Theme.Typeface.wordmark).foregroundStyle(Theme.Palette.textPrimary)
                }
                TitleText(text: "Connexion", size: 64, lineHeight: 72, width: 920, maxLines: 1).padding(.top, 44)
                Text("Saisissez les informations Xtream Codes fournies par votre fournisseur. Les identifiants sont conservés dans le trousseau sécurisé de l'Apple TV.")
                    .font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12).padding(.bottom, 32)
                VStack(spacing: 16) {
                    EntryField(placeholder: "Adresse du serveur (ex. exemple.tv:8080)", text: $server, keyboard: .URL, contentType: .URL)
                        .focused($field, equals: .server)
                    EntryField(placeholder: "Identifiant", text: $username, contentType: .username)
                        .focused($field, equals: .username)
                    EntryField(placeholder: "Mot de passe", text: $password, isSecure: true, contentType: .password)
                        .focused($field, equals: .password)
                }
                if let message {
                    Label(message, systemImage: "exclamationmark.circle.fill")
                        .font(Theme.Typeface.bodyStrong).foregroundStyle(Theme.Palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true).padding(.top, 24)
                }
                Text("Adresse HTTP ou HTTPS, port compris (ex. http://exemple.tv:8080), ou lien M3U complet du fournisseur.")
                    .font(Theme.Typeface.small).foregroundStyle(Theme.Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true).padding(.top, 20)
                Button(isWorking ? "Connexion…" : "Se connecter") {
                    isWorking = true
                    Task {
                        await app.signIn(server: server, username: username, password: password)
                        isWorking = false
                    }
                }
                .buttonStyle(ActionButtonStyle(minWidth: 358))
                .disabled(isWorking || server.isEmpty || (XtreamCredentials.fromM3ULink(server) == nil && (username.isEmpty || password.isEmpty)))
                .focused($field, equals: .submit)
                .padding(.top, 32)
            }
            .frame(width: 920, alignment: .leading)
            .onChange(of: server) { _, value in
                // Lien M3U collé : on le répartit dans les trois champs (le mot de passe reste masqué).
                guard let link = XtreamCredentials.fromM3ULink(value) else { return }
                server = link.server.baseURL.absoluteString
                username = link.username
                password = link.password
            }

            VerticalSeparator().padding(.horizontal, 60)
            PhoneSetupPanel(setup: app.phoneSetup)
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, Theme.Metrics.safeHorizontal)
        .padding(.vertical, 90)
        .onAppear {
            field = .server
            if !DemoMode.isEnabled { app.phoneSetup.start() }
        }
    }
}

/// QR code + code à 6 chiffres + adresse de secours, et l'état de la liaison avec le téléphone.
private struct PhoneSetupPanel: View {
    let setup: PhoneSetupServer

    var body: some View {
        VStack(spacing: 32) {
            Text("Ou avec votre téléphone").font(Theme.Typeface.section).foregroundStyle(Theme.Palette.textPrimary)
            switch setup.status {
            case .unavailable(let reason):
                Text(reason).font(Theme.Typeface.body).foregroundStyle(Theme.Palette.textPrimary)
                    .multilineTextAlignment(.center)
            default:
                if let image = setup.qrImage {
                    Image(uiImage: image)
                        .interpolation(.none)
                        .resizable()
                        .frame(width: 300, height: 300)
                        .padding(28)
                        .background(RoundedRectangle(cornerRadius: Theme.Metrics.rowRadius).fill(Color.white))
                        .accessibilityLabel("QR code de configuration")
                }
                Text("Scannez avec l’appareil photo du téléphone, puis saisissez vos identifiants sur la page qui s’ouvre.")
                    .font(Theme.Typeface.meta).foregroundStyle(Theme.Palette.textPrimary)
                    .multilineTextAlignment(.center)
                statusLine
                if let address = setup.address {
                    Text("Sans QR code : ouvrez \(address) et tapez \(setup.session.displayCode)")
                        .font(Theme.Typeface.small).foregroundStyle(Theme.Palette.textSecondary)
                        .multilineTextAlignment(.center)
                }
            }
            Text("Le téléphone doit être sur le même réseau que l’Apple TV.")
                .font(Theme.Typeface.small).foregroundStyle(Theme.Palette.textSecondary)
                .multilineTextAlignment(.center)
        }
    }

    @ViewBuilder private var statusLine: some View {
        switch setup.status {
        case .phoneConnected:
            Text("Téléphone connecté : remplissez la page, puis « Envoyer ».")
                .font(Theme.Typeface.bodyStrong).foregroundStyle(Theme.Palette.textPrimary).multilineTextAlignment(.center)
        case .signingIn:
            HStack(spacing: 20) {
                ProgressView().tint(Theme.Palette.textPrimary)
                Text("Vérification du compte…").font(Theme.Typeface.bodyStrong).foregroundStyle(Theme.Palette.textPrimary)
            }
        default:
            Text("Code \(setup.session.displayCode)").font(Theme.Typeface.button.monospacedDigit()).foregroundStyle(Theme.Palette.textPrimary)
        }
    }
}
