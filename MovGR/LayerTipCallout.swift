import SwiftUI
import MovGRShared

/// One-time callout under the chips: says what the Consorcio is and where to switch it off.
struct LayerTipCallout: View {
    var onSettings: () -> Void
    var onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(BrandColor.ctagr)
                    .frame(width: 26, height: 26)
                    .overlay(Image(systemName: "bus.fill").font(.caption.weight(.bold)).foregroundStyle(.white))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ahora también ves el Consorcio")
                        .font(.subheadline.weight(.semibold))
                    Text("Son los autobuses interurbanos del área metropolitana. Si solo usas el bus urbano, toca el botón de capas (arriba, junto a compartir) para ocultarlo, o desactívalo en Ajustes.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(spacing: 8) {
                Button("Ir a Ajustes", action: onSettings)
                    .buttonStyle(.glassProminent)
                    .tint(BrandColor.ctagr)
                Button("Entendido", action: onDismiss)
                    .buttonStyle(.glass)
            }
            .controlSize(.small)
        }
        .padding(14)
        .glassEffect(.regular, in: .rect(cornerRadius: 20, style: .continuous))
        .frame(maxWidth: 360, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}
