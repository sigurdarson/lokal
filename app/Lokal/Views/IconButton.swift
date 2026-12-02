import SwiftUI

/// A 24 pt icon button in the non-text gray that darkens and gets the hover wash on hover.
/// Optionally winds up (a quarter turn) on hover, like the kill control. Icons never scale.
struct IconButton: View {
    let symbol: String
    let title: String
    var windsUp = false
    /// Shows a checkmark in place of the symbol, for example right after copying.
    var confirmed = false
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            ConfirmableSymbol(symbol: symbol, confirmed: confirmed, size: 12)
                .foregroundStyle(hovering || confirmed ? Theme.textAAA : Theme.nontextAA)
                .rotationEffect(windsUp && hovering && !reduceMotion ? .degrees(90) : .zero)
                .frame(width: Theme.iconButtonSize, height: Theme.iconButtonSize)
                .background(
                    hovering ? Theme.surfaceHoverDecorative : Color.clear,
                    in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.4)
        .onHover { hovering = $0 }
        .animation(reduceMotion ? Theme.fast : Theme.springPop, value: hovering)
        .help(title)
        .accessibilityLabel(confirmed ? "\(title), done" : title)
    }
}

/// A symbol that crossfades to a checkmark and back. Both glyphs share one fixed frame, so the swap never
/// shifts its neighbours, and it does not depend on SF Symbols' replace effect, which can flash or skip.
struct ConfirmableSymbol: View {
    let symbol: String
    let confirmed: Bool
    let size: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .medium))
                .opacity(confirmed ? 0 : 1)
                .scaleEffect(confirmed && !reduceMotion ? 0.6 : 1)
                .blur(radius: confirmed && !reduceMotion ? 2 : 0)
            Image(systemName: "checkmark")
                .font(.system(size: size - 1, weight: .bold))
                .opacity(confirmed ? 1 : 0)
                .scaleEffect(confirmed || reduceMotion ? 1 : 0.6)
                .blur(radius: confirmed || reduceMotion ? 0 : 2)
        }
        .animation(reduceMotion ? Theme.fast : .spring(duration: 0.32, bounce: 0.3), value: confirmed)
    }
}
