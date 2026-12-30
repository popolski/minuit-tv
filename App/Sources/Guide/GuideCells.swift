import SwiftUI
import UIKit
import MinuitCore

/// Case de programme. Contenu SwiftUI dans une cellule UIKit (UIHostingConfiguration).
final class ProgrammeCell: UICollectionViewCell {
    static let reuseIdentifier = "programme"

    struct Model: Equatable {
        var title: String
        var timeText: String
        var startText: String
        var isPast: Bool
        var isLive: Bool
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
            self.raise()
        }
    }

    override func apply(_ layoutAttributes: UICollectionViewLayoutAttributes) {
        super.apply(layoutAttributes)
        raise()
    }

    /// La case sélectionnée passe devant le trait de l'heure actuelle.
    private func raise() { layer.zPosition = isFocused ? 5 : 1 }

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

/// Titre et horaires, selon la place : une case étroite ne garde que l'heure de début, puis rien.
private struct ProgrammeCellContent: View {
    let model: ProgrammeCell.Model
    let focused: Bool

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            VStack(alignment: .leading, spacing: 1) {
                if width >= 90 {
                    Text(model.title).font(Theme.Typeface.font(model.isLive || focused ? .semibold : .medium, 28))
                        .foregroundStyle(focused ? Theme.Palette.onAccent : (model.isGap || model.isPast ? Theme.Palette.textSecondary : Theme.Palette.textPrimary))
                    if !model.isGap {
                        Text(width < 210 ? model.startText : model.timeText).font(Theme.Typeface.small.monospacedDigit())
                            .foregroundStyle(focused ? Theme.Palette.onAccent.opacity(0.65) : Color.white.opacity(0.56))
                    }
                }
            }
            .lineLimit(1)
            .padding(.leading, width < 150 ? 12 : 22)
            .padding(.trailing, 10)
            .frame(width: width, height: proxy.size.height, alignment: .leading)
        }
        .background(RoundedRectangle(cornerRadius: 14).fill(fill))
        .accessibilityHidden(true)
    }

    private var fill: Color {
        if focused { return Theme.Palette.accent }
        return .white.opacity(model.isLive ? 0.18 : (model.isGap || model.isPast ? 0.045 : 0.085))
    }
}

/// En-tête de ligne, collant à gauche : logo (ou nom) de la chaîne, et étoile des favoris.
final class ChannelHeaderView: UICollectionReusableView {
    static let reuseIdentifier = "channelHeader"
    private var hostingView: UIView?

    override func apply(_ layoutAttributes: UICollectionViewLayoutAttributes) {
        super.apply(layoutAttributes)
        // Au-dessus des cases, dont la profondeur est fixée à la main (voir ProgrammeCell.raise).
        layer.zPosition = CGFloat(layoutAttributes.zIndex)
    }

    func configure(channel: Channel, name: String, isFavorite: Bool) {
        hostingView?.removeFromSuperview()
        let view = UIHostingConfiguration {
            HStack(spacing: 8) {
                ChannelLogoView(channel: channel, size: CGSize(width: 180, height: 58), alignment: .leading)
                if isFavorite {
                    Image(systemName: "star.fill").font(.system(size: 24)).foregroundStyle(Theme.Palette.glow)
                }
            }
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

/// Trait vertical de l'heure actuelle.
final class NowLineView: UICollectionReusableView {
    static let reuseIdentifier = "nowLine"

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(Theme.Palette.glow)
        isUserInteractionEnabled = false
    }

    override func apply(_ layoutAttributes: UICollectionViewLayoutAttributes) {
        super.apply(layoutAttributes)
        // Au-dessus des cases, dont la profondeur est fixée à la main (voir ProgrammeCell.raise).
        layer.zPosition = CGFloat(layoutAttributes.zIndex)
    }

    required init?(coder: NSCoder) { fatalError() }
}

/// Frise horaire collante : les demi-heures, et l'heure actuelle dans une pastille dorée. Recalculée
/// à chaque application d'attributs (la vue suit le défilement).
final class TimeHeaderView: UICollectionReusableView {
    static let reuseIdentifier = "timeHeader"
    private var labels: [UILabel] = []
    private let nowLabel = UILabel()
    /// Relie la pastille au trait de la grille.
    private let stem = UIView()
    private var timeline: GuideTimeline?
    private var channelColumnWidth: CGFloat = 0
    private var offsetX: CGFloat = 0

    private static let nowSize = CGSize(width: 104, height: 38)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(Theme.Palette.background)
        nowLabel.font = Theme.Typeface.uiFont(.bold, 26)
        nowLabel.textColor = UIColor(Theme.Palette.onAccent)
        nowLabel.textAlignment = .center
        nowLabel.backgroundColor = UIColor(Theme.Palette.glow)
        nowLabel.layer.cornerRadius = Self.nowSize.height / 2
        nowLabel.layer.masksToBounds = true
        nowLabel.bounds = CGRect(origin: .zero, size: Self.nowSize)
        stem.backgroundColor = UIColor(Theme.Palette.glow)
        addSubview(stem)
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
        // Au-dessus des cases, dont la profondeur est fixée à la main (voir ProgrammeCell.raise).
        layer.zPosition = CGFloat(layoutAttributes.zIndex)
        offsetX = layoutAttributes.frame.minX
        refresh()
    }

    /// Replace les heures et celle de l'instant.
    func refresh() {
        guard let timeline else { return }
        let now = Date()
        let nowX = channelColumnWidth + CGFloat(timeline.x(for: now)) - offsetX
        let showsNow = nowX >= channelColumnWidth && nowX <= bounds.width && now >= timeline.origin && now <= timeline.end
        nowLabel.isHidden = !showsNow
        stem.isHidden = !showsNow
        stem.frame = CGRect(x: nowX - 1.5, y: 22, width: 3, height: bounds.height - 22)
        nowLabel.text = now.clockText
        nowLabel.center = CGPoint(x: min(nowX, bounds.width - Self.nowSize.width / 2), y: 22)

        var index = 0
        for tick in timeline.ticks(stepMinutes: 30) {
            let x = channelColumnWidth + CGFloat(tick.x) - offsetX
            guard x >= channelColumnWidth - 1, x <= bounds.width - 80 else { continue }
            let label: UILabel
            if index < labels.count {
                label = labels[index]
            } else {
                label = UILabel()
                label.font = Theme.Typeface.uiFont(.medium, 26)
                label.textColor = UIColor(Theme.Palette.textSecondary)
                insertSubview(label, belowSubview: stem)
                labels.append(label)
            }
            label.text = tick.label
            label.sizeToFit()
            label.frame.origin = CGPoint(x: x + 4, y: 22 - label.bounds.height / 2)
            // L'heure ronde s'efface quand l'heure actuelle la touche.
            label.isHidden = showsNow && label.frame.insetBy(dx: -10, dy: 0).intersects(nowLabel.frame)
            index += 1
        }
        for extra in labels.dropFirst(index) { extra.isHidden = true }
    }
}
