import SwiftUI
import MovGRShared

/// Urban buses use a round mark, the Consorcio a rounded square (the same shapes as the pins and line badges),
/// so the networks can be told apart by shape and colour, not by reading.
struct UrbanMark: View {
    var size: CGFloat = 20

    var body: some View {
        Circle()
            .fill(Color(red: 0.24, green: 0.27, blue: 0.33))
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: "bus.fill")
                    .font(.system(size: size * 0.5, weight: .bold))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)
    }
}

/// Which bus networks the app shows, as a glass capsule in the sheet header. It shows the mark of each network
/// that is on (round = urban, square = Consorcio), so the state reads at a glance without any text.
struct BusNetworksMenu: View {
    @Bindable var settings: AppSettings

    var body: some View {
        Menu {
            Picker("Redes de bus", selection: $settings.busNetworks) {
                Label("Urbano y Consorcio", systemImage: "bus").tag(BusNetworks.both)
                Label("Solo urbano", systemImage: "bus").tag(BusNetworks.urban)
                Label("Solo Consorcio", systemImage: "bus.doubledecker").tag(BusNetworks.consorcio)
            }
            if settings.ctagrEnabled {
                Section("Consorcio en el mapa") {
                    Toggle("Dibujar recorrido de las líneas", isOn: $settings.ctagrLinesVisible)
                }
            }
        } label: {
            HStack(spacing: 5) {
                if settings.urbanBusEnabled { UrbanMark(size: 22) }
                if settings.ctagrEnabled { CtagrMark(size: 22) }
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 1)
            }
            .padding(.horizontal, 8)
            .frame(minHeight: 32)
            .contentShape(Capsule())
            .animation(.smooth(duration: 0.2), value: settings.busNetworks)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
        .accessibilityLabel("Redes de bus")
        .accessibilityValue(settings.busNetworks.title)
        .accessibilityHint("Elige entre bus urbano, Consorcio o ambos")
        .sensoryFeedback(.selection, trigger: settings.busNetworks)
    }
}

/// One-time question under the top bar: keep both networks or only the urban one.
struct LayerTipCallout: View {
    var onUrbanOnly: () -> Void
    var onKeepBoth: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(BrandColor.ctagr)
                    .frame(width: 26, height: 26)
                    .overlay(Image(systemName: "bus.fill").font(.caption.weight(.bold)).foregroundStyle(.white))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("¿Qué autobuses quieres ver?")
                        .font(.subheadline.weight(.semibold))
                    Text("Ves el bus urbano y el del Consorcio (interurbano). Puedes cambiarlo cuando quieras en el selector de la hoja inferior o en Ajustes.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(spacing: 8) {
                Button("Solo urbano", action: onUrbanOnly)
                    .buttonStyle(.glass)
                Button("Ver ambos", action: onKeepBoth)
                    .buttonStyle(.glassProminent)
                    .tint(BrandColor.ctagr)
            }
            .controlSize(.small)
        }
        .padding(14)
        .glassEffect(.regular, in: .rect(cornerRadius: 20, style: .continuous))
        .frame(maxWidth: 360, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}
