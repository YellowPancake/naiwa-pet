import Foundation

struct PetState: Codable {
    static let stages = [
        (name: "奶蛋", asset: "egg", xp: 0),
        (name: "奶蝌蚪", asset: "tadpole", xp: 9),
        (name: "后腿奶蝌蚪", asset: "hindlegs", xp: 18),
        (name: "长尾小奶蛙", asset: "froglet", xp: 27),
        (name: "成年奶蛙", asset: "adult", xp: 36)
    ]
    private static let tick: TimeInterval = 30 * 60

    private(set) var xp = 0
    private(set) var fullness = 52
    private(set) var mood = 58
    private var lastSettlement: Date

    init(now: Date = Date()) {
        lastSettlement = now
    }

    var stage: Int {
        Self.stages.lastIndex(where: { xp >= $0.xp }) ?? 0
    }

    var stageName: String { Self.stages[stage].name }

    var nextXP: Int? {
        let next = stage + 1
        return next < Self.stages.count ? Self.stages[next].xp : nil
    }

    mutating func settle(at now: Date) {
        let elapsed = now.timeIntervalSince(lastSettlement)
        guard elapsed >= Self.tick else { return }

        // Carry partial ticks forward so frequent saves never postpone decay.
        let ticks = Int(min(100, floor(elapsed / Self.tick)))
        fullness = max(0, fullness - 2 * ticks)
        mood = max(0, mood - ticks)
        let remainder = elapsed.truncatingRemainder(dividingBy: Self.tick)
        lastSettlement = now.addingTimeInterval(-remainder)
    }

    mutating func interact(_ action: String, at now: Date) -> String {
        settle(at: now)
        let previousStage = stage
        let earned: Int
        let response: String
        switch action {
        case "feed":
            guard fullness < 90 else { return "肚子圆滚滚，先陪我玩吧！" }
            fullness = min(100, fullness + 22)
            mood = min(100, mood + 2)
            earned = 4
            response = "啊呜，小鱼一口吃掉！"
        case "play":
            guard fullness >= 16 else { return "想接球！先给我吃条小鱼吧。" }
            fullness -= 16
            mood = min(100, mood + 16)
            earned = 5
            response = "接住啦！再抛高一点！"
        case "pet":
            guard mood < 100 else { return "眯着眼，又往你手心蹭了蹭。" }
            mood = min(100, mood + 6)
            earned = 1
            response = "再摸一下嘛。"
        default:
            return "歪了歪脑袋。"
        }

        xp = min(Self.stages[Self.stages.count - 1].xp, xp + earned)
        if stage > previousStage {
            return "长大啦！现在是" + stageName
        }
        return response
    }
}
