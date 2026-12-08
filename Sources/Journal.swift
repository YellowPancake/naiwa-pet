import Foundation

struct Branch: Identifiable {
  let id: String
  let name: String
  let place: String
  let souvenir: String
  let pieces: [String]
  let scene: String
  let symbol: String
  static let all = [
    Branch(
      id: "mouse", name: "奶鼠", place: "夜市后巷", souvenir: "打烊以后", pieces: ["缺角饼干", "圆纽扣", "细红绳"],
      scene: "小摊熄了灯，面粉里留下了一串小脚印。", symbol: "moon.stars.fill"),
    Branch(
      id: "chicken", name: "奶鸡", place: "晨光农场", souvenir: "第一声早安", pieces: ["金麦穗", "红羽毛", "小铃铛"],
      scene: "鸡冠露出篱笆尖时，太阳还在山后面。", symbol: "sunrise.fill"),
    Branch(
      id: "fish", name: "奶鱼", place: "荷塘浅湾", souvenir: "水底看天", pieces: ["荷叶露珠", "珍珠壳", "旧浮标"],
      scene: "一颗露珠滚过荷叶，落进了水面的另一片天。", symbol: "water.waves"),
    Branch(
      id: "dog", name: "奶狗", place: "河堤草坡", souvenir: "草坡上的球印", pieces: ["旧网球", "骨头吊牌", "格纹领巾"],
      scene: "黄昏的河堤上，全是追着网球跑的小爪印。", symbol: "tennisball.fill"),
    Branch(
      id: "rabbit", name: "奶兔", place: "月牙菜园", souvenir: "月下的耳朵", pieces: ["胡萝卜籽", "三叶草", "月白绒球"],
      scene: "两只长耳朵从菜畦里冒出来，斜的那只沾着草叶。", symbol: "leaf.fill"),
  ]
  static func find(_ id: String?) -> Self? { all.first { $0.id == id } }
}

enum Nature: String, Codable, CaseIterable {
  case gentle = "温和"
  case sharp = "毒舌"
  case silly = "沙雕"

  init(from decoder: Decoder) throws {
    let value = try decoder.singleValueContainer()
    let text = try value.decode(String.self)
    if text == "沙雕（经典）" {
      self = .silly
    } else if let nature = Self(rawValue: text) {
      self = nature
    } else {
      throw DecodingError.dataCorruptedError(in: value, debugDescription: "未知的奶蛙性格")
    }
  }

  var face: String {
    switch self {
    case .gentle: return "(｡•ᴗ•｡)"
    case .sharp: return "(¬_¬)"
    case .silly: return "ヽ(°〇°)ﾉ"
    }
  }
  func say(_ action: String) -> String {
    switch (self, action) {
    case (.gentle, "feed"): return "分你一半？我留了鱼尾巴。"
    case (.gentle, "play"): return "接住了！还想和你玩一次。"
    case (.gentle, "throw"): return "落稳啦，你接得真好。"
    case (.gentle, _): return "嗯，再坐一会儿吧。"
    case (.sharp, "feed"): return "厨艺很稳定，又是鱼。"
    case (.sharp, "play"): return "球接住了，你的准头也救回来了。"
    case (.sharp, "throw"): return "下次给降落也排个练？"
    case (.sharp, _): return "手感不错？记得交摸蛙税。"
    case (.silly, "feed"): return "小鱼已进入蛙形保险柜。"
    case (.silly, "play"): return "本蛙宣布，球被录取了！"
    case (.silly, "throw"): return "报告，天花板检查完毕！"
    case (.silly, _): return "叮！您拍了拍一颗蛙脑袋。"
    }
  }
}
struct Trip: Codable {
  let destination: String
  let due: Date
  var traveler: String?
  var pack: String?
}
struct Card: Codable, Identifiable {
  var id = UUID()
  let destination: String
  let date: Date
  let piece: String?
  var traveler: String?
  var pack: String?
  var rarity: Rarity?
}
struct ChatLine: Codable, Identifiable {
  var id = UUID()
  let role: String
  let text: String
}
struct FrogTask: Codable, Identifiable {
  var id = UUID()
  let text: String
  let date: Date
  var delivered = false
}

struct Journal: Codable {
  var nature: Nature?
  var skin: String?
  var unlocked = Set<String>()
  var pieces = Set<String>()
  var cards: [Card] = []
  var trip: Trip?
  var history: [ChatLine] = []
  var todos: [FrogTask] = []
  func canEquip(_ b: Branch, stage: Int) -> Bool {
    stage == PetState.stages.count - 1
      && (unlocked.contains(b.id) || b.pieces.allSatisfy(pieces.contains))
  }
  mutating func depart(_ b: Branch, pet: PetState, now: Date) -> Bool {
    guard nature != nil, pet.stage > 0, pet.fullness >= 80, trip == nil else {
      return false
    }
    trip = Trip(destination: b.id, due: now.addingTimeInterval(60), traveler: skin ?? PetState.stages[pet.stage].asset)
    return true
  }
  @discardableResult mutating func arrive(at now: Date) -> Card? {
    guard let t = trip, now >= t.due, let b = Branch.find(t.destination) else { return nil }
    let piece =
      Int.random(in: 0..<5) == 0 ? nil : b.pieces.filter { !pieces.contains($0) }.randomElement()
    if let piece { pieces.insert(piece) }
    let card = Card(destination: b.id, date: t.due, piece: piece, traveler: t.traveler, pack: t.pack, rarity: Rarity.draw())
    trip = nil
    cards.append(card)
    return card
  }
}

enum Rarity: String, Codable {
  case white, green, blue, purple, gold
  static func draw() -> Self {
    switch Int.random(in: 0..<100) {
    case 0..<42: return .white
    case 42..<70: return .green
    case 70..<88: return .blue
    case 88..<97: return .purple
    default: return .gold
    }
  }
}
