import LokalCore
import SwiftUI

/// Watched ports that nothing is listening on, so a server that died is missed rather than just gone.
struct WatchedSectionView: View {
    @Environment(AppModel.self) private var model
    let ports: [WatchedPort]

    var body: some View {
        if !ports.isEmpty {
            Section {
                ForEach(ports) { watched in
                    row(watched)
                }
            } header: {
                HStack {
                    Text("Not running")
                    Spacer()
                }
                .font(Theme.label)
                .foregroundStyle(Theme.textAA)
                .padding(.horizontal, Theme.rowOuterInset + Theme.cardPadding)
                .padding(.top, 12)
                .padding(.bottom, 8)
                .accessibilityAddTraits(.isHeader)
            }
        }
    }

    private func row(_ watched: WatchedPort) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(watched.label)
                        .font(Theme.bodyMedium)
                        .foregroundStyle(Theme.textMutedAAA)
                        .lineLimit(1)
                    Image(systemName: "pin.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(Theme.nontextAA)
                        .help("Watched")
                }
                HStack(spacing: 0) {
                    Text(verbatim: String(watched.port))
                        .font(Theme.captionMono)
                        .foregroundStyle(Theme.textMutedAAA)
                    Text(verbatim: " · not running")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textAA)
                }
                .lineLimit(1)
            }
            Spacer(minLength: 8)
            IconButton(symbol: "pin.slash", title: "Stop watching port \(watched.port)") {
                model.unwatch(watched.port)
            }
        }
        .padding(.horizontal, Theme.cardPadding)
        .padding(.vertical, 7)
        .background {
            // A dashed outline reads as a placeholder: something belongs here but is not running.
            RoundedRectangle(cornerRadius: Theme.radiusMedium, style: .continuous)
                .strokeBorder(Theme.borderPlaceholderDecorative, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
        }
        .hoverWash(cornerRadius: Theme.radiusMedium)
        .padding(.horizontal, Theme.rowOuterInset)
        .padding(.vertical, 2)
        .transition(.opacity.combined(with: .scale(scale: 0.97)))
        .contextMenu {
            Button("Stop watching port \(String(watched.port))") { model.unwatch(watched.port) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(watched.label), port \(String(watched.port)), not running")
    }
}
