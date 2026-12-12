import SwiftUI
import Speech
import AVFoundation

/// Fichier choisi, pas encore envoyé.
struct PendingFile: Identifiable {
    let id = UUID()
    let name: String
    let mime: String
    let data: Data
}

/// Dictée vocale en français.
@MainActor
final class Dictation: ObservableObject {
    @Published var active = false
    @Published var error: String?

    private var engine: AVAudioEngine?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var session = 0

    func toggle(current: String, update: @escaping (String) -> Void) {
        if active { stop(); return }
        Task {
            guard await Self.authorized() else {
                error = "Autorise le micro et la reconnaissance vocale dans Réglages."
                return
            }
            start(prefix: current.isEmpty ? "" : current + " ", update: update)
        }
    }

    nonisolated private static func authorized() async -> Bool {
        let speech = await withCheckedContinuation { c in
            SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0 == .authorized) }
        }
        guard speech else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }

    private func start(prefix: String, update: @escaping (String) -> Void) {
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "fr-FR")), recognizer.isAvailable else {
            error = "Dictée indisponible pour le moment."
            return
        }
        do {
            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.record, mode: .measurement, options: .duckOthers)
            try audio.setActive(true, options: .notifyOthersOnDeactivation)
            let engine = AVAudioEngine()
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            let format = engine.inputNode.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else { throw APIError.message("Micro indisponible.") }
            Self.tap(engine.inputNode, format: format, into: request)
            engine.prepare()
            try engine.start()
            self.engine = engine
            self.request = request
            session += 1
            let mine = session
            active = true
            task = recognizer.recognitionTask(with: request) { [weak self] result, err in
                let text = result?.bestTranscription.formattedString
                let done = err != nil || (result?.isFinal ?? false)
                Task { @MainActor in
                    guard let self, self.session == mine, self.active else { return }
                    if let text { update(prefix + text) }
                    if done { self.stop() }
                }
            }
        } catch {
            self.error = error.localizedDescription
            stop()
        }
    }

    nonisolated private static func tap(_ node: AVAudioInputNode, format: AVAudioFormat, into request: SFSpeechAudioBufferRecognitionRequest) {
        node.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in request.append(buffer) }
    }

    func stop() {
        guard engine != nil || active else { return }
        session += 1
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        engine = nil
        request = nil
        task = nil
        active = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
