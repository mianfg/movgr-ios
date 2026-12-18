import SwiftUI
import MovGRShared

/// Arrivals for a Consorcio stop.
///
/// The Consorcio publishes a timetable (always available, but theoretical) and GPS positions (real, but only for
/// some buses). Each row merges both for one line and direction, and says plainly which one you are looking at:
/// a filled green capsule is a bus with GPS; an outlined time is the timetable.
struct CtagrArrivalsView: View {
    @Bindable var settings: AppSettings
    var selected: ParadaCtagr?
    var arrivals: LlegadasCtagr?
    var shapes: [String: LineaCtagrDetail] = [:]
    var isLoading: Bool
    var isOnline: Bool
    var onSearch: () -> Void = {}
    var onClear: () -> Void = {}
    var onSelectLine: (String) -> Void
    @Binding var mode: CtagrArrivalsMode

    private var services: [CtagrService] {
        guard let arrivals else { return [] }
        return CtagrMerger.services(arrivals: arrivals, shapes: shapes)
    }

    var body: some View {
        VStack(spacing: 10) {
            header
            listContent
        }
    }

    // MARK: Header

    var header: some View {
        VStack(spacing: 10) {
            // Falls back to two lines when the type size is large, instead of breaking words.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    CtagrMark()
                    title
                    Spacer(minLength: 8)
                    BusNetworksMenu(settings: settings)
                    CtagrLegendButton()
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        CtagrMark()
                        title
                        Spacer(minLength: 8)
                        CtagrLegendButton()
                    }
                    BusNetworksMenu(settings: settings)
                }
            }
            .padding(.top, 2)

            StopSearchBar(
                title: selected.map { [$0.nombre, $0.municipio].compactMap { $0 }.joined(separator: " · ") } ?? "Buscar parada del Consorcio...",
                isPlaceholder: selected == nil,
                stopCode: selected?.id,
                onTap: onSearch
            ) {
                CtagrMark(size: 16)
            } trailing: {
                if let selected {
                    Button {
                        settings.toggleFavorite(selected)
                    } label: {
                        Image(systemName: settings.isFavorite(selected) ? "star.fill" : "star")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(settings.isFavorite(selected) ? Color.yellow : Color.secondary)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(settings.isFavorite(selected) ? "Quitar de favoritos" : "Añadir a favoritos")
                    Button(action: onClear) {
                        Image(systemName: "xmark.circle.fill")
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Quitar parada")
                }
            }
        }
    }

    private var title: some View {
        Text("Consorcio")
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .fixedSize()
    }

    /// Tells at a glance whether anything on this stop has GPS right now.
    @ViewBuilder
    private var summary: some View {
        if selected != nil, arrivals != nil {
            let live = services.filter(\.isLive).count
            if live > 0 {
                HStack(spacing: 5) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                    Text(live == 1 ? "1 en ruta" : "\(live) en ruta")
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(BrandColor.ctagrAccent)
                .lineLimit(1)
                .fixedSize()
                .accessibilityElement(children: .combine)
            } else {
                HStack(spacing: 5) {
                    Image(systemName: "clock")
                    Text("Solo horario")
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .fixedSize()
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: List

    var listContent: some View {
        VStack(spacing: 10) {
            if selected != nil {
                Picker("Vista", selection: $mode) {
                    ForEach(CtagrArrivalsMode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            if mode == .next, selected != nil, arrivals != nil {
                summary
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            listBody
        }
    }

    @ViewBuilder
    private var listBody: some View {
        if selected == nil {
            VStack(spacing: 8) {
                CtagrMark(size: 28)
                Text("Selecciona una parada del Consorcio")
                    .font(.subheadline.weight(.semibold))
                Text("Verás el horario y, cuando hay GPS, los autobuses en ruta.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        } else if mode == .today, let selected {
            CtagrTimetableView(stop: selected)
        } else if isLoading && arrivals == nil {
            HStack {
                ProgressView()
                Text("Cargando horario...")
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
        } else if !isOnline && arrivals == nil {
            ContentUnavailableView(
                "Sin conexión",
                systemImage: "icloud.slash",
                description: Text("Se reintentará en unos segundos")
            )
        } else {
            let items = services
            if items.isEmpty {
                ContentUnavailableView(
                    "No hay servicios próximos",
                    systemImage: "clock",
                    description: Text("No hay horarios ni autobuses con GPS en esta parada ahora mismo.")
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            } else {
                let preferred = selected.flatMap { settings.preferredLine(for: $0) }
                LazyVStack(spacing: 0) {
                    ForEach(items) { service in
                        let isPreferred = preferred == service.linea.id
                        let dimmed = preferred != nil && !isPreferred
                        Button {
                            onSelectLine(service.linea.id)
                        } label: {
                            CtagrServiceRow(service: service)
                        }
                        .buttonStyle(.plain)
                        .opacity(dimmed ? 0.32 : 1)
                        .accessibilityLabel(service.spokenSummary)
                        .accessibilityHint(isPreferred ? "Deja de seguir esta línea" : "Sigue esta línea en la pantalla de bloqueo")
                        if service.id != items.last?.id {
                            Divider().padding(.leading, 70)
                        }
                    }
                }
                .padding(.top, 2)
                .animation(.smooth(duration: 0.35), value: items.map(\.sortMinutes))

                Text("Horarios teóricos del Consorcio. El GPS no está disponible en todos los autobuses: sin GPS no significa sin servicio.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
            }
        }
    }
}

// MARK: - Row

private struct CtagrServiceRow: View {
    var service: CtagrService
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    leading
                    trailing
                }
            } else {
                HStack(alignment: .center, spacing: 12) {
                    leading
                    Spacer(minLength: 8)
                    trailing
                }
            }
        }
        .padding(.vertical, 8)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
    }

    private var leading: some View {
        HStack(spacing: 12) {
            LineBadgeView(id: service.linea.id, size: 36, consorcio: true)
                .frame(width: 58, alignment: .leading)
            VStack(alignment: .leading, spacing: 3) {
                Text(service.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                statusLine
                if !service.laterDepartures.isEmpty {
                    Text("Luego \(service.laterDepartures.prefix(2).map(\.hora).joined(separator: " · "))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private var statusLine: some View {
        switch service.live {
        case .approaching(let meters, _):
            HStack(spacing: 4) {
                LiveGlyph(animated: !reduceMotion)
                Text("En ruta · a \(CtagrFormat.distance(meters))")
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(BrandColor.ctagrAccent)
        case .onLine:
            HStack(spacing: 4) {
                LiveGlyph(animated: !reduceMotion)
                Text(service.liveOnly ? "En ruta · sin horario" : "En ruta")
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(BrandColor.ctagrAccent)
        case nil:
            HStack(spacing: 4) {
                Image(systemName: "clock")
                Text("Horario")
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var trailing: some View {
        switch service.live {
        case .approaching(_, let eta):
            VStack(alignment: .trailing, spacing: 3) {
                CtagrLiveCapsule(text: "≈ \(CtagrFormat.minutes(eta))")
                if let matched = service.matchedDeparture {
                    Text("prog. \(matched.hora)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        case .onLine, nil:
            if let next = service.departures.first {
                VStack(alignment: .trailing, spacing: 3) {
                    CtagrScheduleCapsule(hora: next.hora)
                    Text("en \(CtagrFormat.minutes(next.minutos))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

// MARK: - Pieces

/// Filled = live (GPS). Always paired with text and a glyph, so it never depends on colour alone.
struct CtagrLiveCapsule: View {
    var text: String

    var body: some View {
        Text(text)
            .font(.subheadline.weight(.bold).monospacedDigit())
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(BrandColor.ctagr, in: Capsule())
            .fixedSize(horizontal: true, vertical: false)
            .accessibilityHidden(true)
    }
}

/// Outlined = timetable (theoretical).
struct CtagrScheduleCapsule: View {
    var hora: String

    var body: some View {
        Text(hora)
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .foregroundStyle(.primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .overlay { Capsule().strokeBorder(BrandColor.ctagrAccent.opacity(0.7), lineWidth: 1.5) }
            .fixedSize(horizontal: true, vertical: false)
            .accessibilityHidden(true)
    }
}

private struct LiveGlyph: View {
    var animated: Bool

    var body: some View {
        Image(systemName: "dot.radiowaves.left.and.right")
            .symbolEffect(.variableColor.iterative.reversing, isActive: animated)
    }
}

/// The Consorcio's mark: a rounded square with a bus, echoing its pins and line badges.
struct CtagrMark: View {
    var size: CGFloat = 20

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
            .fill(BrandColor.ctagr)
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: "bus.fill")
                    .font(.system(size: size * 0.55, weight: .bold))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)
    }
}

/// Owns the popover state itself, because the drawer renders this view's `header` on its own.
private struct CtagrLegendButton: View {
    @State private var show = false

    var body: some View {
        Button {
            show = true
        } label: {
            Image(systemName: "info.circle")
                .font(.body)
                .foregroundStyle(.secondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Cómo leer los tiempos")
        .popover(isPresented: $show) {
            CtagrLegend()
                .presentationCompactAdaptation(.popover)
        }
    }
}

private struct CtagrLegend: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Cómo leer los tiempos")
                .font(.headline)
            legendRow(
                sample: CtagrLiveCapsule(text: "≈ 5 min"),
                title: "En ruta (GPS)",
                text: "Un autobús con GPS se acerca. El tiempo es una estimación según la distancia que le falta por la ruta."
            )
            legendRow(
                sample: CtagrScheduleCapsule(hora: "11:21"),
                title: "Horario",
                text: "Hora teórica del Consorcio. Puede variar y no confirma que el autobús haya salido."
            )
            Text("Si una línea no tiene GPS, solo verás el horario. Eso no significa que no haya servicio.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(18)
        .frame(width: 320)
    }

    private func legendRow<Sample: View>(sample: Sample, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            sample.frame(width: 84, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(text).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}

enum CtagrFormat {
    static func minutes(_ value: Int) -> String {
        if value <= 0 { return "<1 min" }
        if value < 60 { return "\(value) min" }
        let hours = value / 60
        let rest = value % 60
        return rest == 0 ? "\(hours) h" : "\(hours) h \(rest) min"
    }

    static func distance(_ meters: Double) -> String {
        if meters < 100 { return "menos de 100 m" }
        if meters < 1000 { return "\(Int((meters / 50).rounded()) * 50) m" }
        return String(format: "%.1f km", locale: Locale(identifier: "es_ES"), meters / 1000)
    }
}

extension CtagrService {
    /// Timetable entries after the one already shown as the row's main time.
    var laterDepartures: [CtagrDeparture] {
        if case .approaching? = live { return departures }
        return Array(departures.dropFirst())
    }

    /// One sentence for VoiceOver: line, destination, live state and next times.
    var spokenSummary: String {
        var parts = ["Línea \(linea.displayCode)", title]
        switch live {
        case .approaching(let meters, let eta):
            parts.append("autobús en ruta a \(CtagrFormat.distance(meters)), llega en unos \(CtagrFormat.minutes(eta))")
        case .onLine:
            parts.append(liveOnly ? "autobús en ruta, sin horario" : "autobús en ruta")
        case nil:
            break
        }
        if let next = matchedDeparture ?? departures.first {
            parts.append("horario \(next.hora), en \(CtagrFormat.minutes(next.minutos))")
        }
        return parts.joined(separator: ". ")
    }
}
