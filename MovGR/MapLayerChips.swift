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
