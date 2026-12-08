import AppKit
import SwiftUI

enum GuideWindowLayout {
  case opening, journal, utility

  // The requested ratio describes the visible window, including its macOS title bar.
  static let journalSize = NSSize(width: 448, height: 252)
}

extension Companion: NSWindowDelegate {
  var showingOpening: Bool {
    form.page != "设置" && (book.nature == nil || form.openingFarewell)
  }
  func updateGuideLayout() {
    guard let w = guide else { return }
    let layout: GuideWindowLayout = showingOpening ? .opening : (form.page == "手帐" ? .journal : .utility)
    guard guideLayout != layout else { return }
    if guideLayout == .journal { lastJournalWidth = w.frame.width }
    w.resizeIncrements = NSSize(width: 1, height: 1)
    switch layout {
    case .opening:
      let canvas = NSSize(width: 560, height: 420)
      w.contentMinSize = NSSize(width: 448, height: 336)
      w.contentAspectRatio = canvas
      w.setContentSize(canvas)
    case .journal:
      let base = GuideWindowLayout.journalSize
      let ratio = base.width / base.height
      let screen = (w.screen ?? NSScreen.main)?.visibleFrame.size ?? base
      let width = max(base.width, min(lastJournalWidth, screen.width, screen.height * ratio))
      w.minSize = base
      w.aspectRatio = base
      var frame = w.frame
      let top = frame.maxY
      frame.size = NSSize(width: width, height: width / ratio)
      frame.origin.y = top - frame.height
      w.setFrame(frame, display: true)
    case .utility:
      w.contentMinSize = NSSize(width: 690, height: 480)
      w.setContentSize(NSSize(width: 900, height: 544))
    }
    guideLayout = layout
  }

  func windowWillClose(_ notification: Notification) {
    voice.stop()
    form.openingFarewell = false
  }

  @objc func openGuide() { showPage("手帐") }
  func showPage(_ page: String) {
    voice.stop()
    notice = ""
    if page == "设置" { form.openingFarewell = false }
    form.page = page

    if guide == nil {
      let view = FieldGuide(form: form, app: self, voice: voice)
      let w = NSWindow(contentViewController: NSHostingController(rootView: view))
      w.delegate = self
      w.title = "奶蛙手册"
      w.styleMask = [.titled, .closable, .resizable, .miniaturizable]
      w.titlebarAppearsTransparent = true
      w.backgroundColor = NSColor(red: 0.98, green: 0.96, blue: 0.90, alpha: 1)
      w.isReleasedWhenClosed = false
      guide = w
      updateGuideLayout()
      w.center()
    } else {
      updateGuideLayout()
    }
    guide?.backgroundColor = page == "手帐" ? NSColor(red: 0.98, green: 0.96, blue: 0.90, alpha: 1) : NSColor(red: 0.91, green: 0.94, blue: 0.95, alpha: 1)
    guide?.title = showingOpening ? "奶蛙的奇妙冒险" : page == "手帐" ? "奶蛙手帐" : "奶蛙" + page
    NSApp.activate(ignoringOtherApps: true)
    guide?.makeKeyAndOrderFront(nil)
  }
  func changed(_ message: String) {
    notice = message
    save()
    sync()
  }
  func choose(_ n: Nature) {
    guard book.nature == nil else { return }
    book.nature = n
    changed("性格已选好，可以开始照料了。")
    petView.speak(n.face)
  }
  func travel(_ b: Branch) {
    pet.settle(at: Date())
    if book.depart(b, pet: pet, now: Date()) {
      changed("已出发去" + b.place + "。")
      petView.speak("去" + b.place + "转一圈！")
    } else {
      let reason = book.trip != nil ? "已经在探险啦。" : (pet.stage == 0 ? "孵化后就能探险啦。" : "再喂点小鱼吧，饱食需要达到 80。")
      notice = reason
      petView.speak(pet.stage == 0 ? book.nature?.face ?? "(•ᴗ•)" : reason)


    }
  }
  func equip(_ b: Branch?) {
    if let b {
      guard book.canEquip(b, stage: pet.stage) else { return }
      book.unlocked.insert(b.id)
      book.skin = b.id
    } else {
      book.skin = nil
    }
    changed("当前形象：" + (b?.name ?? pet.stageName))
  }
  func tick() {
    let now = Date()
    if let card = book.arrive(at: now), let b = Branch.find(card.destination) {
      let msg = "收到《" + b.souvenir + "》" + (card.piece.map { "和" + $0 } ?? "")
      changed(msg)
      petView.speak(msg)
    }
    if now.timeIntervalSince(lastMaintenance) >= 60 {
      lastMaintenance = now
      pet.settle(at: now)
      save()
      sync()
    }
  }
  func launch(_ velocity: CGPoint) {
    guard let n = book.nature else { return }
    flight = CGPoint(x: max(-1450, min(1450, velocity.x)), y: max(-1100, min(1100, velocity.y)))
    petView.action = "throw"
    petView.actionStart = ProcessInfo.processInfo.systemUptime
    petView.activeUntil = petView.actionStart + 1.1
    petView.speak(pet.stage == 0 ? n.face : n.say("throw"))
  }
  func stepFlight() {
    guard flight != .zero else { return }
    let origin = window.frame.origin
    let target = CGPoint(x: origin.x + flight.x * 0.05, y: origin.y + flight.y * 0.05)
    move(to: target)
    flight.x *= abs(window.frame.minX - target.x) > 1 ? -0.55 : 0.87
    flight.y *= abs(window.frame.minY - target.y) > 1 ? -0.55 : 0.87
    if hypot(flight.x, flight.y) < 15 {
      flight = .zero
      save()
    }
  }
  func chat(_ input: String, endpoint: String, model: String, key: String) -> Bool {
    let line = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !line.isEmpty, !thinking, let nature = book.nature else { return false }
    if pet.stage == 0 {
      book.history.append(ChatLine(role: "user", text: line))
      book.history.append(ChatLine(role: "assistant", text: nature.face))
      petView.speak(nature.face)
      changed("")
      return true
    }
    guard !model.isEmpty, let base = URL(string: endpoint), let host = base.host,
      base.scheme == "https"
        || (base.scheme == "http" && ["localhost", "127.0.0.1", "[::1]"].contains(host))
    else {
      notice = "请先在 AI 连接设置填写服务地址和模型名称。"
      return false
    }
    if host == "api.deepseek.com", key.isEmpty {
      notice = "请在 AI 连接设置填写 DeepSeek API Key。"
      return false
    }
    let recent = book.cards.suffix(3).compactMap { card -> String? in
      guard let b = Branch.find(card.destination) else { return nil }
      return b.place + "《" + b.souvenir + "》" + (card.piece.map { "，带回" + $0 } ?? "")
    }.joined(separator: "、")
    let context =
      "你是桌宠奶蛙，用中文简短回复。性格为" + nature.rawValue + "，语气示例：" + nature.say("pet") + "。当前形象："
      + (Branch.find(book.skin)?.name ?? pet.stageName) + "。最近明信片："
      + (recent.isEmpty ? "尚无" : recent) + "。目前目的地："
      + (Branch.find(book.trip?.destination)?.place ?? "在家") + "。按这些事实回答。"
    var messages = [["role": "system", "content": context]]
    messages += book.history.suffix(16).map { ["role": $0.role, "content": $0.text] }
    messages.append(["role": "user", "content": line])
    var req = URLRequest(url: base.appendingPathComponent("chat/completions"), timeoutInterval: 45)
    req.httpMethod = "POST"
    req.setValue("application/json", forHTTPHeaderField: "Content-Type")
    if !key.isEmpty { req.setValue("Bearer " + key, forHTTPHeaderField: "Authorization") }
    req.httpBody = try? JSONSerialization.data(withJSONObject: [
      "model": model, "messages": messages, "stream": false,
    ])
    book.history.append(ChatLine(role: "user", text: line))
    thinking = true
    changed("")
    URLSession.shared.dataTask(with: req) { data, response, error in
      DispatchQueue.main.async {
        self.thinking = false
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard error == nil, (200..<300).contains(code), let data,
          let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
          let choices = json["choices"] as? [[String: Any]],
          let msg = choices.first?["message"] as? [String: Any],
          let reply = msg["content"] as? String, !reply.isEmpty
        else {
          self.notice =
            error?.localizedDescription ?? "模型服务返回错误（HTTP " + String(code) + "），请检查连接设置。"
          return
        }
        self.book.history.append(ChatLine(role: "assistant", text: reply))
        self.changed("")
        self.petView.speak(reply)
        if UserDefaults.standard.bool(forKey: "frogReadReplies") { self.voice.read(reply) }
      }
    }.resume()
    return true
  }
}
