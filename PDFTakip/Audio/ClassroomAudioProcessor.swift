import Foundation
import AVFAudio
import Accelerate

/// Tek bir Biquad (IIR 2. derece) ses filtresi (Direct Form II Transposed).
private struct BiquadFilter {
    var b0: Float = 1, b1: Float = 0, b2: Float = 0
    var a1: Float = 0, a2: Float = 0
    var z1: Float = 0, z2: Float = 0

    mutating func reset() {
        z1 = 0
        z2 = 0
    }

    mutating func process(_ rawX: Float) -> Float {
        let x: Float = rawX.isFinite ? rawX : 0.0
        let out = b0 * x + z1
        z1 = b1 * x - a1 * out + z2
        z2 = b2 * x - a2 * out
        if !out.isFinite || !z1.isFinite || !z2.isFinite {
            reset()
            return 0.0
        }
        return out
    }

    static func highPass(sampleRate: Double, frequency: Double, q: Double = 0.707) -> BiquadFilter {
        let w0 = 2.0 * Double.pi * frequency / sampleRate
        let cosW0 = cos(w0)
        let alpha = sin(w0) / (2.0 * q)
        let a0 = 1.0 + alpha
        return BiquadFilter(
            b0: Float(((1.0 + cosW0) / 2.0) / a0),
            b1: Float((-(1.0 + cosW0)) / a0),
            b2: Float(((1.0 + cosW0) / 2.0) / a0),
            a1: Float((-2.0 * cosW0) / a0),
            a2: Float((1.0 - alpha) / a0)
        )
    }

    static func peakingEQ(sampleRate: Double, frequency: Double, q: Double, gainDB: Double) -> BiquadFilter {
        let a = pow(10.0, gainDB / 40.0)
        let w0 = 2.0 * Double.pi * frequency / sampleRate
        let cosW0 = cos(w0)
        let alpha = sin(w0) / (2.0 * q)
        let a0 = 1.0 + alpha / a
        return BiquadFilter(
            b0: Float((1.0 + alpha * a) / a0),
            b1: Float((-2.0 * cosW0) / a0),
            b2: Float((1.0 - alpha * a) / a0),
            a1: Float((-2.0 * cosW0) / a0),
            a2: Float((1.0 - alpha / a) / a0)
        )
    }
}

/// Sınıfın en arka sırasından gelen kısık ve boğuk sesleri netleştiren 4 aşamalı gerçek zamanlı DSP zinciri:
/// 1) 120 Hz High-Pass (ayak/sıra/klima uğultusu kesici)
/// 2) 250 Hz De-Mud EQ (-4.5 dB: sınıf yankısı ve boğukluk giderici)
/// 3) 3.2 kHz Presence Boost EQ (+6.5 dB: Türkçe ünsüz harf netleştirici)
/// 4) Adaptif Gürültü Tabanı + 8.5x'e kadar AGC + tanh yumuşak sınırlayıcı
final class ClassroomAudioProcessor {
    private var configuredSampleRate: Double = 0
    private var highPass = BiquadFilter()
    private var deMudEQ = BiquadFilter()
    private var presenceEQ = BiquadFilter()

    private var currentGain: Float = 1.5
    private var estimatedNoiseFloor: Float = 0.004
    private var smoothedMeterLevel: Float = 0.0

    func reset() {
        highPass.reset()
        deMudEQ.reset()
        presenceEQ.reset()
        currentGain = 1.5
        estimatedNoiseFloor = 0.004
        smoothedMeterLevel = 0.0
    }

    private func ensureFilters(sampleRate: Double) {
        let sr = max(8000.0, sampleRate)
        guard abs(sr - configuredSampleRate) > 1.0 else { return }
        configuredSampleRate = sr
        highPass = BiquadFilter.highPass(sampleRate: sr, frequency: 120.0, q: 0.707)
        deMudEQ = BiquadFilter.peakingEQ(sampleRate: sr, frequency: 250.0, q: 1.2, gainDB: -4.5)
        presenceEQ = BiquadFilter.peakingEQ(sampleRate: sr, frequency: 3200.0, q: 1.1, gainDB: 6.5)
    }

    /// Tamponu yerinde (in-place) işler ve UI seviye göstergesi için [0.0, 1.0] arası değer döner.
    func processInPlace(
        _ buffer: AVAudioPCMBuffer,
        sampleRate: Double,
        profile: ClassroomSensitivityProfile
    ) -> Float {
        guard let channelData = buffer.floatChannelData else { return 0.0 }
        let frameCount = Int(buffer.frameLength)
        guard frameCount > 0 else { return 0.0 }

        let samples = channelData[0]

        if profile == .closeRange {
            for i in 0..<frameCount {
                if !samples[i].isFinite {
                    samples[i] = 0.0
                }
            }
            var rms: Float = 0.0
            vDSP_rmsqv(samples, 1, &rms, vDSP_Length(frameCount))
            return rms.isFinite ? min(1.0, rms * 8.0) : 0.0
        }

        ensureFilters(sampleRate: sampleRate)

        // 1 + 2 + 3: High-Pass -> De-Mud (250Hz) -> Presence Boost (3.2kHz)
        for i in 0..<frameCount {
            let hp = highPass.process(samples[i])
            let demud = deMudEQ.process(hp)
            samples[i] = presenceEQ.process(demud)
        }

        // Filtre sonrası RMS (NaN/Inf korumalı)
        var rms: Float = 0.0
        vDSP_rmsqv(samples, 1, &rms, vDSP_Length(frameCount))
        if !rms.isFinite {
            reset()
            rms = 0.0
        }

        // 4A: Dinamik sınıf gürültü tabanı takibi (hızlı düşüş, konuşma anında tırmanmayı dondurma)
        if rms < estimatedNoiseFloor {
            estimatedNoiseFloor += (rms - estimatedNoiseFloor) * 0.20
        } else if rms <= estimatedNoiseFloor * 2.5 {
            estimatedNoiseFloor += (rms - estimatedNoiseFloor) * 0.008
        }
        estimatedNoiseFloor = max(0.0012, min(0.035, estimatedNoiseFloor))

        // 4B: Ultra Hassas (8.5x) veya Dengeli (5.5x) Adaptif AGC
        let isUltra = (profile == .ultraDistant)
        let maxGain: Float = isUltra ? 8.5 : 5.5
        let targetRMS: Float = isUltra ? 0.19 : 0.14
        let speechGate = estimatedNoiseFloor * (isUltra ? 1.35 : 1.60)

        if rms > speechGate {
            let desiredGain = min(maxGain, max(0.85, targetRMS / max(rms, 0.0001)))
            let smoothing: Float = desiredGain < currentGain ? 0.40 : 0.18
            currentGain += (desiredGain - currentGain) * smoothing
        } else {
            // Arka plan sessizliğinde hışırtıyı şişirmemek için kazancı nazikçe düşür
            let idleGain: Float = isUltra ? 1.4 : 1.15
            currentGain += (idleGain - currentGain) * 0.06
        }

        // 4C: Accelerate (SIMD) vektörel kazanç + tanh yumuşak sınırlayıcı + RMS
        var gain = currentGain
        vDSP_vsmul(samples, 1, &gain, samples, 1, vDSP_Length(frameCount))
        var count32 = Int32(frameCount)
        vvtanhf(samples, samples, &count32)

        var postRMS: Float = 0.0
        vDSP_rmsqv(samples, 1, &postRMS, vDSP_Length(frameCount))
        let rawLevel: Float = postRMS.isFinite ? min(1.0, postRMS * 5.0) : 0.0
        smoothedMeterLevel = (0.30 * rawLevel) + (0.70 * smoothedMeterLevel)
        return smoothedMeterLevel
    }
}
