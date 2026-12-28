import SwiftUI
import UIKit

/// Champ de saisie aux couleurs de l'application : anthracite au repos, vermillon sélectionné.
/// Le champ de tvOS impose sa pastille blanche qui grossit ; ici un bouton ouvre le clavier plein
/// écran d'un vrai `UITextField` invisible (remplissage depuis l'iPhone et dictée conservés).
struct EntryField: View {
    let placeholder: String
    @Binding var text: String
    var isSecure = false
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType?
    var onCommit: () -> Void = {}
    @State private var openings = 0

    var body: some View {
        Button { openings += 1 } label: {
            Text(text.isEmpty ? placeholder : (isSecure ? String(repeating: "•", count: text.count) : text))
                .listFont()
                .modifier(PlaceholderColor(isPlaceholder: text.isEmpty))
                .lineLimit(1).truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(ActionButtonStyle(horizontalPadding: 28))
        .background {
            KeyboardField(placeholder: placeholder, text: $text, isSecure: isSecure, keyboard: keyboard,
                          contentType: contentType, openings: openings, onCommit: onCommit)
                .frame(width: 1, height: 1)
        }
        .accessibilityLabel(placeholder)
        .accessibilityValue(isSecure ? "" : text)
    }
}

private struct PlaceholderColor: ViewModifier {
    let isPlaceholder: Bool
    func body(content: Content) -> some View {
        if isPlaceholder { content.secondaryText() } else { content.primaryText() }
    }
}

private struct KeyboardField: UIViewRepresentable {
    let placeholder: String
    @Binding var text: String
    let isSecure: Bool
    let keyboard: UIKeyboardType
    let contentType: UITextContentType?
    /// Augmente à chaque appui : le clavier s'ouvre.
    let openings: Int
    let onCommit: () -> Void

    final class Field: UITextField {
        /// Seul le bouton prend le focus.
        override var canBecomeFocused: Bool { false }
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: KeyboardField
        var openings = 0

        init(_ parent: KeyboardField) { self.parent = parent }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            textField.resignFirstResponder()
            return true
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            parent.text = textField.text ?? ""
            parent.onCommit()
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> Field {
        let field = Field()
        field.delegate = context.coordinator
        field.alpha = 0.02
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        field.returnKeyType = .done
        return field
    }

    func updateUIView(_ field: Field, context: Context) {
        context.coordinator.parent = self
        field.placeholder = placeholder
        field.isSecureTextEntry = isSecure
        field.keyboardType = keyboard
        field.textContentType = contentType
        if !field.isEditing { field.text = text }
        guard context.coordinator.openings != openings else { return }
        context.coordinator.openings = openings
        DispatchQueue.main.async { field.becomeFirstResponder() }
    }
}
