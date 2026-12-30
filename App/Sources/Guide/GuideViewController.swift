import SwiftUI
import UIKit
import MinuitCore

/// Grille du guide. Fenêtre glissante de 12 h (re-calculée en atteignant un bord)
/// pour garder un nombre de cases borné même avec des milliers de chaînes.
final class GuideViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate, GuideLayoutDataSource {
    private let app: AppModel
    private let onSelect: (Programme?, Channel) -> Void
    /// Case focalisée (programme, ou trou du guide), pour la fiche en tête d'écran.
    var onFocus: ((Programme?, Channel) -> Void)?
    private let layout = GuideLayout()
    private var collectionView: UICollectionView!

    private(set) var timeline: GuideTimeline
    private var channels: [Channel] = []
    /// Groupe de chaînes affiché (Favoris, Toutes, une catégorie…).
    private(set) var context: ChannelListContext = .all
    private var slotCache: [Int: [EPGSlot]] = [:]
    private var lastRevision = -1
    private var fetchWorkItem: DispatchWorkItem?
    private var observing = true
    private var clockTimer: Timer?
    /// Ligne focalisée : garde des lignes entières à l'écran pendant le défilement.
    private var focusedRow = 0
    /// Case qui doit reprendre le focus pendant un glissement de la fenêtre.
    private var keptIndexPath: IndexPath?
    /// Départ de l'écran : après une longue absence, le guide revient à maintenant.
    private var leftAt: Date?

    static let windowHours: Double = 12
    /// Deux heures à l'écran, comme sur la maquette.
    static let pointsPerMinute: Double = 12

    init(app: AppModel, onSelect: @escaping (Programme?, Channel) -> Void) {
        self.app = app
        self.onSelect = onSelect
        timeline = GuideTimeline.around(Date(), pastHours: 1.5, futureHours: Self.windowHours - 1.5,
                                        pointsPerMinute: Self.pointsPerMinute, timeZone: .current)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        layout.dataSource = self
        collectionView = UICollectionView(frame: view.bounds, collectionViewLayout: layout)
        collectionView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        collectionView.backgroundColor = .clear
        // Les marges sont posées par l'écran SwiftUI, pas par la zone sûre du système.
        collectionView.contentInsetAdjustmentBehavior = .never
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.remembersLastFocusedIndexPath = true
        collectionView.register(ProgrammeCell.self, forCellWithReuseIdentifier: ProgrammeCell.reuseIdentifier)
        collectionView.register(ChannelHeaderView.self, forSupplementaryViewOfKind: GuideLayout.channelHeaderKind,
                                withReuseIdentifier: ChannelHeaderView.reuseIdentifier)
        collectionView.register(TimeHeaderView.self, forSupplementaryViewOfKind: GuideLayout.timeHeaderKind,
                                withReuseIdentifier: TimeHeaderView.reuseIdentifier)
        collectionView.register(NowLineView.self, forSupplementaryViewOfKind: GuideLayout.nowLineKind,
                                withReuseIdentifier: NowLineView.reuseIdentifier)
        view.addSubview(collectionView)
        reloadChannels()
        observeEPG()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        observing = true
        if channels.count != app.channels(in: context).count { reloadChannels() }
        // Retour d'une fiche ou du lecteur : le guide reste où il était.
        if leftAt.map({ Date().timeIntervalSince($0) > 1800 }) ?? true { jump(to: Date()) }
        requestVisibleEPG()
        // L'heure actuelle avance dans la frise même sans défilement.
        clockTimer?.invalidate()
        clockTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let collectionView = self?.collectionView else { return }
                for case let header as TimeHeaderView in collectionView.visibleSupplementaryViews(ofKind: GuideLayout.timeHeaderKind) {
                    header.refresh()
                }
                // Le trait de l'heure avance aussi.
                collectionView.collectionViewLayout.invalidateLayout()
            }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        observing = false
        leftAt = Date()
        clockTimer?.invalidate()
    }

    // MARK: Données

    /// Change de groupe : liste rechargée, retour en haut, même heure.
    func setContext(_ newContext: ChannelListContext) {
        guard newContext != context || !isViewLoaded else { return }
        context = newContext
        guard isViewLoaded else { return }
        reloadChannels()
        collectionView.setContentOffset(CGPoint(x: collectionView.contentOffset.x, y: 0), animated: false)
        requestVisibleEPG()
    }

    func reloadChannels() {
        channels = app.channels(in: context)
        slotCache.removeAll()
        layout.invalidateRows()
        collectionView?.reloadData()
    }

    private func observeEPG() {
        withObservationTracking {
            _ = app.epg.revision
        } onChange: { [weak self] in
            let target = self
            DispatchQueue.main.async {
                target?.epgDidChange()
                target?.observeEPG()
            }
        }
    }

    /// Nouvelles données de guide : on recalcule uniquement les lignes en cache
    /// et on recharge celles qui ont changé, sans perdre le focus.
    private func epgDidChange() {
        guard isViewLoaded else { return }
        var changed = IndexSet()
        for (row, old) in slotCache {
            let fresh = computeSlots(row)
            if fresh != old {
                slotCache[row] = fresh
                changed.insert(row)
            }
        }
        guard !changed.isEmpty else { return }
        layout.invalidateRows()
        UIView.performWithoutAnimation {
            collectionView.reloadSections(changed)
        }
    }

    private func computeSlots(_ row: Int) -> [EPGSlot] {
        guard channels.indices.contains(row) else { return [] }
        return app.epg.index.slots(for: channels[row].id, in: timeline.interval, minimumGap: 5 * 60)
    }

    private func slots(_ row: Int) -> [EPGSlot] {
        if let cached = slotCache[row] { return cached }
        let value = computeSlots(row)
        slotCache[row] = value
        return value
    }

    var rowCount: Int { channels.count }

    func spans(forRow row: Int) -> [(x: Double, width: Double)] {
        slots(row).map { timeline.span(for: $0.interval) ?? (0, 0) }
    }

    // MARK: Fenêtre temporelle

    /// Montre une autre heure : maintenant, ce soir, demain soir.
    func jump(to date: Date) {
        timeline = GuideTimeline.around(date, pastHours: 1.5, futureHours: Self.windowHours - 1.5,
                                        pointsPerMinute: Self.pointsPerMinute, timeZone: .current)
        slotCache.removeAll()
        layout.invalidateRows()
        // Sinon la grille redonnerait le focus au même numéro de case, à une tout autre heure.
        collectionView.remembersLastFocusedIndexPath = false
        collectionView.reloadData()
        collectionView.layoutIfNeeded()
        // La demi-heure commence juste après la colonne des chaînes.
        let halfHour = Date(timeIntervalSince1970: (date.timeIntervalSince1970 / 1800).rounded(.down) * 1800)
        collectionView.setContentOffset(CGPoint(x: max(0, layout.x(for: halfHour) - layout.channelColumnWidth),
                                                y: collectionView.contentOffset.y), animated: false)
        requestVisibleEPG()
    }

    /// Fait glisser la fenêtre au bord de la grille. `kept` désigne la case focalisée : elle garde
    /// le focus et l'heure affichée ne bouge pas, seule la suite devient atteignable.
    private func shiftWindow(byHours hours: Double, keeping kept: (row: Int, date: Date)) {
        let origin = timeline.origin.addingTimeInterval(hours * 3600)
        timeline = GuideTimeline(origin: origin, end: origin.addingTimeInterval(Self.windowHours * 3600),
                                 pointsPerMinute: Self.pointsPerMinute, timeZone: .current)
        slotCache.removeAll()
        layout.invalidateRows()
        // Sinon la grille redonnerait le focus au même numéro de case, six heures plus loin.
        keptIndexPath = slots(kept.row).lastIndex { $0.interval.start <= kept.date }.map { IndexPath(item: $0, section: kept.row) }
        collectionView.remembersLastFocusedIndexPath = false
        collectionView.reloadData()
        collectionView.layoutIfNeeded()
        let maxX = max(0, collectionView.contentSize.width - collectionView.bounds.width)
        let x = collectionView.contentOffset.x - CGFloat(hours * 60 * Self.pointsPerMinute)
        collectionView.setContentOffset(CGPoint(x: min(max(0, x), maxX), y: alignedY(collectionView.contentOffset.y)), animated: false)
        collectionView.layoutIfNeeded()
        collectionView.setNeedsFocusUpdate()
        collectionView.updateFocusIfNeeded()
        DispatchQueue.main.async {
            self.keptIndexPath = nil
            self.collectionView.remembersLastFocusedIndexPath = true
        }
        requestVisibleEPG()
    }

    func indexPathForPreferredFocusedView(in collectionView: UICollectionView) -> IndexPath? { keptIndexPath }

    // MARK: UICollectionViewDataSource

    func numberOfSections(in collectionView: UICollectionView) -> Int { channels.count }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        slots(section).count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: ProgrammeCell.reuseIdentifier, for: indexPath) as! ProgrammeCell
        let rowSlots = slots(indexPath.section)
        guard rowSlots.indices.contains(indexPath.item) else { return cell }
        let now = Date()
        switch rowSlots[indexPath.item] {
        case .programme(let programme):
            cell.configure(.init(title: programme.title, timeText: "\(programme.start.clockText) – \(programme.end.clockText)",
                                 startText: programme.start.clockText, isPast: programme.hasEnded(at: now),
                                 isLive: programme.isAiring(at: now), isGap: false))
        case .gap(let interval):
            cell.configure(.init(title: "Non communiqué", timeText: interval.start.clockText,
                                 startText: interval.start.clockText, isPast: interval.end <= now, isLive: false, isGap: true))
        }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, viewForSupplementaryElementOfKind kind: String,
                        at indexPath: IndexPath) -> UICollectionReusableView {
        switch kind {
        case GuideLayout.channelHeaderKind:
            let view = collectionView.dequeueReusableSupplementaryView(ofKind: kind, withReuseIdentifier: ChannelHeaderView.reuseIdentifier,
                                                                       for: indexPath) as! ChannelHeaderView
            if channels.indices.contains(indexPath.section) {
                let channel = channels[indexPath.section]
                view.configure(channel: channel, name: app.displayName(channel), isFavorite: app.isFavorite(channel.id))
            }
            return view
        case GuideLayout.nowLineKind:
            return collectionView.dequeueReusableSupplementaryView(ofKind: kind, withReuseIdentifier: NowLineView.reuseIdentifier, for: indexPath)
        default:
            let view = collectionView.dequeueReusableSupplementaryView(ofKind: kind, withReuseIdentifier: TimeHeaderView.reuseIdentifier,
                                                                       for: indexPath) as! TimeHeaderView
            view.configure(timeline: timeline, channelColumnWidth: layout.channelColumnWidth)
            return view
        }
    }

    // MARK: UICollectionViewDelegate

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard channels.indices.contains(indexPath.section) else { return }
        let channel = channels[indexPath.section]
        let rowSlots = slots(indexPath.section)
        guard rowSlots.indices.contains(indexPath.item) else { return }
        if case .programme(let programme) = rowSlots[indexPath.item] {
            onSelect(programme, channel)
        } else {
            onSelect(nil, channel)
        }
    }

    func collectionView(_ collectionView: UICollectionView, didUpdateFocusIn context: UICollectionViewFocusUpdateContext,
                        with coordinator: UIFocusAnimationCoordinator) {
        guard let indexPath = context.nextFocusedIndexPath else { return }
        focusedRow = indexPath.section
        let rowSlots = slots(indexPath.section)
        guard rowSlots.indices.contains(indexPath.item) else { return }
        let interval = rowSlots[indexPath.item].interval
        if channels.indices.contains(indexPath.section) {
            if case .programme(let programme) = rowSlots[indexPath.item] {
                onFocus?(programme, channels[indexPath.section])
            } else {
                onFocus?(nil, channels[indexPath.section])
            }
        }
        // Glissement en cours : ce focus est celui que la grille vient de rendre à la même case.
        guard keptIndexPath == nil else { return }
        collectionView.remembersLastFocusedIndexPath = true
        // Passer de haut en bas sur une chaîne sans programme (une seule case, toute la fenêtre) ne
        // doit pas changer la fenêtre.
        if case .gap = rowSlots[indexPath.item], context.previouslyFocusedIndexPath?.section != indexPath.section { return }
        // Bord de fenêtre atteint : la fenêtre glisse, la case focalisée garde le focus.
        if indexPath.item == rowSlots.count - 1, interval.end >= timeline.end.addingTimeInterval(-60) {
            DispatchQueue.main.async { self.shiftWindow(byHours: 6, keeping: (indexPath.section, min(interval.end, self.timeline.end).addingTimeInterval(-1))) }
        } else if indexPath.item == 0, interval.start <= timeline.origin.addingTimeInterval(60),
                  timeline.origin > Date().addingTimeInterval(-Double(maxArchiveDays()) * 86_400) {
            DispatchQueue.main.async { self.shiftWindow(byHours: -6, keeping: (indexPath.section, max(interval.start, self.timeline.origin))) }
        }
    }

    private func maxArchiveDays() -> Int { max(1, channels.compactMap { $0.archive?.days }.max() ?? 1) }

    /// tvOS passe aussi par ici quand c'est le focus qui fait défiler la grille.
    func scrollViewWillEndDragging(_ scrollView: UIScrollView, withVelocity velocity: CGPoint,
                                   targetContentOffset: UnsafeMutablePointer<CGPoint>) {
        targetContentOffset.pointee.y = alignedY(targetContentOffset.pointee.y)
    }

    /// Défilement vertical par lignes entières, la ligne focalisée toujours visible.
    private func alignedY(_ y: CGFloat) -> CGFloat {
        let stride = layout.rowHeight + layout.rowSpacing
        let visible = max(1, Int((collectionView.bounds.height - layout.timeHeaderHeight + layout.rowSpacing) / stride))
        let first = min(focusedRow, max(focusedRow - visible + 1, Int((y / stride).rounded())))
        return CGFloat(min(max(0, first), max(0, channels.count - visible))) * stride
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        fetchWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.requestVisibleEPG() }
        fetchWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }

    /// Ne demande le guide que pour les chaînes visibles (plus une marge).
    private func requestVisibleEPG() {
        guard isViewLoaded, !channels.isEmpty else { return }
        let stride = layout.rowHeight + layout.rowSpacing
        let first = max(0, Int((collectionView.contentOffset.y - layout.timeHeaderHeight) / stride) - 3)
        let last = min(channels.count - 1, first + Int(collectionView.bounds.height / stride) + 6)
        guard first <= last else { return }
        app.epg.ensureFresh(channels[first...last].map(\.id))
    }
}

/// Écran « Guide » : le direct de la chaîne sélectionnée en décor, la case sélectionnée en grand,
/// groupes de chaînes et raccourcis d'heure, puis la grille.
struct GuideScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(AppRouter.self) private var router
    @State private var selected: Selection?
    @State private var proxy = GuideProxy()
    @State private var focus: (programme: Programme?, channel: Channel)?
    @State private var pending: (choice: ProgrammeDetailView.Choice, selection: Selection)?

    private struct Selection: Identifiable {
        let programme: Programme
        let channel: Channel
        var id: String { "\(channel.id.rawValue)-\(programme.id)" }
    }

    /// Groupe affiché : celui choisi la dernière fois, sinon les favoris s'il y en a.
    private var context: ChannelListContext {
        router.guideContext ?? (app.preferences.favorites.isEmpty ? .all : .favorites)
    }

    var body: some View {
        let context = self.context
        let channels = app.channels(in: context)
        // Avant tout déplacement : dernière chaîne regardée si elle est dans ce groupe, sinon la première.
        let shown = focus?.channel ?? channels.first { $0.id == app.preferences.lastChannel } ?? channels.first
        ZStack(alignment: .top) {
            if let shown {
                LiveBackdrop(channel: shown, programme: focus?.programme, style: .guide, plays: app.settings.guidePreview)
            }
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 8) {
                    DegradedNotice()
                    if let shown {
                        let programme = focus == nil ? app.epg.nowNext(shown.id, at: Date()).now : focus?.programme
                        LiveHeadline(channel: shown, programme: programme, size: 74, width: 1200)
                        if let summary = programme?.summary {
                            Text(summary).font(Theme.Typeface.font(.medium, 26)).foregroundStyle(Theme.Palette.textSecondary)
                                .lineSpacing(4).lineLimit(2).frame(maxWidth: 1000, alignment: .leading)
                                .layoutPriority(-1)
                        }
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 246, maxHeight: 246, alignment: .topLeading)
                .clipped()
                .padding(.trailing, Theme.Metrics.safeHorizontal)
                HStack(spacing: 12) {
                    GuideGroupBar(app: app, selected: context) { group in
                        router.guideContext = group
                        focus = nil
                        proxy.controller?.setContext(group)
                    }
                    Group {
                        Button("Maintenant") { proxy.controller?.jump(to: Date()) }
                        Button("Ce soir") { proxy.controller?.jump(to: evening(inDays: 0)) }
                        Button("Demain soir") { proxy.controller?.jump(to: evening(inDays: 1)) }
                    }
                    .buttonStyle(ActionButtonStyle(compact: true))
                    .fixedSize()
                }
                .frame(height: 60)
                .padding(.trailing, Theme.Metrics.safeHorizontal)
                .focusSection()

                if channels.isEmpty {
                    StatusMessage(title: context == .favorites ? "Aucun favori" : "Aucune chaîne dans ce groupe",
                                  detail: context == .favorites ? "Maintenez OK sur une chaîne pour l’ajouter." : nil)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    GuideGrid(app: app, proxy: proxy, context: context, onFocus: { focus = ($0, $1) }) { programme, channel in
                        guard let programme, !programme.isAiring(at: Date()) else {
                            router.watch(channel.id, context: context, app: app)
                            return
                        }
                        selected = Selection(programme: programme, channel: channel)
                    }
                    // Frise et cinq lignes entières ; la grille va jusqu'au bord droit de l'écran.
                    .frame(height: 52 + 5 * 98 - 8)
                    .padding(.top, 20)
                    .focusSection()
                }
            }
            .padding(.top, 146)
            .padding(.leading, Theme.Metrics.safeHorizontal)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .fullScreenCover(item: $selected, onDismiss: {
            // Le lecteur ne s'ouvre qu'une fois la fiche refermée (voir ProgrammeDetailView).
            guard let pending else { return }
            self.pending = nil
            switch pending.choice {
            case .replay: router.watchArchive(pending.selection.programme, app: app)
            case .live: router.watch(pending.selection.channel.id, context: context, app: app)
            }
        }) { selection in
            ProgrammeDetailView(programme: selection.programme, channel: selection.channel) { pending = ($0, selection) }
        }
    }

    /// 20 h 30, ou maintenant si la soirée a déjà commencé.
    private func evening(inDays days: Int) -> Date {
        let calendar = Calendar.current
        let day = calendar.date(byAdding: .day, value: days, to: Date()) ?? Date()
        return max(Date(), calendar.date(bySettingHour: 20, minute: 30, second: 0, of: day) ?? day)
    }
}

/// Groupes de chaînes du guide : Favoris, Toutes, Récentes, puis les catégories visibles.
/// Un clic change le groupe ; le groupe affiché garde une surface.
private struct GuideGroupBar: View {
    let app: AppModel
    let selected: ChannelListContext
    let onSelect: (ChannelListContext) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 4) {
                    ForEach(groups, id: \.context) { group in
                        Button { onSelect(group.context) } label: {
                            ChoiceLabel(title: group.title, isCurrent: group.context == selected, size: 26).fixedSize()
                        }
                        .buttonStyle(RowButtonStyle(height: 60, horizontalPadding: 26, fillsWidth: false, isCapsule: true,
                                                    isCurrent: group.context == selected))
                        .id(group.context)
                    }
                }
            }
            .scrollIndicators(.hidden)
            // Hauteur fixe : une rangée paresseuse prendrait sinon la moitié de l'écran à la grille.
            .frame(height: 60)
            .onAppear { proxy.scrollTo(selected, anchor: .center) }
        }
    }

    private var groups: [(context: ChannelListContext, title: String)] {
        var result: [(context: ChannelListContext, title: String)] = []
        if !app.preferences.favorites.isEmpty { result.append((.favorites, "Favoris")) }
        result.append((.all, "Toutes"))
        if !app.preferences.recents.isEmpty { result.append((.recents, "Récentes")) }
        for category in app.library.visibleCategories(preferences: app.preferences) {
            result.append((.category(category.id), category.name))
        }
        return result
    }
}

@MainActor
final class GuideProxy {
    weak var controller: GuideViewController?
}

private struct GuideGrid: UIViewControllerRepresentable {
    let app: AppModel
    let proxy: GuideProxy
    let context: ChannelListContext
    let onFocus: (Programme?, Channel) -> Void
    let onSelect: (Programme?, Channel) -> Void

    func makeUIViewController(context: Context) -> GuideViewController {
        let controller = GuideViewController(app: app, onSelect: onSelect)
        controller.setContext(self.context)
        controller.onFocus = onFocus
        proxy.controller = controller
        return controller
    }

    func updateUIViewController(_ controller: GuideViewController, context: Context) {
        controller.setContext(self.context)
    }
}
