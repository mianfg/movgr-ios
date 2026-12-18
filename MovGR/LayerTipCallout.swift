import SwiftUI
import MovGRShared

/// Which bus networks the app shows. Lives in the header of the bottom sheet, in words: the current choice is
/// always readable ("Urbano + Consorcio") and there is no icon or dot to decode.
struct BusNetworksMenu: View {
    @Bindable var settings: AppSettings

    var body: some View {
        Menu {
            Picker("Redes de bus", selection: $settings.busNetworks) {
                ForEach(BusNetworks.allCases) { Text($0.title).tag($0) }
            }
            if settings.ctagrEnabled {
                Section("Consorcio en el mapa") {
                    Toggle("Dibujar recorrido de las líneas", isOn: $settings.ctagrLinesVisible)
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(settings.busNetworks.short)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .bold))
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
            .frame(minHeight: 28)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Redes de bus")
        .accessibilityValue(settings.busNetworks.title)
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
