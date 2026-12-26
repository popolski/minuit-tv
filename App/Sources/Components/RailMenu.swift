import SwiftUI

/// Entrée du menu à icônes.
struct RailEntry<Value: Hashable>: Identifiable {
    let value: Value
    let title: String
    let icon: String
    /// Première entrée d'un groupe (catégories) : séparée des précédentes.
    var startsGroup = false

    var id: Value { value }
}

/// Menu de gauche : une colonne d'icônes, qui se déplie avec les noms dès qu'elle a le focus.
/// Déplié, il passe par-dessus le contenu (qui ne bouge pas) ; la partie droite suit le focus,
/// comme dans les réglages de tvOS.
struct RailMenu<Value: Hashable>: View {
    let entries: [RailEntry<Value>]
    let selected: Value
    /// Préfixe des identifiants d'accessibilité (tests d'interface).
    let identifierPrefix: String
    var focused: FocusState<Value?>.Binding
    let onSelect: (Value) -> Void

    private var isOpen: Bool { focused.wrappedValue != nil }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                ForEach(entries) { entry in
                    VStack(alignment: .leading, spacing: 14) {
                        if entry.startsGroup {
                            Capsule().fill(Color.white.opacity(0.14))
                                .frame(width: 28, height: 2)
                                .padding(.leading, 18)
                        }
                        button(entry)
                    }
                }
            }
            .padding(.leading, 52)
            .padding(.top, 52)
            .padding(.bottom, 80)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .listFade(top: 40, bottom: 80)
        .frame(width: isOpen ? 560 : Theme.Metrics.railWidth, alignment: .leading)
        .background(alignment: .leading) {
            // Voile sous les noms : le contenu recouvert reste devinable, sans gêner la lecture.
            LinearGradient(stops: [.init(color: Theme.Palette.night, location: 0),
                                   .init(color: Theme.Palette.night.opacity(0.985), location: 0.62),
                                   .init(color: Theme.Palette.night.opacity(0), location: 1)],
                           startPoint: .leading, endPoint: .trailing)
                .frame(width: 780)
                .opacity(isOpen ? 1 : 0)
                .allowsHitTesting(false)
        }
        // La place réservée ne change pas : le menu déplié déborde sur le contenu.
        .frame(width: Theme.Metrics.railWidth, alignment: .leading)
        .animation(Theme.Motion.standard, value: isOpen)
        .defaultFocus(focused, selected)
    }

    private func button(_ entry: RailEntry<Value>) -> some View {
        Button { onSelect(entry.value) } label: {
            HStack(spacing: 10) {
                Image(systemName: entry.icon)
                    .font(.system(size: 25, weight: .medium))
                    .frame(width: 64, height: 64)
                if isOpen {
                    Text(entry.title).font(Theme.Typeface.label(26)).lineLimit(1)
                        .padding(.trailing, 28)
                        .transition(.opacity)
                }
            }
        }
        .buttonStyle(RailButtonStyle(isSelected: entry.value == selected, isOpen: isOpen))
        .focused(focused, equals: entry.value)
        .accessibilityLabel(entry.title)
        .accessibilityIdentifier("\(identifierPrefix)\(entry.title)")
    }
}

/// Pastille du menu : ronde repliée, allongée dépliée.
private struct RailButtonStyle: ButtonStyle {
    let isSelected: Bool
    let isOpen: Bool

    func makeBody(configuration: Configuration) -> some View {
        StyledLabel(configuration: configuration, isSelected: isSelected, isOpen: isOpen)
    }

    private struct StyledLabel: View {
        let configuration: ButtonStyleConfiguration
        let isSelected: Bool
        let isOpen: Bool
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .foregroundStyle(isFocused ? Theme.Palette.onFocus : (isSelected ? Theme.Palette.textPrimary : Theme.Palette.textSecondary))
                .frame(width: isOpen ? 400 : 64, height: 64, alignment: .leading)
                .background(
                    Capsule(style: .continuous)
                        .fill(isFocused ? Theme.Palette.focusFill : (isSelected ? Color.white.opacity(0.14) : Color.clear))
                )
                // La pastille dépliée déborde à droite, mais la place du bouton reste celle de
                // l'icône : le menu ne recouvre pas la première carte pour le moteur de focus, et
                // la flèche droite y mène toujours.
                .frame(width: 64, height: 64, alignment: .leading)
                .animation(Theme.Motion.quick, value: isFocused)
        }
    }
}
