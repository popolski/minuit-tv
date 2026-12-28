import SwiftUI
import UIKit
import MinuitCore

/// Case de programme. Contenu SwiftUI dans une cellule UIKit (UIHostingConfiguration).
final class ProgrammeCell: UICollectionViewCell {
    static let reuseIdentifier = "programme"

    struct Model: Equatable {
        var title: String
        var timeText: String
        var isPast: Bool
        var isGap: Bool
    }

    private var model: Model?
    private var hostedView: (UIView & UIContentView)?

    func configure(_ model: Model) {
        self.model = model
        isAccessibilityElement = true
        accessibilityLabel = "\(model.title), \(model.timeText)"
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
            ProgrammeCellContent(model: model, focused: focused)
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

/// Le titre seul, comme sur la maquette ; horaires et résumé sont dans la ligne d'information du haut.
private struct ProgrammeCellContent: View {
    let model: ProgrammeCell.Model
    let focused: Bool

    var body: some View {
        Text(model.title)
            .font(focused ? Theme.Typeface.bodyStrong : Theme.Typeface.body)
            .foregroundStyle(focused ? Theme.Palette.onAccent
                             : (model.isGap || model.isPast ? Theme.Palette.textSecondary : Theme.Palette.textPrimary))
            .lineLimit(1)
            .padding(.leading, 24)
            .padding(.trailing, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(focused ? Theme.Palette.accent : Theme.Palette.surface))
            .accessibilityHidden(true)
    }
}

/// En-tête de ligne, collant à gauche : logo (ou nom) de la chaîne, et étoile des favoris.
final class ChannelHeaderView: UICollectionReusableView {
    static let reuseIdentifier = "channelHeader"
    private var hostingView: UIView?

    func configure(channel: Channel, name: String, isFavorite: Bool) {
        hostingView?.removeFromSuperview()
        let view = UIHostingConfiguration {
            HStack(spacing: 8) {
                ChannelLogoView(channel: channel, size: CGSize(width: 184, height: 60), alignment: .leading)
                if isFavorite {
                    Image(systemName: "star.fill").font(.system(size: 24)).foregroundStyle(Theme.Palette.textPrimary)
                }
            }
            .padding(.leading, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(Theme.Palette.background)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(name)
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

/// Frise horaire collante : heures au-dessus d'un axe gradué, heure actuelle en gras avec son
/// repère ivoire. Recalculée à chaque application d'attributs (la vue suit le défilement).
final class TimeHeaderView: UICollectionReusableView {
    static let reuseIdentifier = "timeHeader"
    private var labels: [UILabel] = []
    private let nowLabel = UILabel()
    private let axis = CAShapeLayer()
    private let marker = CAShapeLayer()
    private var timeline: GuideTimeline?
    private var channelColumnWidth: CGFloat = 0
    private var offsetX: CGFloat = 0

    private static let axisY: CGFloat = 56

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(Theme.Palette.background)
        axis.strokeColor = UIColor(Theme.Palette.textSecondary).cgColor
        axis.fillColor = nil
        axis.lineWidth = 2
        marker.fillColor = UIColor(Theme.Palette.textPrimary).cgColor
        layer.addSublayer(axis)
        layer.addSublayer(marker)
        nowLabel.font = Theme.Typeface.uiFont(.extrabold, 32)
        nowLabel.textColor = UIColor(Theme.Palette.textPrimary)
        addSubview(nowLabel)
    }

    required init?(coder: NSCoder) { fatalError() }

    func configure(timeline: GuideTimeline, channelColumnWidth: CGFloat) {
        self.timeline = timeline
        self.channelColumnWidth = channelColumnWidth
        offsetX = frame.minX
        refresh()
    }

    override func apply(_ layoutAttributes: UICollectionViewLayoutAttributes) {
        super.apply(layoutAttributes)
        offsetX = layoutAttributes.frame.minX
        refresh()
    }

    /// Replace les heures et le repère de l'heure actuelle.
    func refresh() {
        guard let timeline else { return }
        let now = Date()
        let nowX = channelColumnWidth + CGFloat(timeline.x(for: now)) - offsetX
        let showsNow = nowX >= channelColumnWidth && nowX <= bounds.width && now >= timeline.origin && now <= timeline.end
        nowLabel.isHidden = !showsNow
        nowLabel.text = now.clockText
        nowLabel.sizeToFit()
        nowLabel.center = CGPoint(x: min(nowX, bounds.width - nowLabel.bounds.width / 2), y: 18)

        let path = CGMutablePath()
        path.move(to: CGPoint(x: channelColumnWidth, y: Self.axisY))
        path.addLine(to: CGPoint(x: bounds.width, y: Self.axisY))
        var index = 0
        for tick in timeline.ticks(stepMinutes: 30) {
            let x = channelColumnWidth + CGFloat(tick.x) - offsetX
            guard x >= channelColumnWidth, x <= bounds.width else { continue }
            path.move(to: CGPoint(x: x, y: Self.axisY))
            path.addLine(to: CGPoint(x: x, y: Self.axisY - 16))
            // L'heure ronde s'efface sous l'heure actuelle quand elles se touchent.
            if showsNow, abs(x - nowX) < 100 { continue }
            let label: UILabel
            if index < labels.count {
                label = labels[index]
            } else {
                label = UILabel()
                label.font = Theme.Typeface.uiFont(.medium, 28)
                label.textColor = UIColor(Theme.Palette.textPrimary)
                addSubview(label)
                labels.append(label)
            }
            label.isHidden = false
            label.text = tick.label
            label.sizeToFit()
            label.center = CGPoint(x: min(x, bounds.width - label.bounds.width / 2), y: 18)
            index += 1
        }
        for extra in labels.dropFirst(index) { extra.isHidden = true }

        let triangle = CGMutablePath()
        if showsNow {
            triangle.addLines(between: [CGPoint(x: nowX - 13, y: 38), CGPoint(x: nowX + 13, y: 38), CGPoint(x: nowX, y: 54)])
            triangle.closeSubpath()
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        axis.path = path
        marker.path = triangle
        CATransaction.commit()
    }
}
