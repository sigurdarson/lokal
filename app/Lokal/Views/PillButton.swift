import SwiftUI

/// A small labelled toggle for the details toolbar: sunken when off, inverse when on.
/// The symbol bounces when the state flips and the pill dips slightly while pressed.
struct PillButton: View {
    let symbol: String
    let title: String
    var isOn = false
    /// Shows a checkmark in place of the symbol, for example right after copying.
    var confirmed = false
    var help: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                ConfirmableSymbol(symbol: symbol, confirmed: confirmed, size: 10.5)
                    .symbolEffect(.bounce, value: isOn)
                Text(title)
                    .contentTransition(.interpolate)
                    .animation(Theme.fast, value: title)
            }
        }
        .buttonStyle(PillStyle(isOn: isOn))
        .help(help ?? title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private struct PillStyle: ButtonStyle {
        let isOn: Bool

        func makeBody(configuration: Configuration) -> some View {
            Styled(configuration: configuration, isOn: isOn)
        }

        private struct Styled: View {
            let configuration: Configuration
            let isOn: Bool
            @Environment(\.accessibilityReduceMotion) private var reduceMotion
            @State private var hovering = false

            var body: some View {
                configuration.label
                    .font(Theme.pill)
                    .foregroundStyle(isOn ? Theme.textOnInverseAAA : Theme.textAAA)
                    .padding(.horizontal, 9)
                    .frame(height: Theme.pillHeight)
                    .background(
                        isOn ? Theme.surfaceInverse : hovering ? Theme.surfaceSunken : Theme.surfaceWell,
                        in: Capsule()
                    )
                    .contentShape(Capsule())
                    .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
                    .onHover { hovering = $0 }
                    .animation(reduceMotion ? Theme.fast : Theme.springPop, value: configuration.isPressed)
                    .animation(Theme.fast, value: hovering)
                    .animation(reduceMotion ? Theme.fast : Theme.springPop, value: isOn)
            }
        }
    }
}
