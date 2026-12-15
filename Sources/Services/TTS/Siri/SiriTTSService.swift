import Foundation
import AVFoundation

public final class SiriTTSService: NSObject, AVSpeechSynthesizerDelegate {
    private var systemSynthesizer: AVSpeechSynthesizer?
    private var currentUtterance: AVSpeechUtterance?
    private var onStartCallback: (() -> Void)?
    private var onFinishCallback: (() -> Void)?
    /// Âm lượng câu kế (`AVSpeechUtterance.volume`, 0–1) — hẹn giờ tắt nhỏ dần (`TTSManager+SleepFade`). Không đổi được giữa
    /// câu nên chỉ áp từ câu `speak` sau.
    var utteranceVolume: Float = 1
    
    public override init() {
        super.init()
    }
    
    public func speak(text: String, voiceName: String, speed: Double, pitch: Double, onStart: (() -> Void)? = nil, onFinish: @escaping () -> Void) {
        stop()
        self.onStartCallback = onStart
        self.onFinishCallback = onFinish
        
        // "Phiên âm tiếng Nhật" của Siri (1.3.973): đổi chữ ngay trước khi đọc — highlight theo đoạn nên không lệch.
        // Từ điển phiên âm riêng của Siri (1.3.1211) rồi "Phiên âm tiếng Nhật" cho phần còn lại.
        let spokenText = TTSToolPhoneticDictionary.shared.speakableText(text, tool: TTSJapaneseTransliterationSettings.siriTool)
        let utterance = AVSpeechUtterance(string: spokenText)
        
        // Ánh xạ dải speed 0.5x - 5.0x sang AVSpeechUtterance rate (0.0 - 1.0)
        let utteranceRate: Float
        if speed <= 1.0 {
            utteranceRate = Float(0.25 + (speed - 0.5) * 0.5)
        } else {
            utteranceRate = Float(0.5 + (speed - 1.0) * (0.5 / 4.0))
        }
        utterance.rate = utteranceRate
        utterance.pitchMultiplier = Float(pitch)
        utterance.volume = utteranceVolume
        
        if !voiceName.isEmpty, let voice = AVSpeechSynthesisVoice.speechVoices().first(where: { $0.identifier == voiceName || $0.name == voiceName }) {
            utterance.voice = voice
        } else if let defaultVoice = AVSpeechSynthesisVoice(language: "vi-VN") {
            utterance.voice = defaultVoice
        }
        
        let synth = AVSpeechSynthesizer()
        synth.delegate = self
        self.systemSynthesizer = synth
        self.currentUtterance = utterance
        
        synth.speak(utterance)
    }
    
    @discardableResult
    public func pause() -> Bool {
        systemSynthesizer?.pauseSpeaking(at: .immediate) ?? false
    }
    
    @discardableResult
    public func resume() -> Bool {
        guard let synthesizer = systemSynthesizer, synthesizer.isPaused else {
            return false
        }
        return synthesizer.continueSpeaking()
    }
    
    public func stop() {
        systemSynthesizer?.stopSpeaking(at: .immediate)
        systemSynthesizer = nil
        currentUtterance = nil
        onStartCallback = nil
        onFinishCallback = nil
    }
    
    public var isPaused: Bool {
        return systemSynthesizer?.isPaused == true
    }
    
    public var isSpeaking: Bool {
        return systemSynthesizer?.isSpeaking == true
    }
    
    // MARK: - AVSpeechSynthesizerDelegate
    
    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        if utterance == currentUtterance {
            let callback = onStartCallback
            onStartCallback = nil
            callback?()
        }
    }

    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        if utterance == currentUtterance {
            let callback = onFinishCallback
            onFinishCallback = nil
            currentUtterance = nil
            callback?()
        }
    }
}
