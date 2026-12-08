import AppKit
import SwiftUI

// The property-wrapper spelling also builds with the stand-alone macOS SDK.
typealias ViewState<Value> = SwiftUI.State<Value>

private struct JournalScaleKey: EnvironmentKey {
    static let defaultValue: CGFloat = 1
}

extension EnvironmentValues {
    var journalScale: CGFloat {
        get { self[JournalScaleKey.self] }
        set { self[JournalScaleKey.self] = newValue }
    }
}

extension Color {
    static let sage = Color(red: 0.34, green: 0.46, blue: 0.26)
    static let journalInk = Color(red: 0.15, green: 0.26, blue: 0.20)
}

enum AlbumArt {
    static let images = NSCache<NSString, NSImage>()
    static func image(_ key: String) -> NSImage? {
        if let cached = images.object(forKey: key as NSString) { return cached }
        guard let url = Bundle.main.url(forResource: key, withExtension: "jpg", subdirectory: "Journal"),
              let result = NSImage(contentsOf: url) else { return nil }
        images.setObject(result, forKey: key as NSString)
        return result
    }
}

struct PrintArt: View {
    let name: String
    init(_ name: String) { self.name = name }
    var body: some View {
        GeometryReader { geo in
            if let ns = AlbumArt.image(name) {
                Image(nsImage: ns).resizable().interpolation(.high).scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height).clipped()
            }
        }
    }
}

struct JournalPaper: View {
    var body: some View {
        ZStack {
            Color(red: 0.99, green: 0.96, blue: 0.89)
            if let ns = AlbumArt.image("paper") {
                Image(nsImage: ns).resizable(resizingMode: .tile).opacity(0.32)
            }
        }
    }
}

private struct Traveler: View {
    @Environment(\.journalScale) private var scale
    let image: CGImage?
    var hidden = false
    var body: some View {
        ZStack {
            if let image {
                Image(decorative: image, scale: 1).resizable()
                    .renderingMode(hidden ? .template : .original).interpolation(.high)
                    .scaledToFit().foregroundStyle(Color(white: 0.10))
            }
            if hidden { Text("?").font(.system(size: 24 * scale, weight: .bold, design: .rounded)).foregroundColor(.white) }
        }
    }
}

struct TravelBook: View {
    @Environment(\.journalScale) private var scale
    @ObservedObject var form: GuideForm
    @ObservedObject var app: Companion
    @ViewState private var enlargedCard: Card?
    private var branch: Branch { Branch.find(form.selected) ?? Branch.all[0] }
    private let outline = Color(red: 0.69, green: 0.62, blue: 0.44).opacity(0.55)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 1.5 * scale) {
                ForEach(["图鉴", "明信片"], id: \.self) { title in
                    Button {
                        form.tab = title
                        app.notice = ""
                    } label: {
                        Label(title, systemImage: title == "图鉴" ? "leaf" : "photo")
                            .font(.system(size: 10.5 * scale, weight: .bold)).padding(.horizontal, 11 * scale).frame(height: 18 * scale)
                            .background(form.tab == title ? Color(red: 0.90,green: 0.91,blue: 0.80) : Color(red: 0.96,green: 0.90,blue: 0.78),
                                        in: UnevenRoundedRectangle(topLeadingRadius: 6.5 * scale, topTrailingRadius: 6.5 * scale))
                    }.buttonStyle(.plain)
                }
                Spacer()
            }.padding(.leading, 7 * scale)
            VStack(spacing: 0) {
                if form.tab == "图鉴" { gallery } else { album }
                if !app.notice.isEmpty {
                    Text(app.notice).font(.system(size: 7.5 * scale)).foregroundStyle(.secondary).padding(2 * scale)
                }
            }.padding(4 * scale).background(JournalPaper())
                .overlay { RoundedRectangle(cornerRadius: 6 * scale).strokeBorder(outline) }
                .clipShape(RoundedRectangle(cornerRadius: 6 * scale))
                .shadow(color: .brown.opacity(0.16), radius: 1 * scale, y: 2 * scale)
        }.font(.system(size: 7 * scale)).controlSize(.mini).padding(4 * scale).background(JournalPaper()).foregroundStyle(Color.journalInk)
        .allowsHitTesting(enlargedCard == nil)
        .accessibilityHidden(enlargedCard != nil)
        .overlay {
            if let card = enlargedCard {
                GeometryReader { geo in
                    ZStack {
                        Button { enlargedCard = nil } label: {
                            Color.black.opacity(0.32).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityHidden(true)
                        VStack(alignment: .trailing, spacing: 4 * scale) {
                            Button { enlargedCard = nil } label: {
                                Label("返回收藏", systemImage: "xmark.circle")
                            }.buttonStyle(.plain).font(.system(size: 8 * scale, weight: .medium))
                                .keyboardShortcut(.cancelAction)
                            PostcardPrint(card: card, enlarged: true)
                        }
                        .frame(width: min(geo.size.width - 24 * scale, (geo.size.height - 49 * scale) * 1.75))
                        .padding(7 * scale).background(JournalPaper(), alignment: .center).clipShape(RoundedRectangle(cornerRadius: 5 * scale))
                        .shadow(color: .black.opacity(0.24), radius: 5 * scale, y: 2 * scale)
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }

    private var gallery: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    ForEach(Branch.all) { item in
                        Button {
                            form.selected = item.id
                            app.notice = ""
                        } label: {
                            HStack(spacing: 3 * scale) {
                                Group {
                                    if app.book.unlocked.contains(item.id) {
                                        if item.id == "dog" {
                                            PrintArt("stamp-dog")
                                        } else {
                                            Traveler(image: CharacterPack.pictures[item.id])
                                        }
                                    } else { PrintArt("seal-" + item.id) }
                                }.frame(width: min(geo.size.width * 0.072, 33 * scale), height: min(geo.size.width * 0.072, 33 * scale))
                                    .clipShape(Circle())
                                VStack(alignment: .leading, spacing: 2 * scale) {
                                    Text(item.name).font(.system(size: 11 * scale, weight: .bold))
                                    if app.book.skin == item.id {
                                        Text("使用中").font(.system(size: 7 * scale)).padding(.horizontal, 2.5 * scale)
                                            .background(Color.sage, in: Capsule()).foregroundStyle(.white)
                                    }
                                }.fixedSize()
                                Spacer(minLength: 0)
                            }.padding(2 * scale).frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(form.selected == item.id ? Color.sage.opacity(0.16) : .clear,
                                            in: RoundedRectangle(cornerRadius: 4.5 * scale)).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        if item.id != Branch.all.last?.id { Divider() }
                    }
                }.padding(1.5 * scale).frame(width: geo.size.width * 0.18)
                Divider()
                VStack(alignment: .leading, spacing: 4.5 * scale) {
                    HStack {
                        if app.book.unlocked.contains(branch.id) {
                            if branch.id == "dog" {
                                PrintArt("stamp-dog").frame(width: 24 * scale, height: 24 * scale)
                            } else {
                                Traveler(image: CharacterPack.pictures[branch.id]).frame(width: 22 * scale,height: 23 * scale)
                            }
                        }
                        Text(branch.name).font(.system(size: 17.5 * scale, weight: .bold))
                    }.frame(maxWidth: .infinity)
                    hero
                        .aspectRatio(16.0 / 9.0, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 3.5 * scale))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }.padding(4.5 * scale).frame(width: geo.size.width * 0.40)
                PrintArt("spine").frame(width: 4.5 * scale).accessibilityHidden(true)
                pieces.frame(maxWidth: .infinity)
            }
        }
    }

    @ViewBuilder private var hero: some View {
        let unlocked = app.book.unlocked.contains(branch.id)
        if branch.id == "dog" {
            PrintArt(unlocked ? "guide-dog" : "locked-dog")
        } else {
            GeometryReader { g in
                ZStack(alignment: .bottom) {
                    PrintArt("scene-" + branch.id)
                    Traveler(image: CharacterPack.pictures[branch.id], hidden: !unlocked)
                        .frame(width: g.size.width * 0.83, height: g.size.height * 0.70)
                        .padding(.bottom, g.size.height * 0.08)
                }.frame(maxWidth: .infinity)
            }
        }
    }

    private var pieces: some View {
        let b = branch
        let count = b.pieces.filter(app.book.pieces.contains).count
        let equipped = app.book.skin == b.id
        let unlocked = app.book.unlocked.contains(b.id)
        let ready = app.book.canEquip(b, stage: app.pet.stage)
        return VStack(spacing: 5 * scale) {
            HStack {
                Label("收集碎片", systemImage: "leaf").font(.system(size: 12 * scale, weight: .bold))
                Spacer(minLength: 2 * scale)
                Text("\(count)/\(b.pieces.count)").font(.system(size: 8 * scale, weight: .bold)).foregroundStyle(.brown)
            }
            GeometryReader { area in
                let gap = 3 * scale
                let width = min((area.size.width - gap) / 2, (area.size.height - gap) * 0.62)
                let height = width / 1.24
                VStack(spacing: gap) {
                    HStack(spacing: gap) {
                        specimen(b, 0).frame(width: width, height: height)
                        specimen(b, 1).frame(width: width, height: height)
                    }
                    specimen(b, 2).frame(width: width, height: height)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }.frame(maxHeight: 125 * scale)
            if let trip = app.book.trip {
                Text("正在" + (Branch.find(trip.destination)?.place ?? "") + "探险").font(.system(size: 7.5 * scale))
            } else if count == b.pieces.count && !ready && !unlocked {
                Text("成年后即可进化").font(.system(size: 7.5 * scale))
            }
            Button(equipped ? "已使用" : (unlocked ? "更换形象" : (ready ? "进化并更换形象" : "前往探险解锁"))) {
                if unlocked || ready { app.equip(b) } else { app.travel(b) }
            }.buttonStyle(BookAction()).disabled(equipped || (!ready && !unlocked && app.book.trip != nil))
            if app.book.skin != nil {
                Button("换回成年奶蛙") { app.equip(nil) }.buttonStyle(.link).font(.system(size: 7.5 * scale))
            }
        }.padding(4 * scale)
    }

    private func specimen(_ b: Branch, _ index: Int) -> some View {
        let found = app.book.pieces.contains(b.pieces[index])
        let name = "piece-"+b.id+"-"+String(index)
        return GeometryReader { area in
            let dog = b.id == "dog"
            ZStack(alignment: .bottom) {
                if let paper = AlbumArt.image(dog ? name : "specimen-paper") {
                    Image(nsImage: paper).resizable()
                }
                if !dog, let art = AlbumArt.image(name) {
                    Image(nsImage: art).resizable().scaledToFit()
                        .frame(width: area.size.width * 0.79, height: area.size.height * 0.68)
                        .blendMode(.multiply)
                        .padding(.bottom, area.size.height * 0.18)
                }
            }
            .frame(width: area.size.width, height: area.size.height)
            .saturation(found ? 1 : 0.22).opacity(found ? 1 : 0.47)
            .overlay(alignment: .bottom) {
                Text(b.pieces[index]).foregroundStyle(Color.journalInk.opacity(found ? 1 : 0.8)).font(.system(size: 8 * scale, weight: .semibold))
                    .lineLimit(1).padding(.bottom, area.size.height * 0.09)
            }
        }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(b.pieces[index] + (found ? "，已收集" : "，未收集"))
    }

    private var album: some View {
        let cards = app.book.cards.sorted { form.newest ? $0.date > $1.date : $0.date < $1.date }
        return VStack(spacing: 3 * scale) {
            HStack {
                filter("按获得时间", active: !form.byPlace) { form.byPlace = false }
                filter("按探险地点", active: form.byPlace) { form.byPlace = true }
                Spacer()
                Button(form.newest ? "最新在前 ↓" : "最早在前 ↑") { form.newest.toggle() }.buttonStyle(.plain).font(.system(size: 7.5 * scale))
            }.padding(4 * scale)
            Divider()
            if cards.isEmpty {
                Spacer()
                Image(systemName: "postage.stamp").font(.system(size: 24 * scale)).foregroundStyle(Color.sage)
                Text("第一张明信片，会从旅途中寄回来。").font(.system(size: 10 * scale))
                Button("随机出发") { if let b = Branch.all.randomElement() { app.travel(b) } }.buttonStyle(BookAction())
                Spacer()
            } else {
                ScrollView {
                    if form.byPlace {
                        ForEach(Branch.all) { b in
                            let group = cards.filter { $0.destination == b.id }
                            if !group.isEmpty {
                                HStack { DividerLine(); Text(b.place).font(.system(size: 9 * scale, weight: .bold)); DividerLine() }
                                cardGrid(group)
                            }
                        }
                    } else { cardGrid(cards) }
                }.padding(.horizontal, 3 * scale)
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    private func filter(_ name: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(name, action: action).buttonStyle(.plain).font(.system(size: 7.5 * scale, weight: .bold))
            .padding(.vertical, 2.5 * scale).padding(.horizontal, 5.5 * scale)
            .background(active ? Color.sage.opacity(0.22) : .clear, in: Capsule())
            .overlay { Capsule().strokeBorder(outline) }
    }
    private func cardGrid(_ cards: [Card]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(),spacing: 6 * scale),count: 3),spacing: 7 * scale) {
            ForEach(cards) { card in
                Button { enlargedCard = card } label: {
                    PostcardPrint(card: card).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityHint("放大明信片")
            }
        }.padding(.vertical, 3 * scale)
    }
}

private struct DividerLine: View {
    @Environment(\.journalScale) private var scale
    var body: some View { Rectangle().fill(Color.sage.opacity(0.3)).frame(height: 0.5 * scale) }
}

struct BookAction: ButtonStyle {
    @Environment(\.journalScale) private var scale
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 9 * scale, weight: .bold)).foregroundStyle(.white)
            .padding(.vertical, 3.5 * scale).padding(.horizontal, 12 * scale)
            .background(Color.sage.opacity(configuration.isPressed ? 0.78 : 1),in: Capsule())
            .opacity(enabled ? 1 : 0.68)
    }
}

struct PostcardPrint: View {
    @Environment(\.journalScale) private var scale
    let card: Card
    var enlarged = false
    private static let dateFormat: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier:"zh_CN"); f.dateFormat = "MM月dd日 HH:mm"; return f
    }()
    private var border: Color {
        switch card.rarity ?? .white {
        case .white: return .white
        case .green: return Color(red:0.66,green:0.75,blue:0.57)
        case .blue: return Color(red:0.65,green:0.77,blue:0.85)
        case .purple: return Color(red:0.76,green:0.66,blue:0.81)
        case .gold: return Color(red:0.83,green:0.72,blue:0.49)
        }
    }
    var body: some View {
        VStack(spacing: 2 * scale) {
            GeometryReader { geo in
                let illustration = "card-" + card.destination + "-" + (card.traveler ?? "")
                if card.pack == nil, AlbumArt.image(illustration) != nil {
                    PrintArt(illustration)
                } else {
                    ZStack(alignment: .bottom) {
                        PrintArt("scene-" + card.destination)
                        if let key = card.traveler {
                            Traveler(image: CharacterPack.historical(key, pack: card.pack))
                                .frame(width: geo.size.width * 0.52,height: geo.size.height * 0.72)
                                .padding(.bottom, geo.size.height * 0.07)
                        }
                    }.frame(maxWidth: .infinity)
                }
            }.aspectRatio(1.75,contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 1.5 * scale))
                .padding(1.5 * scale).overlay { RoundedRectangle(cornerRadius: 2 * scale).strokeBorder(border,lineWidth: 0.65 * scale) }
            HStack(spacing: 1 * scale) {
                Text(Branch.find(card.destination)?.place ?? card.destination)
                Spacer(minLength: 0)
                Text(Self.dateFormat.string(from: card.date))
            }.font(.system(size: (enlarged ? 9 : 7.5) * scale)).lineLimit(1).minimumScaleFactor(0.7)
        }.help(card.traveler == nil ? "早期明信片 · 未记录出发形象" : (card.piece.map { "带回碎片 · " + $0 } ?? "风景明信片"))
    }
}
