import CoreLocation
import Foundation

var failures = 0
func check(_ cond: @autoclosure () -> Bool, _ msg: String, line: Int = #line) {
    if cond() { print("ok   \(msg)") } else { print("FAIL \(msg) (line \(line))"); failures += 1 }
}

// A straight east-west route, ~0.001° lon ≈ 89 m at lat 37.18.
func shape(_ lons: [Double], lat: Double = 37.18) -> RouteShape {
    RouteShape(direction: 1, points: lons.map { ShapePoint(lat: lat, lon: $0) })
}
let lons = stride(from: -3.620, through: -3.580, by: 0.002).map { $0 } // ~3.5 km
let detail = LineaCtagrDetail(id: "0245", nombre: "Granada - Santa Fe", color: "FFFFFF", textColor: "15803d", shapes: [shape(lons)], vehiculos: [])
let shapes = ["0245": detail]

// "now" = 11:11:40 Madrid
var cal = CtagrMerger.madridCalendar
let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 11, minute: 11, second: 40))!

let stop = ParadaCtagr(id: "15375", nombre: "Catedral", municipio: nil, nucleo: nil, lat: 37.18, lon: -3.600, lineas: ["0245"])
func linea(_ id: String) -> LineaCtagr { LineaCtagr(id: id, nombre: nil, color: nil, textColor: nil) }

// 1) display code
check(LineaCtagr.displayCode(for: "0245") == "245", "displayCode strips zeros")
check(LineaCtagr.displayCode(for: "0117M") == "117M", "displayCode keeps suffix")
check(LineaCtagr.displayCode(for: "0") == "0", "displayCode keeps lone zero")

// 2) geometry: bus 1 km west of the stop -> approaching ~1 km; bus east of the stop -> passed
let west = CLLocationCoordinate2D(latitude: 37.18, longitude: -3.6112)
let east = CLLocationCoordinate2D(latitude: 37.18, longitude: -3.590)
let stopC = stop.coordinate!
let path = detail.shapes[0].points.map(\.coordinate)
if case .approaching(let m) = CtagrRouteProgress.relation(vehicle: west, stop: stopC, shape: path) {
    check(m > 900 && m < 1100, "approaching distance ≈ 1 km (\(Int(m)) m)")
} else { check(false, "west bus should be approaching") }
check(CtagrRouteProgress.relation(vehicle: east, stop: stopC, shape: path) == .passed, "east bus has passed")
let far = CLLocationCoordinate2D(latitude: 37.20, longitude: -3.6112)
check(CtagrRouteProgress.relation(vehicle: far, stop: stopC, shape: path) == .unknown, "far off-route -> unknown")
let offStop = CLLocationCoordinate2D(latitude: 37.19, longitude: -3.600)
check(CtagrRouteProgress.relation(vehicle: west, stop: offStop, shape: path) == .unknown, "stop off-route -> unknown")

// 3) Live only (the Catedral case: no timetable, two buses with GPS)
let liveOnly = LlegadasCtagr(parada: stop, proximos: [], vehiculos: [
    VehiculoCtagr(linea: "0245", sentido: 1, lat: 37.18, lon: -3.6112, visto: "11:11:36"),
    VehiculoCtagr(linea: "0245", sentido: 1, lat: 37.18, lon: -3.6200, visto: "11:11:27"),
])
var out = CtagrMerger.services(arrivals: liveOnly, shapes: shapes, now: now)
check(out.count == 1 && out[0].liveOnly, "live-only service is shown")
if case .approaching(let m, let eta)? = out[0].live { check(eta >= 3 && eta <= 4 && m > 900, "closest bus wins, ETA ≈ 3–4 min (\(eta))") } else { check(false, "live-only should be approaching") }

// 4) Same line, two destinations stay separate; live matches nearest departure
func prox(_ id: String, _ hora: String, _ min: Int, _ sentido: Int, _ dest: String) -> ProximoCtagr {
    ProximoCtagr(linea: linea(id), destino: dest, hora: hora, minutos: min, sentido: sentido, enRuta: false)
}
let two = LlegadasCtagr(parada: stop, proximos: [
    prox("0245", "11:21", 9, 1, "Santa Fe"), prox("0245", "11:52", 40, 1, "Santa Fe"),
    prox("0245", "11:30", 18, 2, "Granada"),
], vehiculos: [VehiculoCtagr(linea: "0245", sentido: 1, lat: 37.18, lon: -3.6112, visto: "11:11:30")])
out = CtagrMerger.services(arrivals: two, shapes: shapes, now: now)
check(out.count == 2, "two directions -> two rows")
let santaFe = out.first { $0.sentido == 1 }!
check(santaFe.isLive && santaFe.matchedDeparture?.hora == "11:21", "live bus matched to the 11:21 departure")
check(santaFe.departures.map(\.hora) == ["11:52"], "later departures exclude the matched one")
check(out.first { $0.sentido == 2 }!.live == nil, "other direction stays schedule-only")

// 5) Passed bus is not shown as live
let passed = LlegadasCtagr(parada: stop, proximos: [prox("0245", "11:21", 9, 1, "Santa Fe")],
    vehiculos: [VehiculoCtagr(linea: "0245", sentido: 1, lat: 37.18, lon: -3.590, visto: "11:11:30")])
out = CtagrMerger.services(arrivals: passed, shapes: shapes, now: now)
check(out.count == 1 && out[0].live == nil, "a bus that already passed is not 'live'")

// 6) Stale GPS (10 min old) is ignored; missing shape -> onLine
let stale = LlegadasCtagr(parada: stop, proximos: [prox("0245", "11:21", 9, 1, "Santa Fe")],
    vehiculos: [VehiculoCtagr(linea: "0245", sentido: 1, lat: 37.18, lon: -3.6112, visto: "11:01:00")])
out = CtagrMerger.services(arrivals: stale, shapes: shapes, now: now)
check(out[0].live == nil, "stale GPS ignored")
let noShape = CtagrMerger.services(arrivals: two, shapes: [:], now: now)
check(noShape.first { $0.sentido == 1 }!.live == .onLine, "no route shape -> 'on line' fallback, never a fake distance")

// 7) Ordering: live ETA competes with timetable minutes
check(out.count == 1, "sanity")
let sorted = CtagrMerger.services(arrivals: two, shapes: shapes, now: now)
check(sorted[0].sentido == 1, "soonest first")

// 8) Age parsing across midnight
let late = cal.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 0, minute: 0, second: 20))!
check(CtagrMerger.ageSeconds(of: "23:59:50", now: late) == 30, "age wraps over midnight")
check(CtagrMerger.ageSeconds(of: nil, now: now) == nil, "missing timestamp -> unknown")

print(failures == 0 ? "ALL PASSED" : "\(failures) FAILED")
exit(failures == 0 ? 0 : 1)
