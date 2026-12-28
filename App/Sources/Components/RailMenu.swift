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

/// Catégories visibles sans déplier une colonne d’icônes.
struct RailMenu<Value: Hashable>: View {
    let entries: [RailEntry<Value>]
    let selected: Value
    /// Préfixe des identifiants d'accessibilité (tests d'interface).
    let identifierPrefix: String
    var focused: FocusState<Value?>.Binding
    let onSelect: (Value) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Catégories").font(Theme.Typeface.display(44))
                .foregroundStyle(Theme.Palette.textPrimary)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(entries) { entry in
                        Button { onSelect(entry.value) } label: {
                            Text(entry.title)
                                .font(entry.value == selected ? Theme.Typeface.title(29) : Theme.Typeface.body(28))
                                .lineLimit(2).multilineTextAlignment(.leading)
                                .primaryText()
                        }
                        .buttonStyle(PlainRowButtonStyle(horizontalPadding: 10, verticalPadding: 10))
                        .focused(focused, equals: entry.value)
                        .accessibilityLabel(entry.title)
                        .accessibilityIdentifier("\(identifierPrefix)\(entry.title)")
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .padding(.leading, 80).padding(.trailing, 16)
        .padding(.top, 24)
        .frame(width: Theme.Metrics.railWidth, alignment: .leading)
        .overlay(alignment: .trailing) { Theme.Palette.stroke.frame(width: 2) }
        .defaultFocus(focused, selected)
    }
}
