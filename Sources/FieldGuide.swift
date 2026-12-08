import AppKit
import SwiftUI

final class GuideForm: ObservableObject {
  @Published var tab = "图鉴"
  @Published var selected = "dog"
  @Published var draft = ""
  @Published var page = "手帐"
  @Published var byPlace = false
  @Published var newest = true
  @Published var openingFarewell = false
}

struct FieldGuide: View {
  @ObservedObject var form: GuideForm
  @ObservedObject var app: Companion
  @ObservedObject var voice: Voice
  @AppStorage("frogReadReplies") var readReplies = false
  @AppStorage("frogEndpoint") var endpoint = "https://api.deepseek.com/v1"
  @AppStorage("frogModel") var model = ""
  var body: some View {
    Group {
      if app.showingOpening {
        OpeningView(legacyPet: app.pet.stage > 0, adopted: form.openingFarewell) { nature in
          form.openingFarewell = true
          app.choose(nature)
        } finish: {
          app.guide?.close()
        }
      } else if form.page == "手帐" {
        GeometryReader { viewport in
          let width = GuideWindowLayout.journalSize.width
          let scale = max(0.01, viewport.size.width / width)
          pageContent(scale: scale).environment(\.journalScale, scale)
        }
      } else {
        pageContent(scale: 1)
      }
    }.tint(.sage).environment(\.colorScheme, .light).onDisappear { voice.stop() }
  }

  @ViewBuilder private func pageContent(scale: CGFloat) -> some View {
    switch form.page {
    case "设置": FrogSettings(app: app)
    case "聊天": utility("聊天") { chat }
    default: TravelBook(form: form, app: app)
    }
  }
  func utility<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
    VStack(alignment: .leading, spacing: 15) {
      HStack {
        Text(title).font(.title.bold())
        Spacer()
        if form.page == "聊天" { Button("连接设置") { app.showPage("设置") } }
      }
      content()
      if !app.notice.isEmpty { Text(app.notice).font(.callout).foregroundStyle(.secondary) }
    }.padding(26).frame(maxWidth: .infinity, maxHeight: .infinity).background(.regularMaterial)
  }
  var chat: some View {
    VStack(alignment: .leading) {
      HStack {

        Toggle("朗读回复", isOn: $readReplies).onChange(of: readReplies) {
          if !readReplies { voice.quiet() }
        }
      }
      if app.book.history.isEmpty {
        Text(app.pet.stage == 0 ? "奶蛋会用颜文字回复你。" : "先在连接设置中填入模型，然后就能和奶蛙聊天。").foregroundStyle(
          .secondary)
      }
      ScrollViewReader { reader in
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 8) {
            ForEach(app.book.history) { m in
              Text((m.role == "user" ? "你　" : "奶蛙　") + m.text).textSelection(.enabled).frame(
                maxWidth: .infinity, alignment: .leading
              ).id(m.id)
            }
          }
        }.onChange(of: app.book.history.count) {
          if let id = app.book.history.last?.id { reader.scrollTo(id) }
        }
      }
      TextField("和奶蛙说句话", text: $form.draft).textFieldStyle(.roundedBorder).onSubmit(send)
      HStack {
        Button(voice.recording ? "停止听写" : "语音输入") {
          if voice.recording {
            voice.stop()
          } else {
            voice.listen(text: { form.draft = $0 }, error: { app.notice = $0 })
          }
        }.disabled(voice.requesting)
        Button(app.thinking ? "回复中…" : "发送", action: send).disabled(
          app.thinking
            || form.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
    }
  }
  func send() {
    if app.chat(form.draft, endpoint: endpoint, model: model, key: FrogCredential.read(endpoint)) {
      form.draft = ""
      voice.stop()
    }
  }
}
