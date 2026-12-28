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
    var collapsible = false
    private var collapsed: Bool { collapsible && focused.wrappedValue == nil }
    let onSelect: (Value) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Catégories").font(Theme.Typeface.display(44))
                .foregroundStyle(Theme.Palette.textPrimary)
                .lineLimit(1).opacity(collapsed ? 0 : 1)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(entries) { entry in
                        Button { onSelect(entry.value) } label: {
                            Text(entry.title)
                                .font(entry.value == selected ? Theme.Typeface.title(29) : Theme.Typeface.body(28))
                                .opacity(collapsed ? 0 : 1).lineLimit(collapsed ? 1 : 2).multilineTextAlignment(.leading)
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
        .padding(.leading, collapsed ? 0 : 80).padding(.trailing, collapsed ? 0 : 16)
        .padding(.top, 24)
        .frame(width: collapsed ? 72 : Theme.Metrics.railWidth, alignment: .leading)
        .overlay(alignment: .trailing) { Theme.Palette.stroke.frame(width: 2).opacity(collapsed ? 0 : 1) }
        .defaultFocus(focused, selected)
    }
}
