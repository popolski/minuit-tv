import SwiftUI
import UIKit
import MinuitCore

/// Case de programme. Contenu SwiftUI dans une cellule UIKit (UIHostingConfiguration).
final class ProgrammeCell: UICollectionViewCell {
    static let reuseIdentifier = "programme"

    struct Model: Equatable {
        var title: String
        var timeText: String
        var isNow: Bool
        var isPast: Bool
        var isGap: Bool
        var progress: Double
    }

    private var model: Model?
    private var hostedView: (UIView & UIContentView)?
    /// Partie de la case passée sous la colonne des chaînes : le texte commence après.
    private var hiddenWidth: CGFloat = 0

    func configure(_ model: Model, hiddenWidth: CGFloat) {
        self.model = model
        self.hiddenWidth = hiddenWidth
        render(focused: isFocused)
    }

    func setHiddenWidth(_ width: CGFloat) {
        guard abs(width - hiddenWidth) > 1 else { return }
        hiddenWidth = width
        render(focused: isFocused)
    }

    override func didUpdateFocus(in context: UIFocusUpdateContext, with coordinator: UIFocusAnimationCoordinator) {
        super.didUpdateFocus(in: context, with: coordinator)
        coordinator.addCoordinatedAnimations { [weak self] in
            guard let self else { return }
            self.render(focused: self.isFocused)
        }
    }

    private func render(focused: Bool) {
        guard let model else { return }
        let configuration = UIHostingConfiguration {
            // Près des bords de l'écran, la zone sûre de tvOS décalerait le contenu dans la case.
            ProgrammeCellContent(model: model, focused: focused, hiddenWidth: hiddenWidth)
                .ignoresSafeArea()
        }
        .margins(.all, 0)
        // Vue posée à la taille exacte de la case, comme les en-têtes : avec `contentConfiguration`,
        // la cellule calcule sa propre hauteur (zone sûre comprise) et déborde en bas d'écran.
        if let hostedView {
            hostedView.configuration = configuration
        } else {
            let view = configuration.makeContentView()
            view.frame = contentView.bounds
            view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            contentView.addSubview(view)
            hostedView = view
        }
    }
}

private struct ProgrammeCellContent: View {
    let model: ProgrammeCell.Model
    let focused: Bool
    let hiddenWidth: CGFloat

    var body: some View {
        Text(model.title)
            .font(focused ? Theme.Typeface.title(29) : Theme.Typeface.programme(28))
            .foregroundStyle(titleColor)
            .lineLimit(1)
            .padding(.leading, hiddenWidth)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(fill))
            .clipped()
            .accessibilityLabel(model.title + ", " + model.timeText)
    }

    private var titleColor: Color {
        if focused { return Theme.Palette.onFocus }
        if model.isGap || model.isPast { return Theme.Palette.textTertiary }
        return Theme.Palette.textPrimary
    }

    private var fill: Color {
        if focused { return Theme.Palette.focusFill }
        return Theme.Palette.surface.opacity(model.isGap || model.isPast ? 0.62 : 1)
    }
}

/// En-tête de ligne, collant à gauche : numéro et logo seulement, pour laisser la largeur
/// aux programmes (le nom de la chaîne est dans la fiche en haut du guide). Une chaîne sans
/// logo garde sa tuile avec son nom (ChannelLogoView).
final class ChannelHeaderView: UICollectionReusableView {
    static let reuseIdentifier = "channelHeader"
    private var hostingView: UIView?

    func configure(channel: Channel, name: String, isFavorite: Bool) {
        hostingView?.removeFromSuperview()
        let view = UIHostingConfiguration {
            HStack(spacing: 10) {
                VStack(spacing: 6) {
                    Text(channel.number.map(String.init) ?? " ")
                        .font(Theme.Typeface.time(20)).foregroundStyle(Theme.Palette.textTertiary)
                    if isFavorite { Image(systemName: "star.fill").font(.system(size: 14)).foregroundStyle(Theme.Palette.moon) }
                }
                .frame(width: 40)
                ChannelLogoView(channel: channel, size: CGSize(width: 128, height: 56), showsTile: false)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(name)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.Palette.night.opacity(0.97))
            .ignoresSafeArea()
        }
        .margins(.all, 0)
        .makeContentView()
        view.frame = bounds
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(view)
        hostingView = view
    }
}

/// Frise horaire collante en haut. Ses graduations sont recalculées à chaque
/// application d'attributs (la vue suit le défilement horizontal).
final class TimeHeaderView: UICollectionReusableView {
    static let reuseIdentifier = "timeHeader"
    private var labels: [UILabel] = []
    private let nowLabel = UILabel()
    private var timeline: GuideTimeline?
    private var channelColumnWidth: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(Theme.Palette.night).withAlphaComponent(0.97)
    }

    required init?(coder: NSCoder) { fatalError() }

    func configure(timeline: GuideTimeline, channelColumnWidth: CGFloat) {
        self.timeline = timeline
        self.channelColumnWidth = channelColumnWidth
        relayout(offsetX: frame.minX)
    }

    override func apply(_ layoutAttributes: UICollectionViewLayoutAttributes) {
        super.apply(layoutAttributes)
        relayout(offsetX: layoutAttributes.frame.minX)
    }

    private func relayout(offsetX: CGFloat) {
        guard let timeline else { return }
        let ticks = timeline.ticks(stepMinutes: 30)
        let now = Date()
        let currentX = channelColumnWidth + CGFloat(timeline.x(for: now)) - offsetX
        let inView = currentX >= channelColumnWidth && currentX < bounds.width
        var index = 0
        for tick in ticks {
            let x = channelColumnWidth + CGFloat(tick.x) - offsetX
            guard x >= channelColumnWidth - 4, x < bounds.width - 42 else { continue }
            if inView && abs(currentX - x) < 112 { continue }
            let label: UILabel
            if index < labels.count {
                label = labels[index]
            } else {
                label = UILabel()
                label.font = UIFont(name: "Manrope-SemiBold", size: 28)
                label.textColor = UIColor(Theme.Palette.textSecondary)
                addSubview(label)
                labels.append(label)
            }
            label.isHidden = false
            label.text = tick.label
            label.sizeToFit()
            label.frame.origin = CGPoint(x: max(channelColumnWidth, x - label.bounds.width / 2), y: 4)
            index += 1
        }
        for extra in labels.dropFirst(index) { extra.isHidden = true }
        if nowLabel.superview == nil {
            nowLabel.font = UIFont(name: "Manrope-ExtraBold", size: 32)
            nowLabel.textColor = UIColor(Theme.Palette.textPrimary)
            addSubview(nowLabel)
        }
        nowLabel.isHidden = !inView
        nowLabel.text = now.clockText
        nowLabel.sizeToFit()
        nowLabel.frame.origin = CGPoint(x: min(bounds.width - nowLabel.bounds.width,
                                                 max(channelColumnWidth, currentX - nowLabel.bounds.width / 2)), y: 0)
    }
}

/// Le triangle reste dans la règle, sans traverser les titres.
final class NowLineView: UICollectionReusableView {
    static let reuseIdentifier = "nowLine"

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        isUserInteractionEnabled = false
    }

    override func draw(_ rect: CGRect) {
        let marker = UIBezierPath()
        marker.move(to: .zero)
        marker.addLine(to: CGPoint(x: bounds.width, y: 0))
        marker.addLine(to: CGPoint(x: bounds.midX, y: bounds.height))
        marker.close()
        UIColor(Theme.Palette.textPrimary).setFill()
        marker.fill()
    }

    required init?(coder: NSCoder) { fatalError() }
}
