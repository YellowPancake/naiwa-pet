import Security
import SwiftUI

enum FrogCredential {
    static func query(_ endpoint: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: (Bundle.main.bundleIdentifier ?? "local.penguinpocket.companion") + ".chat",
         kSecAttrAccount as String: endpoint]
    }
    static func read(_ endpoint: String) -> String {
        var q = query(endpoint); q[kSecReturnData as String] = true
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }
    static func write(_ secret: String, endpoint: String) throws {
        let q = query(endpoint)
        var status: OSStatus
        if secret.isEmpty {
            status = SecItemDelete(q as CFDictionary)
            if status == errSecItemNotFound { return }
        } else {
            let attributes = [kSecValueData as String: Data(secret.utf8)]
            status = SecItemUpdate(q as CFDictionary, attributes as CFDictionary)
            if status == errSecItemNotFound {
                status = SecItemAdd(q.merging(attributes) { _, new in new } as CFDictionary, nil)
            }
        }
        guard status == errSecSuccess else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
    }
}

struct FrogSettings: View {
    @ObservedObject var app: Companion

    @AppStorage("frogScale") private var scale = 1.0
    @AppStorage("frogOnTop") private var onTop = true
    @ViewState private var custom = false
    @ViewState private var endpoint = ""
    @ViewState private var model = ""
    @ViewState private var secret = ""
    @ViewState private var reveal = false
    @ViewState private var feedback = ""
    @ViewState private var testing = false
    @ViewState private var availableModels: [String] = []
    private let deepSeek = "https://api.deepseek.com/v1"
    private var address: String { endpoint.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "/"))) }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            heading("桌宠外观")
            HStack(spacing: 22) {
                ZStack {
                    RoundedRectangle(cornerRadius: 18).fill(LinearGradient(colors:[.sage.opacity(0.25), .sage.opacity(0.12)],startPoint:.topLeading,endPoint:.bottomTrailing))
                    if let cg = CharacterPack.pictures[app.book.skin ?? PetState.stages[app.pet.stage].asset] {
                        Image(decorative: cg, scale: 1).resizable().scaledToFit().padding(10)
                            .scaleEffect(0.58 + 0.33 * scale)
                    }
                }.frame(width: 145,height: 145).clipped()
                VStack(alignment: .leading,spacing: 9) {
                    Text("奶蛙大小").font(.headline)
                    HStack { Slider(value:$scale,in:0.6...1.6,step:0.05); Text("\(Int((scale*100).rounded()))%").monospacedDigit().frame(width: 55) }
                    HStack { Text("60%"); Spacer(); Text("160%") }.font(.caption).foregroundStyle(.secondary).padding(.trailing,65)
                    Toggle("窗口置顶",isOn:$onTop).toggleStyle(.switch)
                }
            }
            Divider()
            heading("AI 聊天")
            Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 8) {
                GridRow { Text("服务商"); Picker("",selection:$custom) { Text("DeepSeek").tag(false); Text("自定义兼容服务").tag(true) }.labelsHidden().frame(maxWidth: .infinity,alignment:.leading) }
                if custom { GridRow { Text("服务地址"); TextField("https://…/v1",text:$endpoint) } }
                GridRow {
                    Text("模型")
                    HStack {
                        TextField("选择或填写模型",text:$model)
                        if !availableModels.isEmpty {
                            Menu("选择") {
                                ForEach(availableModels,id: \.self) { id in Button(id) { model = id } }
                            }.fixedSize()
                        }
                    }
                }
                GridRow {
                    Text("API Key")
                    HStack {
                        if reveal { TextField("输入密钥",text:$secret) } else { SecureField("输入密钥",text:$secret) }
                        Button { reveal.toggle() } label: { Image(systemName:reveal ? "eye.slash" : "eye") }.buttonStyle(.plain).accessibilityLabel("切换密钥可见性")
                    }
                }
                GridRow { Color.clear.frame(width: 1,height: 1); Text("密钥保存在本机钥匙串").font(.caption).foregroundStyle(.secondary) }
            }.textFieldStyle(.roundedBorder)
            HStack {
                Button(testing ? "连接中…" : "测试连接") { test() }.disabled(testing)
                Text(feedback).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                Spacer()
                Button("完成") { commit() }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }
        }.font(.system(size: 16)).controlSize(.large).padding(.horizontal, 36).padding(.vertical, 18)
        .frame(maxWidth:780).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(LinearGradient(colors:[Color(red:0.93,green:0.95,blue:0.96),Color(red:0.86,green:0.91,blue:0.92)],startPoint:.topLeading,endPoint:.bottomTrailing))
        .onAppear {
            endpoint = UserDefaults.standard.string(forKey:"frogEndpoint") ?? deepSeek
            custom = address != deepSeek
            model = UserDefaults.standard.string(forKey:"frogModel") ?? ""
            secret = FrogCredential.read(address)
        }
        .onChange(of: custom) {
            if !custom { endpoint = deepSeek } else if endpoint == deepSeek { endpoint = "" }
        }.onChange(of: endpoint) { secret = FrogCredential.read(address); feedback = ""; availableModels = [] }
        .onChange(of: scale) { app.applyAppearance() }.onChange(of: onTop) { app.applyAppearance() }
    }
    private func heading(_ text: String) -> some View {
        Text(text).font(.title3.bold()).padding(.horizontal, 12).padding(.vertical, 3)
            .background(Color.sage.opacity(0.13),in: Capsule())
    }
    private func base() -> URL? {
        guard let url = URL(string:address), let host = url.host, url.user == nil, url.password == nil, url.query == nil, url.fragment == nil,
              url.scheme == "https" || (url.scheme == "http" && ["localhost","127.0.0.1","[::1]"].contains(host)) else { return nil }
        return url
    }
    private func commit() {
        guard base() != nil else { feedback = "请输入有效的服务地址。"; return }
        do { try FrogCredential.write(secret,endpoint:address) }
        catch { feedback = "密钥保存失败：" + error.localizedDescription; return }
        UserDefaults.standard.set(address,forKey:"frogEndpoint")
        UserDefaults.standard.set(model.trimmingCharacters(in:.whitespacesAndNewlines),forKey:"frogModel")
        app.guide?.close()
    }
    private func test() {
        guard let url = base() else { feedback = "请检查服务地址。"; return }
        let testedAddress = address
        var request = URLRequest(url:url.appendingPathComponent("models"),timeoutInterval:12)
        if !secret.isEmpty { request.setValue("Bearer " + secret,forHTTPHeaderField:"Authorization") }
        testing = true
        URLSession.shared.dataTask(with:request) { data,response,error in
            DispatchQueue.main.async {
                testing = false
                guard address == testedAddress else { return }
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                if let error { feedback = error.localizedDescription }
                else if (200..<300).contains(code), let data, let json = try? JSONSerialization.jsonObject(with:data) as? [String:Any], let rows = json["data"] as? [[String:Any]] {
                    availableModels = rows.compactMap { $0["id"] as? String }.sorted()
                    feedback = "已连接，可以读取模型列表。"
                }
                else { feedback = "未能读取模型列表（HTTP \(code)）。" }
            }
        }.resume()
    }
}
