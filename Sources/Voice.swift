import AVFoundation
import AppKit
import Speech

final class Voice: ObservableObject {
  @Published var recording = false
  @Published var requesting = false
  private let engine = AVAudioEngine()
  private var task: SFSpeechRecognitionTask?
  private var request: SFSpeechAudioBufferRecognitionRequest?
  private var token = UUID()
  private let speaker = AVSpeechSynthesizer()
  func read(_ text: String) {
    speaker.stopSpeaking(at: .immediate)
    let utterance = AVSpeechUtterance(string: text)
    utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
    speaker.speak(utterance)
  }
  func quiet() {
    speaker.stopSpeaking(at: .immediate)
    stop()
  }
  func stop() {
    token = UUID()
    requesting = false
    if recording {
      engine.stop()
      engine.inputNode.removeTap(onBus: 0)
    }
    recording = false
    request?.endAudio()
    task?.cancel()
    task = nil
    request = nil
  }
  func listen(text: @escaping (String) -> Void, error: @escaping (String) -> Void) {
    stop()
    requesting = true
    let attempt = token
    SFSpeechRecognizer.requestAuthorization { access in
      guard access == .authorized else {
        DispatchQueue.main.async {
          guard self.token == attempt else { return }
          self.stop()
          error("请在系统设置中允许语音识别。")
        }
        return
      }
      AVCaptureDevice.requestAccess(for: .audio) { ok in
        DispatchQueue.main.async {
          guard self.token == attempt else { return }
          self.requesting = false
          guard ok, let recog = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN")),
            recog.isAvailable
          else {
            error("麦克风或中文语音识别当前不可用。")
            return
          }
          let input = self.engine.inputNode
          let format = input.outputFormat(forBus: 0)
          guard format.sampleRate > 0, format.channelCount > 0 else {
            error("未找到可用的麦克风。")
            return
          }
          let req = SFSpeechAudioBufferRecognitionRequest()
          self.request = req
          input.installTap(onBus: 0, bufferSize: 1024, format: format) { buf, _ in req.append(buf) }
          self.recording = true
          do { try self.engine.start() } catch let problem {
            self.stop()
            error(problem.localizedDescription)
            return
          }
          self.task = recog.recognitionTask(with: req) { result, problem in
            DispatchQueue.main.async {
              guard self.token == attempt else { return }
              if let result { text(result.bestTranscription.formattedString) }
              if problem != nil || result?.isFinal == true { self.stop() }
            }
          }
        }
      }
    }
  }
}
