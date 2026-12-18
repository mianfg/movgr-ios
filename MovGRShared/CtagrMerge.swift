import CoreLocation
import Foundation

// MARK: - Display helpers

extension LineaCtagr {
    /// Public-facing code: "0245" -> "245", "0117M" -> "117M".
    public var displayCode: String { Self.displayCode(for: id) }

    public static func displayCode(for id: String) -> String {
        let trimmed = id.drop(while: { $0 == "0" })
        return trimmed.isEmpty ? id : String(trimmed)
    }
}

// MARK: - Merged model

/// One scheduled departure of a service (from the Consorcio timetable).
public struct CtagrDeparture: Hashable, Sendable {
    public var hora: String
    public var minutos: Int

    public init(hora: String, minutos: Int) {
        self.hora = hora
        self.minutos = minutos
    }
}

/// What GPS tells us about a service at this stop.
public enum CtagrLiveState: Hashable, Sendable {
    /// A bus is on its way to this stop. `meters` is measured along the route.
    case approaching(meters: Double, etaMinutes: Int)
    /// A bus with fresh GPS is running on this line and direction, but we cannot place it relative to the stop.
    case onLine
}

/// One row in the arrivals list: a line in one direction, with timetable and (maybe) live data merged.
public struct CtagrService: Identifiable, Hashable, Sendable {
    public var id: String
    public var linea: LineaCtagr
    public var sentido: Int?
    public var destino: String?
    /// Scheduled departures not already explained by the live bus, soonest first.
    public var departures: [CtagrDeparture]
    public var live: CtagrLiveState?
    /// True when the Consorcio publishes no timetable for this service but a bus is running.
    public var liveOnly: Bool
    /// Scheduled time the live bus most likely corresponds to, if any.
    public var matchedDeparture: CtagrDeparture?

    public var isLive: Bool { live != nil }

    /// Minutes until the soonest thing worth showing (live ETA, else next scheduled departure).
    public var sortMinutes: Int {
        if case .approaching(_, let eta)? = live { return eta }
        if let first = matchedDeparture ?? departures.first { return first.minutos }
        return live == nil ? Int.max : Int.max - 1
    }

    public var title: String {
        if let destino, !destino.isEmpty { return destino }
        if let nombre = linea.nombre, !nombre.isEmpty { return nombre }
        return linea.displayCode
    }
}

// MARK: - Route geometry

public enum CtagrRouteProgress {
    public enum Relation: Equatable, Sendable {
        case approaching(meters: Double)
        case passed
        case unknown
    }

    static let stopTolerance: Double = 250
    static let vehicleTolerance: Double = 500
    /// Allow a little overshoot: the GPS often sits right at the stop.
    static let passedThreshold: Double = -60

    /// Position of `vehicle` relative to `stop` measured along `shape` (ordered in the direction of travel).
    public static func relation(
        vehicle: CLLocationCoordinate2D,
        stop: CLLocationCoordinate2D,
        shape: [CLLocationCoordinate2D]
    ) -> Relation {
        guard shape.count >= 2 else { return .unknown }
        let origin = shape[0]
        let projector = Projector(origin: origin)
        let points = shape.map(projector.xy)

        var cumulative: [Double] = [0]
        for index in 1..<points.count {
            cumulative.append(cumulative[index - 1] + hypot(points[index].x - points[index - 1].x, points[index].y - points[index - 1].y))
        }

        guard let stopHit = project(projector.xy(stop), onto: points, cumulative: cumulative),
              let vehicleHit = project(projector.xy(vehicle), onto: points, cumulative: cumulative),
              stopHit.lateral <= stopTolerance,
              vehicleHit.lateral <= vehicleTolerance
        else { return .unknown }

        let delta = stopHit.along - vehicleHit.along
        return delta >= passedThreshold ? .approaching(meters: max(delta, 0)) : .passed
    }

    private struct Hit {
        var along: Double
        var lateral: Double
    }

    private static func project(_ p: (x: Double, y: Double), onto points: [(x: Double, y: Double)], cumulative: [Double]) -> Hit? {
        var best: Hit?
        for index in 0..<(points.count - 1) {
            let a = points[index]
            let b = points[index + 1]
            let dx = b.x - a.x
            let dy = b.y - a.y
            let lengthSquared = dx * dx + dy * dy
            let t = lengthSquared == 0 ? 0 : max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / lengthSquared))
            let px = a.x + t * dx
            let py = a.y + t * dy
            let lateral = hypot(p.x - px, p.y - py)
            if best == nil || lateral < best!.lateral {
                best = Hit(along: cumulative[index] + t * sqrt(lengthSquared), lateral: lateral)
            }
        }
        return best
    }

    private struct Projector {
        var origin: CLLocationCoordinate2D

        func xy(_ c: CLLocationCoordinate2D) -> (x: Double, y: Double) {
            let x = (c.longitude - origin.longitude) * cos(origin.latitude * .pi / 180) * 111_320
            let y = (c.latitude - origin.latitude) * 110_540
            return (x, y)
        }
    }
}

// MARK: - Merger

public enum CtagrMerger {
    /// Average commercial speed used for the ETA estimate, in metres per minute (~20 km/h).
    static let metersPerMinute: Double = 333
    /// GPS older than this is ignored.
    public static let maxGPSAgeSeconds = 180
    /// A scheduled departure this close to the live ETA is considered the same service.
    static let matchWindowMinutes = 10

    public static func services(
        arrivals: LlegadasCtagr,
        shapes: [String: LineaCtagrDetail],
        now: Date = Date(),
        calendar: Calendar = madridCalendar
    ) -> [CtagrService] {
        let stopCoordinate = arrivals.parada.coordinate
        var order: [String] = []
        var byKey: [String: CtagrService] = [:]

        func key(_ line: String, _ sentido: Int?) -> String { "\(line)#\(sentido ?? 0)" }

        // 1. Timetable.
        for proximo in arrivals.proximos {
            let k = key(proximo.linea.id, proximo.sentido)
            if byKey[k] == nil {
                order.append(k)
                byKey[k] = CtagrService(
                    id: k,
                    linea: proximo.linea,
                    sentido: proximo.sentido,
                    destino: proximo.destino,
                    departures: [],
                    live: nil,
                    liveOnly: false,
                    matchedDeparture: nil
                )
            }
            byKey[k]?.departures.append(CtagrDeparture(hora: proximo.hora, minutos: proximo.minutos))
        }
        for k in order {
            byKey[k]?.departures.sort { $0.minutos < $1.minutos }
        }

        // 2. GPS.
        var liveByKey: [String: CtagrLiveState] = [:]
        var liveSeenAnyLine: [String: LineaCtagr] = [:]
        for vehicle in arrivals.vehiculos where isFresh(vehicle, now: now, calendar: calendar) {
            let k = key(vehicle.linea, vehicle.sentido)
            let relation = relation(of: vehicle, stop: stopCoordinate, shapes: shapes)
            let state: CtagrLiveState?
            switch relation {
            case .approaching(let meters):
                let eta = meters < 120 ? 0 : Int((meters / metersPerMinute).rounded(.up))
                state = .approaching(meters: meters, etaMinutes: eta)
            case .unknown:
                state = .onLine
            case .passed:
                state = nil
            }
            guard let state else { continue }
            liveByKey[k] = better(liveByKey[k], state)
            liveSeenAnyLine[k] = shapes[vehicle.linea].map { LineaCtagr(id: $0.id, nombre: $0.nombre, color: $0.color, textColor: $0.textColor) }
                ?? LineaCtagr(id: vehicle.linea)
        }

        // 3. Merge live into timetable rows, create live-only rows otherwise.
        for (k, state) in liveByKey {
            if var service = byKey[k] {
                service.live = state
                if case .approaching(_, let eta) = state {
                    if let match = service.departures.first(where: { abs($0.minutos - eta) <= matchWindowMinutes }) {
                        service.matchedDeparture = match
                        service.departures.removeAll { $0 == match }
                    }
                }
                byKey[k] = service
            } else {
                let parts = k.split(separator: "#")
                let lineID = String(parts[0])
                let sentido = Int(parts[1]).flatMap { $0 == 0 ? nil : $0 }
                let linea = liveSeenAnyLine[k] ?? LineaCtagr(id: lineID)
                order.append(k)
                byKey[k] = CtagrService(
                    id: k,
                    linea: linea,
                    sentido: sentido,
                    destino: nil,
                    departures: [],
                    live: state,
                    liveOnly: true,
                    matchedDeparture: nil
                )
            }
        }

        return order.compactMap { byKey[$0] }.sorted { lhs, rhs in
            if lhs.sortMinutes != rhs.sortMinutes { return lhs.sortMinutes < rhs.sortMinutes }
            return lhs.linea.displayCode.localizedStandardCompare(rhs.linea.displayCode) == .orderedAscending
        }
    }

    // MARK: Helpers

    /// Vehicles whose GPS fix is recent enough to trust (and to draw on the map).
    public static func freshVehicles(_ vehicles: [VehiculoCtagr], now: Date = Date()) -> [VehiculoCtagr] {
        vehicles.filter { isFresh($0, now: now, calendar: madridCalendar) }
    }

    static func relation(
        of vehicle: VehiculoCtagr,
        stop: CLLocationCoordinate2D?,
        shapes: [String: LineaCtagrDetail]
    ) -> CtagrRouteProgress.Relation {
        guard let stop, let lat = vehicle.lat, let lon = vehicle.lon,
              let shape = shapes[vehicle.linea]?.shapes.first(where: { $0.direction == vehicle.sentido })
        else { return .unknown }
        return CtagrRouteProgress.relation(
            vehicle: CLLocationCoordinate2D(latitude: lat, longitude: lon),
            stop: stop,
            shape: shape.points.map(\.coordinate)
        )
    }

    /// Prefer an approaching bus (closest one) over an "on line" hint.
    private static func better(_ current: CtagrLiveState?, _ candidate: CtagrLiveState) -> CtagrLiveState {
        guard let current else { return candidate }
        switch (current, candidate) {
        case (.approaching(let a, _), .approaching(let b, _)): return a <= b ? current : candidate
        case (.approaching, .onLine): return current
        case (.onLine, .approaching): return candidate
        default: return current
        }
    }

    public static let madridCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Madrid") ?? .current
        return calendar
    }()

    /// `visto` is "HH:mm:ss" (or "HH:mm") in Madrid time. Missing or unparsable means we cannot tell, so keep it.
    static func isFresh(_ vehicle: VehiculoCtagr, now: Date, calendar: Calendar) -> Bool {
        guard let age = ageSeconds(of: vehicle.visto, now: now, calendar: calendar) else { return true }
        return age <= maxGPSAgeSeconds
    }

    public static func ageSeconds(of visto: String?, now: Date, calendar: Calendar = madridCalendar) -> Int? {
        guard let visto else { return nil }
        let parts = visto.split(separator: ":").compactMap { Int($0) }
        guard parts.count >= 2 else { return nil }
        let seen = parts[0] * 3600 + parts[1] * 60 + (parts.count > 2 ? parts[2] : 0)
        let c = calendar.dateComponents([.hour, .minute, .second], from: now)
        let current = (c.hour ?? 0) * 3600 + (c.minute ?? 0) * 60 + (c.second ?? 0)
        var age = current - seen
        if age < 0 { age += 86_400 }
        // A "future" timestamp wraps to ~a day: treat as stale.
        return age
    }
}
