import SwiftUI
import MovGRShared

enum CtagrArrivalsMode: String, CaseIterable, Identifiable {
    case next = "Próximos"
    case today = "Horario de hoy"
    var id: String { rawValue }
}

/// The whole day of a Consorcio stop, per line and direction.
///
/// Departures that already left are struck through and dim, the next one is a filled green pill, and a
/// "Ahora" marker sits between past and future, so the day reads left to right like a timeline.
struct CtagrTimetableView: View {
    var stop: ParadaCtagr
    @State private var timetable: HorarioCtagr?
    @State private var failed = false

    var body: some View {
        Group {
            if let timetable {
                if timetable.lineas.isEmpty {
                    ContentUnavailableView(
                        "Sin horario hoy",
                        systemImage: "calendar.badge.exclamationmark",
                        description: Text("El Consorcio no publica salidas de esta parada para hoy.")
                    )
                } else {
                    TimelineView(.everyMinute) { context in
                        content(timetable, now: Self.minutesOfDay(context.date))
                    }
                }
            } else if failed {
                ContentUnavailableView(
                    "No se pudo cargar el horario",
                    systemImage: "icloud.slash",
                    description: Text("Revisa la conexión e inténtalo de nuevo.")
                )
                .overlay(alignment: .bottom) {
                    Button("Reintentar") { Task { await load() } }
                        .buttonStyle(.glass)
                        .controlSize(.small)
                }
                .padding(.bottom, 24)
            } else {
                HStack {
                    ProgressView()
                    Text("Cargando horario...")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            }
        }
        .task(id: stop.id) {
            timetable = nil
            failed = false
            await load()
        }
    }

    private func load() async {
        failed = false
        do {
            timetable = try await APIClient.shared.getCtagrTimetable(stop.id)
        } catch {
            failed = true
        }
    }

    private func content(_ timetable: HorarioCtagr, now: Int) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            legend
            ForEach(timetable.lineas) { entry in
                CtagrTimetableCard(entry: entry, now: now)
            }
            Text("Horarios oficiales del Consorcio para hoy, ajustados a esta parada. Pueden variar por tráfico u obras.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private var legend: some View {
        HStack(spacing: 14) {
            legendItem("Ya pasó") {
                Text("08:15").strikethrough().foregroundStyle(.tertiary)
            }
            legendItem("Siguiente") {
                Text("08:45")
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .background(BrandColor.ctagr, in: Capsule())
            }
        }
        .font(.caption2.monospacedDigit())
        .accessibilityHidden(true)
    }

    private func legendItem<Sample: View>(_ label: String, @ViewBuilder sample: () -> Sample) -> some View {
        HStack(spacing: 5) {
            sample()
            Text(label).foregroundStyle(.secondary).font(.caption2)
        }
    }

    static func minutesOfDay(_ date: Date) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Madrid") ?? .current
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }
}

private struct CtagrTimetableCard: View {
    var entry: HorarioLineaCtagr
    var now: Int

    private enum Slot: Hashable {
        case past(String)
        case now
        case next(String)
        case later(String)
    }

    private static func minutes(_ hhmm: String) -> Int {
        let parts = hhmm.split(separator: ":").compactMap { Int($0) }
        return parts.count == 2 ? parts[0] * 60 + parts[1] : 0
    }

    private var slots: [Slot] {
        var result: [Slot] = []
        var nextAssigned = false
        var markedNow = false
        for hora in entry.horas {
            let isPast = Self.minutes(hora) < now
            if isPast {
                result.append(.past(hora))
            } else {
                if !markedNow {
                    result.append(.now)
                    markedNow = true
                }
                result.append(nextAssigned ? .later(hora) : .next(hora))
                nextAssigned = true
            }
        }
        if !markedNow { result.append(.now) }
        return result
    }

    private var pastCount: Int { entry.horas.filter { Self.minutes($0) < now }.count }

    private var summary: String {
        let left = entry.horas.count - pastCount
        if left == 0 { return "No quedan salidas hoy" }
        return left == 1 ? "Queda 1 salida" : "Quedan \(left) salidas"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                LineBadgeView(id: entry.linea.id, size: 32, consorcio: true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(entry.destino)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(2)
                    Text("\(summary) · \(entry.horas.count) hoy")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            CtagrFlowLayout(spacing: 6, lineSpacing: 6) {
                ForEach(slots, id: \.self) { slot in
                    chip(slot)
                }
            }
        }
        .padding(12)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func chip(_ slot: Slot) -> some View {
        switch slot {
        case .past(let hora):
            Text(hora)
                .font(.footnote.monospacedDigit())
                .strikethrough()
                .foregroundStyle(.tertiary)
                .padding(.horizontal, 8).padding(.vertical, 4)
                .accessibilityLabel("\(hora), ya pasó")
        case .now:
            HStack(spacing: 4) {
                Image(systemName: "arrowtriangle.right.fill").font(.system(size: 8))
                Text("Ahora")
            }
            .font(.caption2.weight(.bold))
            .foregroundStyle(BrandColor.ctagrAccent)
            .padding(.horizontal, 6).padding(.vertical, 4)
            .accessibilityLabel("Ahora")
        case .next(let hora):
            Text(hora)
                .font(.footnote.weight(.bold).monospacedDigit())
                .foregroundStyle(.white)
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(BrandColor.ctagr, in: Capsule())
                .accessibilityLabel("\(hora), siguiente salida")
        case .later(let hora):
            Text(hora)
                .font(.footnote.monospacedDigit())
                .padding(.horizontal, 8).padding(.vertical, 4)
                .overlay { Capsule().strokeBorder(Color.secondary.opacity(0.35), lineWidth: 1) }
                .accessibilityLabel(hora)
        }
    }
}

/// Wraps its children onto as many lines as needed.
struct CtagrFlowLayout: Layout {
    var spacing: CGFloat = 6
    var lineSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? 320, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let arranged = arrange(width: bounds.width, subviews: subviews)
        for (index, origin) in arranged.origins.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y), proposal: .unspecified)
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (size: CGSize, origins: [CGPoint]) {
        var origins: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return (CGSize(width: maxX, height: y + rowHeight), origins)
    }
}
