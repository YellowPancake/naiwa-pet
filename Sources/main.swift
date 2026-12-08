import AppKit
import SwiftUI
import UserNotifications

private let ink = NSColor(srgbRed: 0.09, green: 0.16, blue: 0.22, alpha: 1)

private func label(_ text: String, in box: NSRect, size: CGFloat, color: NSColor,
                   weight: NSFont.Weight = .medium) {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    paragraph.lineBreakMode = .byTruncatingTail
    (text as NSString).draw(in: box, withAttributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: color, .paragraphStyle: paragraph
    ])
}

final class Store {
    struct Snapshot: Codable {
        var pet: PetState
        var book: Journal?
        var x: Double
        var y: Double
    }
    let file: URL
    init(file: URL) { self.file = file }
    func read() throws -> Snapshot? {
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        return try JSONDecoder().decode(Snapshot.self, from: Data(contentsOf: file))
    }
    func write(_ pet: PetState, book: Journal, origin: CGPoint) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let snapshot = Snapshot(pet: pet, book: book, x: origin.x, y: origin.y)
        try JSONEncoder().encode(snapshot).write(to: file, options: .atomic)
    }
}

final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

final class PetView: NSView {
    private(set) var spriteBounds = NSRect.zero
    var state = PetState()
    var book = Journal()
    var toss: ((CGPoint)->Void)?
    var halt: (() -> Void)?
    var pendingTap: Timer?
    var sample = CGPoint.zero
    var sampleTime = 0.0
    var speed = CGPoint.zero
    var action = "idle"
    var actionStart = ProcessInfo.processInfo.systemUptime
    var activeUntil = 0.0
    var caption = ""
    var captionUntil = 0.0
    var tap: (() -> Void)?
    var drag: ((CGPoint) -> Void)?
    var drop: (() -> Void)?
    var controls: (() -> Void)?
    private var startMouse = CGPoint.zero
    private var startOrigin = CGPoint.zero
    private var moved = false
    override init(frame: NSRect) {
        super.init(frame: frame)
        toolTip = "点一下摸摸，右键打开菜单，拖动或双击抛出"
        setAccessibilityLabel("奶蛙桌宠")
    }
    required init?(coder: NSCoder) { fatalError() }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        let now = ProcessInfo.processInfo.systemUptime
        let reacting = now < activeUntil
        let unit = bounds.width / 246
        spriteBounds = FrogArt.draw(in: NSRect(x: 0, y: 0, width: bounds.width, height: bounds.height - 38 * unit),
                     stage: state.stage, skin: book.skin, time: reacting ? now - actionStart : now,
                     action: reacting ? action : (book.trip != nil ? "trip" : "idle"))
        if now < captionUntil {
            let bubbleUnit = unit / 2
            let font = NSFont.systemFont(ofSize: 14 * bubbleUnit, weight: .medium)
            let width = min((bounds.width - 6) / 2, (caption as NSString).size(withAttributes: [.font: font]).width + 22 * bubbleUnit)
            let box = NSRect(x: (bounds.width - width)/2, y: bounds.height - 31 * unit, width: width, height: 28 * bubbleUnit)
            NSColor.white.withAlphaComponent(0.96).setFill()
            NSBezierPath(roundedRect: box, xRadius: 14 * bubbleUnit, yRadius: 14 * bubbleUnit).fill()
            let tail = NSBezierPath()
            tail.move(to: CGPoint(x: box.midX-5*bubbleUnit,y: box.minY+1))
            tail.line(to: CGPoint(x: box.midX,y: box.minY-6*bubbleUnit))
            tail.line(to: CGPoint(x: box.midX+5*bubbleUnit,y: box.minY+1)); tail.close(); tail.fill()
            label(caption, in: box.insetBy(dx: 6*bubbleUnit, dy: 4*bubbleUnit), size: 14*bubbleUnit, color: ink)
        }
    }
    func speak(_ text: String, for seconds: Double = 4) {
        caption = text
        captionUntil = ProcessInfo.processInfo.systemUptime + seconds
        needsDisplay = true
    }
    override func mouseDown(with event: NSEvent) {
        startMouse = NSEvent.mouseLocation
        startOrigin = window?.frame.origin ?? .zero
        moved = false
        halt?(); sample = startMouse; sampleTime = event.timestamp; speed = .zero
        if event.clickCount > 1 { pendingTap?.invalidate() }
    }
    override func mouseDragged(with event: NSEvent) {
        let mouse = NSEvent.mouseLocation
        let dx = mouse.x - startMouse.x, dy = mouse.y - startMouse.y
        if hypot(dx, dy) > 3 { moved = true }
        if moved {
            let dt = max(0.008,event.timestamp-sampleTime)
            speed = CGPoint(x:(mouse.x-sample.x)/dt,y:(mouse.y-sample.y)/dt)
            sample = mouse; sampleTime = event.timestamp
        }
        if moved { drag?(CGPoint(x: startOrigin.x + dx, y: startOrigin.y + dy)) }
    }
    override func mouseUp(with event: NSEvent) {
        if moved {
            drop?()
            if event.timestamp-sampleTime < 0.14 && hypot(speed.x,speed.y)>240 { toss?(speed) }
        } else if event.clickCount == 2 {
            toss?(CGPoint(x:(window?.frame.midX ?? 0) > (window?.screen?.visibleFrame.midX ?? 0) ? -1100 : 1100,y:640))
        } else if event.clickCount == 1 {
            pendingTap?.invalidate()
            pendingTap = Timer.scheduledTimer(withTimeInterval:NSEvent.doubleClickInterval,repeats:false){[weak self] _ in self?.tap?() }
        }
    }
    override func rightMouseDown(with event: NSEvent) {
        controls?()
    }
}

final class Companion: NSObject, ObservableObject, NSApplicationDelegate {
    var size: NSSize {
        let stored = UserDefaults.standard.object(forKey: "frogScale") as? Double ?? 1
        let scale = min(1.6, max(0.6, stored))
        return NSSize(width: 246 * scale, height: 260 * scale)
    }
    let form = GuideForm()
    func applyAppearance() {
        guard let window else { return }
        window.setContentSize(size)
        window.level = (UserDefaults.standard.object(forKey: "frogOnTop") as? Bool ?? true) ? .floating : .normal
        move(to: window.frame.origin)
    }
    let store: Store
    @Published var pet = PetState()
    @Published var book = Journal()
    @Published var notice = ""
    @Published var thinking = false
    var lastMaintenance = Date()
    var guideLayout: GuideWindowLayout?
    var lastJournalWidth = GuideWindowLayout.journalSize.width
    var guide: NSWindow?
    var flight = CGPoint.zero
    let voice = Voice()
    var lastMessage = "给它一条小鱼，或一起玩一会儿。"
    var window: FloatingPanel!
    var petView: PetView!
    lazy var care = CarePanel { [weak self] action in
        guard let self else { return }
        self.dismissCare()
        switch action {
        case "guide": self.openGuide()
        case "chat": self.showPage("聊天")
        case "settings": self.showPage("设置")
        case "trip": if let b = Branch.all.randomElement() { self.travel(b) }
        default: self.interact(action)
        }
    }
    lazy var menuPanel: NSPanel = {
        let panel = FloatingPanel(contentRect: NSRect(origin: .zero, size: QuickMenu.size),
                                  styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentViewController = care
        return panel
    }()
    private var menuMonitors: [Any] = []
    var status: NSStatusItem!
    var animation: Timer?
    var clock: Timer?
    var hasSaveError = false
    init(file: URL) { store = Store(file: file); super.init() }
    func applicationDidFinishLaunching(_ notification: Notification) {
        var saved: Store.Snapshot?
        do {
            saved = try store.read()
        } catch {
            // Preserve unreadable data before creating the next save.
            do {
                let backup = store.file.deletingLastPathComponent().appendingPathComponent("save-\(UUID().uuidString).bak")
                try FileManager.default.moveItem(at: store.file, to: backup)
                lastMessage = "旧存档无法读取，已保留备份。"
            } catch {
                let alert = NSAlert(); alert.messageText = "存档无法读取"; alert.informativeText = error.localizedDescription
                alert.runModal(); NSApp.terminate(nil); return
            }
        }
        book = saved?.book ?? Journal()
        CharacterPack.loadBuiltIns()
        if !book.todos.isEmpty {
            let legacyIDs = book.todos.map { $0.id.uuidString }
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: legacyIDs)
        }
        pet = saved?.pet ?? PetState()
        pet.settle(at: Date())
        window = FloatingPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel],
                               backing: .buffered, defer: false)
        window.title = "奶蛙桌宠"
        window.isOpaque = false; window.backgroundColor = .clear; window.hasShadow = false
        window.level = .floating; window.hidesOnDeactivate = false; window.isReleasedWhenClosed = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        petView = PetView(frame: NSRect(origin: .zero, size: size))
        window.contentView = petView
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1000, height: 700)
        let origin = saved.map { CGPoint(x: $0.x, y: $0.y) } ?? CGPoint(x: screen.maxX - size.width - 28, y: screen.minY + 24)
        applyAppearance()
        move(to: origin)
        petView.toss = { [weak self] in self?.launch($0) }
        petView.halt = { [weak self] in self?.flight = .zero }
        petView.tap = { [weak self] in self?.dismissCare(); self?.interact("pet") }
        petView.drag = { [weak self] point in self?.move(to: point) }
        petView.drop = { [weak self] in self?.save() }
        petView.controls = { [weak self] in self?.toggleCare() }
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let url = Bundle.main.url(forResource: "MilkFrog", withExtension: "icns"),
           let logo = NSImage(contentsOf: url) {
            logo.size = NSSize(width: 22, height: 22)
            logo.isTemplate = false
            status.button?.image = logo
            status.button?.imagePosition = .imageOnly
        }
        status.button?.setAccessibilityLabel("奶蛙桌宠")
        status.button?.toolTip = "奶蛙桌宠"
        NotificationCenter.default.addObserver(self, selector: #selector(screenChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        if saved == nil { save() }
        sync()
        window.orderFrontRegardless()
        status.menu = makeMenu()
        petView.speak(pet.stage == 0 ? (book.nature ?? .silly).face : "我回来啦！", for: 8)
        let mainMenu = NSMenu()
        let edit = NSMenu(title:"编辑")
        for (title, action, key) in [("剪切","cut:","x"), ("复制","copy:","c"), ("粘贴","paste:","v"), ("全选","selectAll:","a")] {
            edit.addItem(withTitle:title,action:NSSelectorFromString(action),keyEquivalent:key)
        }
        mainMenu.addItem(withTitle:"编辑",action:nil,keyEquivalent:"").submenu = edit
        NSApp.mainMenu = mainMenu
        if book.nature == nil { openGuide() }
        tick()
        let timer = Timer(timeInterval: 1.0/20, repeats: true) { [weak self] _ in
            guard let self, self.window.isVisible else { return }
            self.stepFlight(); self.petView.needsDisplay = true
            if self.menuPanel.isVisible { self.positionCareMenu() }
        }
        RunLoop.main.add(timer, forMode: .common); animation = timer
        clock = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.tick()
        }
    }
    func move(to origin: CGPoint) {
        let desired = NSRect(origin: origin, size: size)
        let screen = NSScreen.screens.max { a, b in
            func area(_ s: NSScreen) -> CGFloat {
                let hit = s.visibleFrame.intersection(desired)
                return hit.isNull ? 0 : hit.width * hit.height
            }
            return area(a) < area(b)
        }
        guard let bounds = screen?.visibleFrame else { return }
        window.setFrameOrigin(CGPoint(x: min(max(origin.x, bounds.minX), bounds.maxX-size.width),
                                      y: min(max(origin.y, bounds.minY), bounds.maxY-size.height)))
    }
    @objc func screenChanged() { move(to: window.frame.origin) }
    func interact(_ action: String) {
        guard let nature = book.nature else { openGuide(); return }
        let now = Date()
        pet.settle(at: now)
        let oldStage = pet.stage
        let oldFullness = pet.fullness
        lastMessage = pet.interact(action, at: now)
        let evolved = oldStage != pet.stage
        let declined = (action == "feed" || action == "play") && pet.fullness == oldFullness
        if !declined && !evolved { lastMessage = nature.say(action) }
        if pet.stage == 0 { lastMessage = nature.face }
        petView.action = evolved ? "evolve" : (declined ? "idle" : action)
        petView.actionStart = ProcessInfo.processInfo.systemUptime
        petView.activeUntil = petView.actionStart + (evolved ? 3 : 1.6)
        petView.speak(evolved ? "长大啦！现在是" + pet.stageName : lastMessage)
        save(); sync()
    }
    func save() {
        do {
            try store.write(pet, book:book, origin: window.frame.origin)
            hasSaveError = false
        } catch {
            hasSaveError = true
            petView.speak("存档暂时写入失败")
        }
    }
    func sync() {
        petView.book = book
        petView.state = pet
        petView.needsDisplay = true
        status?.menu = makeMenu()
    }
    func positionCareMenu() {
        petView.displayIfNeeded()
        let sprite = petView.spriteBounds
        guard !sprite.isEmpty, let screen = window.screen?.visibleFrame else { return }
        let body = window.convertToScreen(petView.convert(sprite, to: nil))
        let size = menuPanel.frame.size
        let left = body.minX - size.width
        let x = left >= screen.minX ? left : body.maxX
        let y = body.midY - size.height / 2
        let origin = CGPoint(x: min(max(x.rounded(), screen.minX), screen.maxX - size.width),
                             y: min(max(y.rounded(), screen.minY), screen.maxY - size.height))
        if menuPanel.frame.origin != origin { menuPanel.setFrameOrigin(origin) }
    }

    func dismissCare() {
        menuMonitors.forEach(NSEvent.removeMonitor)
        menuMonitors.removeAll()
        if menuPanel.parent != nil { window.removeChildWindow(menuPanel) }
        menuPanel.orderOut(nil)
    }

    @objc func toggleCare() {
        if book.nature == nil { openGuide(); return }
        if menuPanel.isVisible { dismissCare(); return }
        window.orderFrontRegardless()
        pet.settle(at: Date()); sync()
        positionCareMenu()
        window.addChildWindow(menuPanel, ordered: .above)
        menuPanel.orderFrontRegardless()
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: clicks.union(.keyDown), handler: { [weak self] event in
            guard let self else { return event }
            if event.type == .keyDown {
                if event.keyCode == 53 { self.dismissCare(); return nil }
            } else if event.window !== self.menuPanel && event.window !== self.window {
                self.dismissCare()
            }
            return event
        }) { menuMonitors.append(monitor) }
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: clicks, handler: { [weak self] _ in
            self?.dismissCare()
        }) { menuMonitors.append(monitor) }
    }
    func makeMenu() -> NSMenu {
        let menu = NSMenu()
        let summary = "\(pet.stageName) · 成长 \(pet.xp) · 饱食 \(pet.fullness) · 心情 \(pet.mood)"
        menu.addItem(withTitle: summary, action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        for (title, sel) in [("奶蛙手册 · 图鉴与探险", #selector(openGuide)), ("照料奶蛙", #selector(toggleCare)), ("设置", #selector(openSettings)), ("喂小鱼", #selector(feed)), ("陪玩", #selector(play)),
                             (window.isVisible ? "暂时收起" : "显示奶蛙", #selector(toggleVisibility)),
                             ("退出奶蛙桌宠", #selector(quit))] {
            let item = menu.addItem(withTitle: title, action: sel, keyEquivalent: "")
            item.target = self
        }
        return menu
    }
    @objc func openSettings() { showPage("设置") }
    @objc func feed() { interact("feed") }
    @objc func play() { interact("play") }
    @objc func toggleVisibility() {
        if window.isVisible { dismissCare(); window.orderOut(nil) }
        else { window.orderFrontRegardless() }
        status.menu = makeMenu()
    }
    @objc func quit() { NSApp.terminate(nil) }
    func applicationWillTerminate(_ notification: Notification) {
        if window != nil { save() }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        window?.orderFrontRegardless()
        if window != nil { status.menu = makeMenu() }
        return true
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let storage = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    .appendingPathComponent("MilkFrog/save.json")
private let companion = Companion(file: storage)
app.delegate = companion
app.run()
