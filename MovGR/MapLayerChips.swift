import SwiftUI
import MovGRShared

/// Two toggle chips over the map: which bus networks to show. One tap, state visible at a glance,
/// and the glyph of each chip is the same shape its pins use on the map (circle = urban, rounded square = Consorcio).
struct MapLayerChips: View {
    @Bindable var settings: AppSettings

    /// Urban lines carry their own colours, so the chip stays a neutral slate (white text on it passes AA).
    private static let urbanTint = Color(red: 0.24, green: 0.27, blue: 0.33)

    var body: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                chip(
                    title: "Urbano",
                    isOn: settings.urbanBusEnabled,
                    tint: Self.urbanTint,
                    glyph: { Circle().fill(Self.urbanTint).frame(width: 11, height: 11) }
                ) {
                    settings.toggleBusLayer(consorcio: false)
                }
                chip(
                    title: "Consorcio",
                    isOn: settings.ctagrEnabled,
                    tint: BrandColor.ctagr,
                    glyph: {
                        RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                            .fill(BrandColor.ctagr)
                            .frame(width: 11, height: 11)
                    }
                ) {
                    settings.toggleBusLayer(consorcio: true)
                }
                Spacer(minLength: 0)
            }
        }
        .animation(.smooth(duration: 0.25), value: settings.urbanBusEnabled)
        .animation(.smooth(duration: 0.25), value: settings.ctagrEnabled)
        .sensoryFeedback(.selection, trigger: settings.urbanBusEnabled)
        .sensoryFeedback(.selection, trigger: settings.ctagrEnabled)
    }

    private func chip<Glyph: View>(
        title: String,
        isOn: Bool,
        tint: Color,
        @ViewBuilder glyph: () -> Glyph,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                // On: a checkmark replaces the glyph, so the state is never carried by colour alone.
                if isOn {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .transition(.scale.combined(with: .opacity))
                } else {
                    glyph()
                        .transition(.scale.combined(with: .opacity))
                }
                Text(title)
                    .font(.footnote.weight(.semibold))
            }
            .foregroundStyle(isOn ? Color.white : Color.primary)
            .padding(.horizontal, 12)
            .frame(minHeight: 36)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(isOn ? .regular.tint(tint).interactive() : .regular.interactive(), in: .capsule)
        .frame(minHeight: 44)
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? "Visible" : "Oculto")
        .accessibilityHint("Muestra u oculta las paradas de \(title.lowercased()) en el mapa")
        .accessibilityAddTraits(.isToggle)
    }
}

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
                    Text("Son los autobuses interurbanos del área metropolitana. Si solo usas el bus urbano, toca Consorcio para ocultarlo, o desactívalo para siempre en Ajustes.")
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
