import SwiftUI

private enum OpeningScene: String {
    case professor = "01-professor", river = "02-river", family = "03-family"
    case legends = "04-legends", eggs = "05-egg-table"

    static let artwork = Dictionary(uniqueKeysWithValues: [professor, river, family, legends, eggs].compactMap { scene -> (OpeningScene, NSImage)? in
        guard let url = Bundle.main.url(forResource: scene.rawValue, withExtension: "jpg", subdirectory: "Opening"),
              let image = NSImage(contentsOf: url) else { return nil }
        return (scene, image)
    })
    var needsPortrait: Bool { self == .river || self == .family || self == .legends }
}

private let openingLines: [(OpeningScene, String)] = [
    (.professor, "欢迎来到奶蛙的世界！我是奶蛙博士。"),
    (.professor, "你想知道奶蛙长什么样？嗯……你现在就看着一只。"),
    (.river, "在水里，有奶蛙摇着尾巴游过荷叶。在岸上，有奶蛙追着一颗旧网球跑。"),
    (.river, "至于天上嘛……你收到过从天上寄来的明信片吗？"),
    (.family, "我小时候也是颗蛋。后来孵出了尾巴，长出了腿，才有了今天这副模样。"),
    (.family, "至于我那窝的兄弟姐妹……来，给你看张全家福。我家，就我长得最像蛙。"),
    (.legends, "不过，有一页图鉴，我到现在也没填完。"),
    (.legends, "有人说，它展开翅膀时，好几个脑袋会一起回头。还有人说，云散开的那天，有一只奶蛙朝天空张开了双手。"),
    (.legends, "要是哪天你见到了……记得给我寄张明信片。"),
    (.eggs, "好啦，博士的话说完了。现在，听听这三颗蛋怎么说。请选择你的奶蛋，开启奶蛙的奇妙冒险吧！")
]

struct OpeningView: View {
    let legacyPet: Bool
    let adopted: Bool
    let choose: (Nature) -> Void
    let finish: () -> Void
    @ViewState private var line = 0

    private static let professor = Bundle.main.url(forResource: "professor", withExtension: "png").flatMap(NSImage.init(contentsOf:))
    private var scene: OpeningScene { legacyPet || adopted ? .eggs : openingLines[line].0 }
    private var speech: String {
        if adopted { return "嗯，它也选了你。" }
        if legacyPet { return "你的奶蛙已经长大啦。来，给它选个性格吧。" }
        return openingLines[line].1
    }
    private var canAdvance: Bool { adopted || scene != .eggs }

    var body: some View {
        GeometryReader { area in
            let scale = min(area.size.width / 560, area.size.height / 420)
            ZStack(alignment: .bottom) {
                if let painting = OpeningScene.artwork[scene] {
                    Image(nsImage: painting).resizable().interpolation(.high).scaledToFit()
                        .accessibilityHidden(true)
                }
                if scene == .eggs && !adopted {
                    EggPicker(scale: scale, choose: choose).padding(.bottom, 83 * scale)
                }
                if canAdvance {
                    Button {
                        if adopted { finish() } else { line += 1 }
                    } label: {
                        dialogue(scale: scale)
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityLabel("奶蛙博士：" + speech)
                    .accessibilityHint(adopted ? "开始冒险" : "继续对话")
                } else {
                    dialogue(scale: scale)
                }
            }
            .frame(width: 560 * scale, height: 420 * scale)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }.background(JournalPaper())
    }

    private func dialogue(scale s: CGFloat) -> some View {
        ZStack(alignment: .bottomLeading) {
            HStack(alignment: .bottom, spacing: 8 * s) {
                VStack(alignment: .leading, spacing: 3 * s) {
                    Text("奶蛙博士").font(.system(size: 10 * s, weight: .bold)).foregroundStyle(Color.sage)
                    Text(speech).font(.system(size: 13 * s, weight: .medium))
                        .foregroundStyle(Color.journalInk).lineSpacing(2 * s)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if canAdvance {
                    Image(systemName: "chevron.right").font(.system(size: 11 * s, weight: .bold))
                        .foregroundStyle(Color.sage).accessibilityHidden(true)
                }
            }
            .padding(.leading, (scene.needsPortrait ? 112 : 14) * s)
            .padding(.trailing, 14 * s).padding(.vertical, 7 * s)
            .frame(maxWidth: .infinity, minHeight: 62 * s, alignment: .leading)
            .background(Color(red: 1, green: 0.975, blue: 0.90).opacity(0.97), in: RoundedRectangle(cornerRadius: 8 * s))
            .overlay { RoundedRectangle(cornerRadius: 8 * s).strokeBorder(Color.sage.opacity(0.55), lineWidth: s) }
            if scene.needsPortrait, let art = Self.professor {
                Image(nsImage: art).resizable().scaledToFit().frame(width: 115 * s, height: 134 * s)
                    .frame(width: 104 * s, height: 90 * s, alignment: .top).clipped()
                    .padding(.leading, 4 * s).allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 9 * s).padding(.bottom, 7 * s)
        .contentShape(Rectangle())
    }
}
