import Foundation
import Speech
import AVFAudio

/// Apple SFSpeechRecognizer üzerinde 45 saniyelik Session Watchdog ile AVAudioEngine'i durdurmadan kesintisiz oturum döndüren servis.
final class SpeechRecognizerService {
    private let requestLock = NSLock()

    private var speechRecognizer: SFSpeechRecognizer?
    private var currentRequest: SFSpeechAudioBufferRecognitionRequest?
    private var currentTask: SFSpeechRecognitionTask?
    private var currentSessionID = UUID()

    private var watchdogTimer: Timer?
    private var isActive = false
    private var preferOnDevice = true
    private var consecutiveErrorCount = 0
    private let maxConsecutiveErrors = 8
    private var contextualStrings: [String] = []

    private var onTranscript: ((String, Bool) -> Void)?
    private var onSessionRotated: (() -> Void)?
    private var onStatusChange: ((String) -> Void)?
    private var onError: ((String) -> Void)?

    /// Apple'ın ~55-60 saniyelik oturum limitine takılmadan 45. saniyede örtüşmeli geçiş yapılır.
    private let rotationInterval: TimeInterval = 45.0

    deinit {
        stop()
    }

    func requestAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    func updateContextualStrings(_ words: [String]) {
        requestLock.lock()
        self.contextualStrings = Array(words.prefix(40))
        requestLock.unlock()
    }

    func start(
        language: SpeechLanguage,
        preferOnDevice: Bool,
        onTranscript: @escaping (String, Bool) -> Void,
        onSessionRotated: @escaping () -> Void,
        onStatusChange: @escaping (String) -> Void,
        onError: ((String) -> Void)? = nil
    ) {
        stop()

        self.preferOnDevice = preferOnDevice
        self.onTranscript = onTranscript
        self.onSessionRotated = onSessionRotated
        self.onStatusChange = onStatusChange
        self.onError = onError
        requestLock.lock()
        self.consecutiveErrorCount = 0
        requestLock.unlock()
        let recognizer = SFSpeechRecognizer(locale: Locale(identifier: language.rawValue))
        guard let recognizer = recognizer else {
            onError?("Seçilen dil (\(language.rawValue)) için Apple konuşma tanıma servisi bu cihazda kullanılamıyor.")
            return
        }
        self.speechRecognizer = recognizer
        self.isActive = true

        openNewRecognitionSession(isRotation: false)
        scheduleWatchdog()
    }

    /// AVAudioEngine tap thread'inden milisaniyelik gecikmeyle doğrudan çağrılır (Main Thread'i bloklamaz).
    func appendAudioBuffer(_ buffer: AVAudioPCMBuffer) {
        requestLock.lock()
        let activeRequest = currentRequest
        requestLock.unlock()
        activeRequest?.append(buffer)
    }

    func forceRotateNow() {
        guard isActive else { return }
        openNewRecognitionSession(isRotation: true)
    }

    func stop() {
        isActive = false
        DispatchQueue.main.async { [weak self] in
            self?.watchdogTimer?.invalidate()
            self?.watchdogTimer = nil
        }

        requestLock.lock()
        let req = currentRequest
        let task = currentTask
        currentRequest = nil
        currentTask = nil
        requestLock.unlock()

        req?.endAudio()
        task?.cancel()
    }

    private func scheduleWatchdog() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.watchdogTimer?.invalidate()
            self.watchdogTimer = Timer.scheduledTimer(withTimeInterval: self.rotationInterval, repeats: true) { [weak self] _ in
                guard let self = self, self.isActive else { return }
                self.openNewRecognitionSession(isRotation: true)
            }
            if let timer = self.watchdogTimer {
                RunLoop.main.add(timer, forMode: .common)
            }
        }
    }

    /// Yeni bir SFSpeechAudioBufferRecognitionRequest açıp ses yönlendirmesini anında yenisine aktarır,
    /// ardından eski oturumu kapatır (zero-gap overlap/rotate).
    private func openNewRecognitionSession(isRotation: Bool) {
        guard isActive, let recognizer = speechRecognizer else { return }

        let newSessionID = UUID()
        let newRequest = SFSpeechAudioBufferRecognitionRequest()
        newRequest.shouldReportPartialResults = true
        newRequest.addsPunctuation = false
        newRequest.taskHint = .dictation

        requestLock.lock()
        let hints = contextualStrings
        requestLock.unlock()
        if !hints.isEmpty {
            newRequest.contextualStrings = hints
        }

        let usingOnDevice: Bool
        if preferOnDevice && recognizer.supportsOnDeviceRecognition {
            newRequest.requiresOnDeviceRecognition = true
            usingOnDevice = true
        } else {
            newRequest.requiresOnDeviceRecognition = false
            usingOnDevice = false
        }

        let modeLabel: String
        if usingOnDevice {
            modeLabel = "Cihaz İçi (Çevrimdışı)"
        } else if preferOnDevice {
            modeLabel = "Apple Bulut (Cihaz İçi Model Yok)"
        } else {
            modeLabel = "Apple Bulut"
        }
        onStatusChange?(isRotation ? "Dinleniyor • \(modeLabel) (Oturum Yenilendi)" : "Dinleniyor • \(modeLabel)")

        let newTask = recognizer.recognitionTask(with: newRequest) { [weak self] result, error in
            guard let self = self, self.isActive else { return }

            // Eski kapanmış oturumdan gelen geç mesajları yok say
            self.requestLock.lock()
            let activeID = self.currentSessionID
            self.requestLock.unlock()
            guard activeID == newSessionID else { return }

            if let result = result {
                let text = result.bestTranscription.formattedString
                if !text.isEmpty {
                    self.requestLock.lock()
                    self.consecutiveErrorCount = 0
                    self.requestLock.unlock()
                    self.onTranscript?(text, result.isFinal)
                }
                if result.isFinal {
                    self.openNewRecognitionSession(isRotation: true)
                    return
                }
            }

            if let error = error {
                // Y5: Sessizlik ("No speech detected" / kAFAssistantErrorDomain 1110, 203, 216, 1101, 1107) hata sayacını doldurup dinlemeyi kapatmasın
                let nsErr = error as NSError
                let isBenignSilence = [1110, 203, 216, 1101, 1107].contains(nsErr.code)
                    || nsErr.localizedDescription.lowercased().contains("no speech")
                if isBenignSilence {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                        guard let self = self, self.isActive else { return }
                        self.requestLock.lock()
                        let stillSame = (self.currentSessionID == newSessionID)
                        self.requestLock.unlock()
                        if stillSame {
                            self.openNewRecognitionSession(isRotation: true)
                        }
                    }
                    return
                }

                // Art arda gerçek hatalarda kademeli bekleme ve 8 denemelik güvenli üst sınır (sonsuz döngü engeli)
                self.requestLock.lock()
                self.consecutiveErrorCount += 1
                let errCount = self.consecutiveErrorCount
                self.requestLock.unlock()
                if errCount >= self.maxConsecutiveErrors {
                    let msg = "Apple konuşma tanıma üst üste \(self.maxConsecutiveErrors) kez hata verdi: \(error.localizedDescription)"
                    self.stop()
                    self.onError?(msg)
                    return
                }
                let delay = min(4.0, 0.5 * pow(2.0, Double(min(errCount - 1, 3))))
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                    guard let self = self, self.isActive else { return }
                    self.requestLock.lock()
                    let stillSame = (self.currentSessionID == newSessionID)
                    self.requestLock.unlock()
                    if stillSame {
                        self.openNewRecognitionSession(isRotation: true)
                    }
                }
            }
        }

        // Örtüşmeli geçiş: Önce yeni isteği canlı tut, sonra eskisini kapat
        requestLock.lock()
        let oldRequest = currentRequest
        let oldTask = currentTask
        currentSessionID = newSessionID
        currentRequest = newRequest
        currentTask = newTask
        requestLock.unlock()

        oldRequest?.endAudio()
        oldTask?.finish()

        if isRotation {
            onSessionRotated?()
        }
    }
}
