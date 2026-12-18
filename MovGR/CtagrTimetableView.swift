import SwiftUI
import MovGRShared

enum CtagrClock {
    static func minutesOfDay(_ date: Date) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Madrid") ?? .current
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }
}

/// All the services of a Consorcio stop in one list. Each line and direction is one card: on top, what matters
/// now (a live bus, or the next scheduled departure); below it, the whole day, with the departures that already
/// left struck through, an "Ahora" marker, and the next one in green.
struct CtagrServicesList: View {
    var stop: ParadaCtagr
    var services: [CtagrService]
    var preferred: String?
    var onSelectLine: (String) -> Void
    @State private var timetable: HorarioCtagr?

    var body: some View {
        TimelineView(.everyMinute) { context in
            let now = CtagrClock.minutesOfDay(context.date)
            VStack(alignment: .leading, spacing: 12) {
                if let timetable, !timetable.lineas.isEmpty { legend }
                ForEach(services) { service in
                    card(for: service, entry: entry(for: service), now: now)
                }
                ForEach(orphans) { entry in
                    CtagrTimetableCard(entry: entry, now: now)
                }
                footnote
            }
        }
        .task(id: stop.id) {
            timetable = nil
            timetable = try? await APIClient.shared.getCtagrTimetable(stop.id)
        }
    }

    private func entry(for service: CtagrService) -> HorarioLineaCtagr? {
        timetable?.lineas.first {
            $0.linea.id == service.linea.id && (service.sentido == nil || $0.sentido == service.sentido)
        }
    }

    /// Timetable entries with no upcoming service in the window (everything already left today).
    private var orphans: [HorarioLineaCtagr] {
        guard let timetable else { return [] }
        return timetable.lineas.filter { entry in
            !services.contains { $0.linea.id == entry.linea.id && ($0.sentido == nil || $0.sentido == entry.sentido) }
        }
    }

    private func card(for service: CtagrService, entry: HorarioLineaCtagr?, now: Int) -> some View {
        let isPreferred = preferred == service.linea.id
        let dimmed = preferred != nil && !isPreferred
        return VStack(alignment: .leading, spacing: 8) {
            Button {
                onSelectLine(service.linea.id)
            } label: {
                CtagrServiceRow(service: service, showLater: entry == nil)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(service.spokenSummary)
            .accessibilityHint(isPreferred ? "Deja de seguir esta línea" : "Sigue esta línea en la pantalla de bloqueo y en el mapa")
            if let entry {
                CtagrDayChips(entry: entry, now: now)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            if isPreferred {
                RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(BrandColor.ctagr.opacity(0.6), lineWidth: 1.5)
            }
        }
        .opacity(dimmed ? 0.4 : 1)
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

    private var footnote: some View {
        Text("Horarios oficiales del Consorcio, ajustados a esta parada; pueden variar por tráfico u obras. El GPS no está en todos los autobuses: sin GPS no significa sin servicio.")
            .font(.caption2)
            .foregroundStyle(.secondary)
    }
}

struct CtagrTimetableCard: View {
    var entry: HorarioLineaCtagr
    var now: Int

    private var left: Int { entry.horas.filter { CtagrDayChips.minutes($0) >= now }.count }

    private var summary: String {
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
            CtagrDayChips(entry: entry, now: now)
        }
        .padding(12)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// The departures of the day for one line and direction, as chips.
struct CtagrDayChips: View {
    var entry: HorarioLineaCtagr
    var now: Int

    private enum Slot: Hashable {
        case past(String)
        case now
        case next(String)
        case later(String)
    }

    static func minutes(_ hhmm: String) -> Int {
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

    var body: some View {
        CtagrFlowLayout(spacing: 6, lineSpacing: 6) {
            ForEach(slots, id: \.self) { slot in
                chip(slot)
            }
        }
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
