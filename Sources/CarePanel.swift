import AppKit
import SwiftUI

final class CarePanel: NSHostingController<QuickMenu> {
    init(onAction: @escaping (String) -> Void) {
        super.init(rootView: QuickMenu(perform: onAction))
        preferredContentSize = QuickMenu.size
    }
    @MainActor required dynamic init?(coder: NSCoder) { nil }
}

struct QuickMenu: View {
    static let size = NSSize(width: 64, height: 120)
    let perform: (String) -> Void
    @ViewState private var hover: String?
    private let items = [
        ("feed", "喂食"), ("play", "陪玩"),
        ("chat", "聊天"), ("trip", "探险"),
        ("guide", "手帐"), ("settings", "设置")
    ]
    var body: some View {
        VStack(spacing: 0) {
            ForEach(items, id: \.0) { item in
                Button {
                    perform(item.0)
                } label: {
                    HStack(spacing: 6) {
                        if let url = Bundle.main.url(forResource: "menu-" + item.0, withExtension: "png"),
                           let icon = NSImage(contentsOf: url) {
                            Image(nsImage: icon).resizable().scaledToFit().frame(width: 11.5, height: 11.5)
                        }
                        Text(item.1)
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(hover == item.0 ? Color.sage.opacity(0.24) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 3.5))
                    .contentShape(Rectangle())
                }.buttonStyle(.plain).onHover { inside in hover = inside ? item.0 : nil }
                .help(item.0 == "trip" ? "随机出发" : item.1)
                if item.0 != "settings" { Divider().padding(.horizontal, 5) }
            }
        }.padding(2).frame(width: Self.size.width, height: Self.size.height).font(.system(size: 8.5))
        .foregroundStyle(Color.black.opacity(0.84)).background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 7))
        .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(.black.opacity(0.13), lineWidth: 0.5) }
        .environment(\.colorScheme, .light)
    }
}
