import Combine
import SwiftUI

enum DateFilter: String, CaseIterable, Hashable {
    case today, yesterday, lastWeek, lastMonth

    var label: String {
        switch self {
        case .today: String(localized: "Today")
        case .yesterday: String(localized: "Yesterday")
        case .lastWeek: String(localized: "Last week")
        case .lastMonth: String(localized: "Last month")
        }
    }

    func contains(_ date: Date, now: Date) -> Bool {
        let cal = Calendar.current
        switch self {
        case .today: return cal.isDate(date, inSameDayAs: now)
        case .yesterday:
            return cal.date(byAdding: .day, value: -1, to: now).map { cal.isDate(date, inSameDayAs: $0) } ?? false
        case .lastWeek: return date > now.addingTimeInterval(-7 * 86_400)
        case .lastMonth: return date > now.addingTimeInterval(-30 * 86_400)
        }
    }
}

/// A filter chip in the search bar.
enum SearchToken: Hashable, Identifiable {
    case kind(ClipKind)
    case app(String)
    case date(DateFilter)

    var id: String {
        switch self {
        case .kind(let k): "kind:\(k.rawValue)"
        case .app(let b): "app:\(b)"
        case .date(let d): "date:\(d.rawValue)"
        }
    }

    @MainActor var label: String {
        switch self {
        case .kind(let k): k.label
        case .app(let b): AppAppearance.name(for: b)
        case .date(let d): d.label
        }
    }
}

enum StripTab: Hashable {
    case history
    case pinboard(UUID)
}

enum EditorState: Hashable {
    case renameClip(UUID)
    case setKeyword(UUID)
    case editClip(UUID)
    case newText
    case newPinboard(pinning: Set<UUID>)
    case renamePinboard(UUID)
    /// Not an editor: shows the clip as a QR code. It shares the overlay, so Esc and clicking away close it.
    case showQR(UUID)
}

enum StripAction {
    case paste(plain: Bool)
    case pasteTransformed(TextTransform)
    case pasteMerged(MergeSeparator)
    case smart(SmartAction)
    case copyColor(ColorCode)
    case copy, copyImageText, showQR, openSource, pasteStack, quickLook, open, reveal, delete, edit, rename, setKeyword,
        undo
    case pin(UUID)
    case newPinboard
}

/// State for the strip: search, filters, tab, and selection.
@MainActor
final class StripModel: ObservableObject {
    @Published var query = "" {
        didSet {
            guard query != oldValue else { return }
            suggestionIndex = nil
            // Typing a snippet keyword selects that snippet so Return pastes it.
            let q = query.trimmingCharacters(in: .whitespaces).lowercased()
            normalizeSelection(resetToFirst: !q.isEmpty && results.first?.keyword == q)
        }
    }
    @Published var tokens: [SearchToken] = [] { didSet { normalizeSelection() } }
    @Published var tab: StripTab = .history { didSet { normalizeSelection(resetToFirst: true) } }
    /// Selected clip ids in selection order. The last one is the cursor.
    @Published var selection: [UUID] = []
    @Published var showNumbers = false
    /// The card under the pointer, independent of keyboard selection.
    @Published var hovered: UUID?
    /// Smaller cards. Set from Settings each time the strip opens.
    @Published var compact = false
    @Published var position: StripPosition = .bottom
    @Published var suggestionIndex: Int?
    @Published var now = Date()
    @Published var focusRequest = 0
    @Published var editor: EditorState?
    @Published var targetAppName = "App"
    /// Bundle id of the app the strip will paste into.
    @Published var targetBundleID: String?
    /// Labs: put clips that suit the target app first. Set from Settings each time the strip opens.
    @Published var smartOrdering = false
    @Published var isCapturePaused = false

    let sharing = ShareController()
    let store: ClipStore
    var perform: (StripAction) -> Void = { _ in }

    private var anchor: UUID?
    private var cancellables = Set<AnyCancellable>()

    init(store: ClipStore) {
        self.store = store
        store.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }

    func prepareForShow(targetApp: String?) {
        now = Date()
        targetAppName = targetApp ?? "App"
        query = ""
        tokens = []
        editor = nil
        showNumbers = false
        normalizeSelection(resetToFirst: true)
        focusRequest += 1
    }

    // MARK: Results

    var hasSearch: Bool { !query.isEmpty || !tokens.isEmpty }

    var results: [Clip] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        let matches = store.clips.filter { clip in
            if case .pinboard(let id) = tab, !clip.pins.contains(id) { return false }
            for token in tokens {
                switch token {
                case .kind(let k): if clip.kind != k { return false }
                case .app(let b): if clip.sourceBundleID != b { return false }
                case .date(let d): if !d.contains(clip.date, now: now) { return false }
                }
            }
            return q.isEmpty || clip.searchableText.lowercased().contains(q)
        }
        if q.isEmpty, tokens.isEmpty, tab == .history, smartOrdering {
            return SmartOrdering.order(matches, app: targetBundleID)
        }
        // A snippet whose keyword is exactly the query goes first, so Return pastes it.
        guard !q.isEmpty, let i = matches.firstIndex(where: { $0.keyword == q }), i > 0 else { return matches }
        var ordered = matches
        ordered.insert(ordered.remove(at: i), at: 0)
        return ordered
    }

    var selectedClips: [Clip] {
        let byID = Dictionary(uniqueKeysWithValues: results.map { ($0.id, $0) })
        return selection.compactMap { byID[$0] }
    }

    /// Apps that clips came from, most recent first.
    var knownApps: [String] {
        var seen = Set<String>()
        return store.clips.compactMap(\.sourceBundleID).filter { seen.insert($0).inserted }
    }

    // MARK: Suggestions

    var suggestions: [SearchToken] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return [] }
        var out: [SearchToken] = ClipKind.allCases.filter { $0.label.lowercased().hasPrefix(q) }.map { .kind($0) }
        out += knownApps.filter { AppAppearance.name(for: $0).lowercased().hasPrefix(q) }.map { .app($0) }
        out += DateFilter.allCases.filter { filter in
            filter.label.lowercased().split(separator: " ").contains { $0.hasPrefix(q) }
                || filter.label.lowercased().hasPrefix(q)
        }.map { .date($0) }
        return Array(out.filter { !tokens.contains($0) }.prefix(6))
    }

    var highlightedSuggestion: SearchToken? {
        let s = suggestions
        guard let i = suggestionIndex, s.indices.contains(i) else { return nil }
        return s[i]
    }

    func moveSuggestion(_ delta: Int) {
        let count = suggestions.count
        guard count > 0 else { return }
        guard let i = suggestionIndex else {
            suggestionIndex = delta > 0 ? 0 : nil
            return
        }
        let next = i + delta
        suggestionIndex = next < 0 ? nil : min(next, count - 1)
    }

    func apply(_ token: SearchToken) {
        if !tokens.contains(token) { tokens.append(token) }
        query = ""
        suggestionIndex = nil
        focusRequest += 1
    }

    /// Esc with several cards selected goes back to one.
    func collapseSelection() {
        guard let last = selection.last else { return }
        selection = [last]
        anchor = last
    }

    func clearSearch() {
        query = ""
        tokens = []
    }

    // MARK: Selection

    func normalizeSelection(resetToFirst: Bool = false) {
        let ids = results.map(\.id)
        if resetToFirst || selection.isEmpty {
            selection = ids.first.map { [$0] } ?? []
            anchor = selection.first
            return
        }
        let valid = Set(ids)
        selection = selection.filter(valid.contains)
        if selection.isEmpty, let first = ids.first {
            selection = [first]
            anchor = first
        }
    }

    func ensureSelected(_ id: UUID) {
        if !selection.contains(id) { select(id) }
    }

    func select(_ id: UUID, extend: Bool = false, toggle: Bool = false) {
        if toggle {
            if let i = selection.firstIndex(of: id), selection.count > 1 {
                selection.remove(at: i)
            } else if !selection.contains(id) {
                selection.append(id)
            }
            anchor = id
            return
        }
        let ids = results.map(\.id)
        if extend, let a = anchor ?? selection.last, let ai = ids.firstIndex(of: a), let bi = ids.firstIndex(of: id) {
            selection = ai <= bi ? Array(ids[ai...bi]) : Array(ids[bi...ai].reversed())
            return
        }
        selection = [id]
        anchor = id
    }

    func move(_ delta: Int, extend: Bool) {
        let ids = results.map(\.id)
        guard !ids.isEmpty else { return }
        let current = selection.last.flatMap { ids.firstIndex(of: $0) }
        let next = current.map { min(max($0 + delta, 0), ids.count - 1) } ?? 0
        select(ids[next], extend: extend)
    }

    func selectEdge(first: Bool) {
        let ids = results.map(\.id)
        guard let id = first ? ids.first : ids.last else { return }
        select(id)
    }

    func selectAll() {
        selection = results.map(\.id)
    }

    // MARK: Tabs

    var tabs: [StripTab] { [.history] + store.pinboards.map { .pinboard($0.id) } }

    func switchTab(_ delta: Int) {
        let all = tabs
        guard let i = all.firstIndex(of: tab) else {
            tab = .history
            return
        }
        tab = all[(i + delta + all.count) % all.count]
    }

    // MARK: Editor

    func initialText(for state: EditorState) -> String {
        switch state {
        case .renameClip(let id): store.clip(id)?.customTitle ?? ""
        case .setKeyword(let id): store.clip(id)?.keyword ?? ""
        case .editClip(let id): store.clip(id)?.text ?? ""
        case .newText, .newPinboard, .showQR: ""
        case .renamePinboard(let id): store.pinboards.first { $0.id == id }?.name ?? ""
        }
    }

    func commitEditor(_ state: EditorState, text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch state {
        case .renameClip(let id):
            store.update(id) { $0.customTitle = trimmed.isEmpty ? nil : trimmed }
        case .setKeyword(let id):
            store.setKeyword(id, trimmed)
        case .editClip(let id):
            guard !trimmed.isEmpty else { break }
            store.update(id) {
                $0.text = text
                $0.rtf = nil
            }
        case .newText:
            guard !trimmed.isEmpty else { break }
            var clip = Clip(kind: .text)
            clip.text = text
            store.add(clip)
            tab = .history
            normalizeSelection(resetToFirst: true)
        case .newPinboard(let pinning):
            guard !trimmed.isEmpty else { break }
            let board = store.createPinboard(name: trimmed)
            if !pinning.isEmpty { store.togglePin(pinning, board: board.id) }
            clearSearch()
            tab = .pinboard(board.id)
        case .renamePinboard(let id):
            if !trimmed.isEmpty { store.renamePinboard(id, to: trimmed) }
        case .showQR:
            break
        }
        editor = nil
        focusRequest += 1
    }
}
