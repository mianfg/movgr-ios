import Foundation
import SwiftUI
import MovGRShared

enum MapLayerFilter: String, CaseIterable, Identifiable {
    case all
    case bus
    case metro

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: "Todos"
        case .bus: "Bus"
        case .metro: "Metro"
        }
    }

    var showsBus: Bool { self != .metro }
    var showsMetro: Bool { self != .bus }

    func includes(_ kind: TransportKind) -> Bool {
        switch self {
        case .all: true
        case .bus: kind == .bus || kind == .ctagr
        case .metro: kind == .metro
        }
    }
}

enum SearchBrowseSection: String, Codable, CaseIterable, Identifiable, Hashable {
    case favorites
    case recents
    case nearby

    var id: String { rawValue }

    var title: String {
        switch self {
        case .favorites: "Favoritos"
        case .recents: "Recientes"
        case .nearby: "Cercanas"
        }
    }

    var subtitle: String {
        switch self {
        case .favorites: "Paradas y estaciones marcadas con estrella"
        case .recents: "Últimas paradas y estaciones consultadas"
        case .nearby: "Lo más cerca de ti, si hay ubicación"
        }
    }

    var symbolName: String {
        switch self {
        case .favorites: "star.fill"
        case .recents: "clock"
        case .nearby: "location.fill"
        }
    }

    static let defaultOrder: [SearchBrowseSection] = [.favorites, .recents, .nearby]
}

enum MapBaseStyle: String, CaseIterable, Identifiable {
    case standard
    case hybrid
    case satellite

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: "Estándar"
        case .hybrid: "Híbrido"
        case .satellite: "Satélite"
        }
    }

    var subtitle: String {
        switch self {
        case .standard: "Mapa de calles de Apple"
        case .hybrid: "Satélite con nombres de calles"
        case .satellite: "Solo imagen satélite"
        }
    }

    var symbol: String {
        switch self {
        case .standard: "map"
        case .hybrid: "square.2.layers.3d"
        case .satellite: "globe.americas.fill"
        }
    }
}

@Observable
@MainActor
final class AppSettings {
    private enum Keys {
        static let metroInverted = "movgr.metroInverted"
        static let metroDirection = "movgr.metroDirection"
        static let favoriteBusStops = "movgr.favoriteBusStops"
        static let favoriteMetroStops = "movgr.favoriteMetroStops"
        static let liveActivityEnabled = "movgr.liveActivityEnabled"
        static let mapStyle = "movgr.mapStyle"
        static let showTraffic = "movgr.showTraffic"
        static let mapFavoritesOnly = "movgr.mapFavoritesOnly"
        static let preferredBusLines = "movgr.preferredBusLines"
        static let preferredTransport = "movgr.preferredTransport"
        static let logoExpanded = "movgr.logoExpanded"
        static let recentStops = "movgr.recentStops"
        static let searchBrowseOrder = "movgr.searchBrowseOrder"
        static let collapsedSearchSections = "movgr.collapsedSearchSections"
        static let homeListOrder = "movgr.homeListOrder"
        static let mapLayers = "movgr.mapLayers"
        static let ctagrEnabled = "movgr.ctagrEnabled"
        static let urbanBusEnabled = "movgr.urbanBusEnabled"
        static let layerTipSeen = "movgr.layerTipSeen"
        static let ctagrLinesVisible = "movgr.ctagrLinesVisible"
        static let favoriteCtagrStops = "movgr.favoriteCtagrStops"
        static let preferredCtagrLines = "movgr.preferredCtagrLines"
    }

    var metroInverted: Bool {
        didSet { UserDefaults.standard.set(metroInverted, forKey: Keys.metroInverted) }
    }

    var metroDirection: DireccionMetro {
        didSet { UserDefaults.standard.set(metroDirection.rawValue, forKey: Keys.metroDirection) }
    }

    var favoriteBusStops: [ParadaBus] {
        didSet { saveBusFavorites() }
    }

    var favoriteMetroStops: [ParadaMetro] {
        didSet { saveMetroFavorites() }
    }

    var liveActivityEnabled: Bool {
        didSet {
            UserDefaults.standard.set(liveActivityEnabled, forKey: Keys.liveActivityEnabled)
            if !liveActivityEnabled {
                ArrivalActivityManager.shared.stopTracking()
            }
        }
    }

    var mapStyle: MapBaseStyle {
        didSet { UserDefaults.standard.set(mapStyle.rawValue, forKey: Keys.mapStyle) }
    }

    var showTraffic: Bool {
        didSet { UserDefaults.standard.set(showTraffic, forKey: Keys.showTraffic) }
    }

    var mapFavoritesOnly: Bool {
        didSet { UserDefaults.standard.set(mapFavoritesOnly, forKey: Keys.mapFavoritesOnly) }
    }

    var preferredBusLines: [String: String] {
        didSet { UserDefaults.standard.set(preferredBusLines, forKey: Keys.preferredBusLines) }
    }

    var preferredTransport: TransportKind {
        didSet { UserDefaults.standard.set(preferredTransport.rawValue, forKey: Keys.preferredTransport) }
    }

    var logoExpanded: Bool {
        didSet { UserDefaults.standard.set(logoExpanded, forKey: Keys.logoExpanded) }
    }

    var recentStops: [SelectedStop] {
        didSet { saveRecentStops() }
    }

    var searchBrowseOrder: [SearchBrowseSection] {
        didSet { saveSearchBrowseOrder() }
    }

    var collapsedSearchSections: Set<SearchBrowseSection> {
        didSet { saveCollapsedSearchSections() }
    }

    var mapLayers: MapLayerFilter {
        didSet { UserDefaults.standard.set(mapLayers.rawValue, forKey: Keys.mapLayers) }
    }

    var ctagrEnabled: Bool {
        didSet { UserDefaults.standard.set(ctagrEnabled, forKey: Keys.ctagrEnabled) }
    }

    /// Urban bus layer (map pins, lines, search). Consorcio and urban can each be switched off, never both.
    var urbanBusEnabled: Bool {
        didSet { UserDefaults.standard.set(urbanBusEnabled, forKey: Keys.urbanBusEnabled) }
    }

    /// The one-time callout explaining that the Consorcio can be switched off.
    var layerTipSeen: Bool {
        didSet { UserDefaults.standard.set(layerTipSeen, forKey: Keys.layerTipSeen) }
    }

    /// The three valid combinations of bus networks, never none: what the sheet menu and Settings edit.
    var busNetworks: BusNetworks {
        get {
            if urbanBusEnabled && ctagrEnabled { return .both }
            return ctagrEnabled ? .consorcio : .urban
        }
        set {
            urbanBusEnabled = newValue != .consorcio
            ctagrEnabled = newValue != .urban
        }
    }

    /// Draw the route of the selected Consorcio stop's lines on the map. Off = pins only.
    var ctagrLinesVisible: Bool {
        didSet { UserDefaults.standard.set(ctagrLinesVisible, forKey: Keys.ctagrLinesVisible) }
    }

    /// Single rule for "does this stop belong to a network the user has on".
    func isLayerVisible(_ stop: SelectedStop) -> Bool {
        switch stop.kind {
        case .bus: urbanBusEnabled
        case .ctagr: ctagrEnabled
        case .metro: true
        }
    }

    /// Flip a bus layer from the map chips, keeping at least one layer on so the map is never empty.
    func toggleBusLayer(consorcio: Bool) {
        if consorcio {
            if ctagrEnabled && !urbanBusEnabled { urbanBusEnabled = true }
            ctagrEnabled.toggle()
        } else {
            if urbanBusEnabled && !ctagrEnabled { ctagrEnabled = true }
            urbanBusEnabled.toggle()
        }
    }

    var favoriteCtagrStops: [ParadaCtagr] {
        didSet { saveCtagrFavorites() }
    }

    var preferredCtagrLines: [String: String] {
        didSet { UserDefaults.standard.set(preferredCtagrLines, forKey: Keys.preferredCtagrLines) }
    }

    var transportOrder: [TransportKind] {
        preferredTransport == .metro ? [.metro, .bus] : [.bus, .metro]
    }

    var favoriteStopIds: Set<Int> {
        Set(favoriteBusStops.map(\.id))
    }

    var favoriteMetroIds: Set<String> {
        Set(favoriteMetroStops.map(\.id))
    }

    var favoriteCtagrIds: Set<String> {
        Set(favoriteCtagrStops.map(\.id))
    }

    init() {
        metroInverted = UserDefaults.standard.bool(forKey: Keys.metroInverted)
        if let raw = UserDefaults.standard.string(forKey: Keys.metroDirection),
           let direction = DireccionMetro(rawValue: raw) {
            metroDirection = direction
        } else {
            metroDirection = .armilla
        }
        if let data = UserDefaults.standard.data(forKey: Keys.favoriteBusStops),
           let stops = try? JSONDecoder().decode([ParadaBus].self, from: data) {
            favoriteBusStops = stops
        } else {
            favoriteBusStops = []
        }
        if let data = UserDefaults.standard.data(forKey: Keys.favoriteMetroStops),
           let stops = try? JSONDecoder().decode([ParadaMetro].self, from: data) {
            favoriteMetroStops = stops
        } else {
            favoriteMetroStops = []
        }
        if let data = UserDefaults.standard.data(forKey: Keys.favoriteCtagrStops),
           let stops = try? JSONDecoder().decode([ParadaCtagr].self, from: data) {
            favoriteCtagrStops = stops
        } else {
            favoriteCtagrStops = []
        }
        // On by default: the Consorcio is a first-class network, with its own chip on the map.
        ctagrEnabled = UserDefaults.standard.object(forKey: Keys.ctagrEnabled) == nil
            ? true
            : UserDefaults.standard.bool(forKey: Keys.ctagrEnabled)
        urbanBusEnabled = UserDefaults.standard.object(forKey: Keys.urbanBusEnabled) == nil
            ? true
            : UserDefaults.standard.bool(forKey: Keys.urbanBusEnabled)
        layerTipSeen = UserDefaults.standard.bool(forKey: Keys.layerTipSeen)
        ctagrLinesVisible = UserDefaults.standard.object(forKey: Keys.ctagrLinesVisible) == nil
            ? true
            : UserDefaults.standard.bool(forKey: Keys.ctagrLinesVisible)
        preferredCtagrLines = UserDefaults.standard.dictionary(forKey: Keys.preferredCtagrLines) as? [String: String] ?? [:]
        if UserDefaults.standard.object(forKey: Keys.liveActivityEnabled) == nil {
            liveActivityEnabled = true
        } else {
            liveActivityEnabled = UserDefaults.standard.bool(forKey: Keys.liveActivityEnabled)
        }
        if let raw = UserDefaults.standard.string(forKey: Keys.mapStyle),
           let style = MapBaseStyle(rawValue: raw) {
            mapStyle = style
        } else {
            mapStyle = .standard
        }
        showTraffic = UserDefaults.standard.bool(forKey: Keys.showTraffic)
        mapFavoritesOnly = UserDefaults.standard.bool(forKey: Keys.mapFavoritesOnly)
        preferredBusLines = UserDefaults.standard.dictionary(forKey: Keys.preferredBusLines) as? [String: String] ?? [:]
        preferredTransport = Self.storedPreferredTransport()
        if UserDefaults.standard.object(forKey: Keys.logoExpanded) == nil {
            logoExpanded = true
        } else {
            logoExpanded = UserDefaults.standard.bool(forKey: Keys.logoExpanded)
        }
        if let data = UserDefaults.standard.data(forKey: Keys.recentStops),
           let stops = try? JSONDecoder().decode([SelectedStop].self, from: data) {
            recentStops = stops
        } else {
            recentStops = []
        }
        searchBrowseOrder = Self.loadSearchBrowseOrder()
        collapsedSearchSections = Self.loadCollapsedSearchSections()
        if let raw = UserDefaults.standard.string(forKey: Keys.mapLayers),
           let layers = MapLayerFilter(rawValue: raw) {
            mapLayers = layers
        } else {
            mapLayers = .all
        }
    }

    static func storedPreferredTransport() -> TransportKind {
        if let raw = UserDefaults.standard.string(forKey: Keys.preferredTransport),
           let kind = TransportKind(rawValue: raw),
           kind == .bus || kind == .metro {
            return kind
        }
        return .bus
    }

    static func storedLiveActivityEnabled() -> Bool {
        if UserDefaults.standard.object(forKey: Keys.liveActivityEnabled) == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: Keys.liveActivityEnabled)
    }

    static func storedMetroDirection() -> DireccionMetro {
        if let raw = UserDefaults.standard.string(forKey: Keys.metroDirection),
           let direction = DireccionMetro(rawValue: raw) {
            return direction
        }
        return .armilla
    }

    static func storedMetroInverted() -> Bool {
        UserDefaults.standard.bool(forKey: Keys.metroInverted)
    }

    static func storedPreferredLine(forBusStopId stopId: Int) -> String? {
        let lines = UserDefaults.standard.dictionary(forKey: Keys.preferredBusLines) as? [String: String] ?? [:]
        return lines["\(stopId)"]
    }

    static func storedPreferredLine(forCtagrStopId stopId: String) -> String? {
        let lines = UserDefaults.standard.dictionary(forKey: Keys.preferredCtagrLines) as? [String: String] ?? [:]
        return lines[stopId]
    }

    func preferredLine(for stop: ParadaBus) -> String? {
        preferredBusLines["\(stop.id)"]
    }

    func preferredLine(for stop: ParadaCtagr) -> String? {
        preferredCtagrLines[stop.id]
    }

    func togglePreferredLine(_ lineId: String, for stop: ParadaBus) {
        var next = preferredBusLines
        let key = "\(stop.id)"
        if next[key] == lineId {
            next.removeValue(forKey: key)
        } else {
            next[key] = lineId
        }
        preferredBusLines = next
        ArrivalActivityManager.shared.preferencesDidChange()
    }

    func togglePreferredLine(_ lineId: String, for stop: ParadaCtagr) {
        var next = preferredCtagrLines
        if next[stop.id] == lineId {
            next.removeValue(forKey: stop.id)
        } else {
            next[stop.id] = lineId
        }
        preferredCtagrLines = next
        ArrivalActivityManager.shared.preferencesDidChange()
    }

    func isFavorite(_ stop: ParadaBus) -> Bool {
        favoriteBusStops.contains { $0.id == stop.id }
    }

    func isFavorite(_ stop: ParadaMetro) -> Bool {
        favoriteMetroStops.contains { $0.id == stop.id }
    }

    func isFavorite(_ stop: ParadaCtagr) -> Bool {
        favoriteCtagrStops.contains { $0.id == stop.id }
    }

    func toggleFavorite(_ stop: ParadaBus) {
        if let index = favoriteBusStops.firstIndex(where: { $0.id == stop.id }) {
            favoriteBusStops.remove(at: index)
        } else {
            favoriteBusStops.append(stop)
        }
    }

    func toggleFavorite(_ stop: ParadaMetro) {
        if let index = favoriteMetroStops.firstIndex(where: { $0.id == stop.id }) {
            favoriteMetroStops.remove(at: index)
        } else {
            favoriteMetroStops.append(stop)
        }
    }

    func toggleFavorite(_ stop: ParadaCtagr) {
        if let index = favoriteCtagrStops.firstIndex(where: { $0.id == stop.id }) {
            favoriteCtagrStops.remove(at: index)
        } else {
            favoriteCtagrStops.append(stop)
        }
    }

    func recordRecent(_ stop: SelectedStop) {
        var next = recentStops.filter { $0.id != stop.id }
        next.insert(stop, at: 0)
        recentStops = Array(next.prefix(12))
    }

    private func saveRecentStops() {
        if let data = try? JSONEncoder().encode(recentStops) {
            UserDefaults.standard.set(data, forKey: Keys.recentStops)
        }
    }

    private func saveBusFavorites() {
        if let data = try? JSONEncoder().encode(favoriteBusStops) {
            UserDefaults.standard.set(data, forKey: Keys.favoriteBusStops)
        }
    }

    private func saveMetroFavorites() {
        if let data = try? JSONEncoder().encode(favoriteMetroStops) {
            UserDefaults.standard.set(data, forKey: Keys.favoriteMetroStops)
        }
    }

    private func saveCtagrFavorites() {
        if let data = try? JSONEncoder().encode(favoriteCtagrStops) {
            UserDefaults.standard.set(data, forKey: Keys.favoriteCtagrStops)
        }
    }

    func moveSearchBrowse(from source: IndexSet, to destination: Int) {
        var next = searchBrowseOrder
        next.move(fromOffsets: source, toOffset: destination)
        searchBrowseOrder = next
    }

    func isSearchSectionCollapsed(_ section: SearchBrowseSection) -> Bool {
        collapsedSearchSections.contains(section)
    }

    func toggleSearchSectionCollapsed(_ section: SearchBrowseSection) {
        var next = collapsedSearchSections
        if next.contains(section) {
            next.remove(section)
        } else {
            next.insert(section)
        }
        collapsedSearchSections = next
    }

    private func saveSearchBrowseOrder() {
        UserDefaults.standard.set(searchBrowseOrder.map(\.rawValue), forKey: Keys.searchBrowseOrder)
    }

    private func saveCollapsedSearchSections() {
        UserDefaults.standard.set(collapsedSearchSections.map(\.rawValue), forKey: Keys.collapsedSearchSections)
    }

    private static func loadSearchBrowseOrder() -> [SearchBrowseSection] {
        if let raw = UserDefaults.standard.array(forKey: Keys.searchBrowseOrder) as? [String] {
            let parsed = raw.compactMap(SearchBrowseSection.init(rawValue:))
            let missing = SearchBrowseSection.defaultOrder.filter { !parsed.contains($0) }
            if !parsed.isEmpty { return parsed + missing }
        }
        if UserDefaults.standard.string(forKey: Keys.homeListOrder) == HomeListOrderLegacy.nearbyFirst.rawValue {
            return [.nearby, .favorites, .recents]
        }
        return SearchBrowseSection.defaultOrder
    }

    private static func loadCollapsedSearchSections() -> Set<SearchBrowseSection> {
        let raw = UserDefaults.standard.array(forKey: Keys.collapsedSearchSections) as? [String] ?? []
        return Set(raw.compactMap(SearchBrowseSection.init(rawValue:)))
    }
}

private enum HomeListOrderLegacy: String {
    case recentsFirst
    case nearbyFirst
}


enum BusNetworks: String, CaseIterable, Identifiable {
    case both, urban, consorcio

    var id: String { rawValue }

    var title: String {
        switch self {
        case .both: "Urbano y Consorcio"
        case .urban: "Solo urbano"
        case .consorcio: "Solo Consorcio"
        }
    }

    /// Short form for the sheet header.
    var short: String {
        switch self {
        case .both: "Urbano + Consorcio"
        case .urban: "Urbano"
        case .consorcio: "Consorcio"
        }
    }
}
