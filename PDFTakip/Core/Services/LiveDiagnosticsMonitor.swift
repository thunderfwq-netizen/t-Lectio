import Foundation
import Observation
import UIKit
import QuartzCore
import Darwin.Mach
import os

/// Yalnızca gizli geliştirici teşhis şeridi açıkken çalışan, kapalıyken 0 CPU / 0 timer / 0 RAM tüketen
/// endüstriyel seviyede iOS bellek (Mach phys_footprint), FPS, hitch (>33ms) ve termal izleyici.
@MainActor
@Observable
final class LiveDiagnosticsMonitor {
    private(set) var currentMemoryMB: Double = 0
    private(set) var baselineMemoryMB: Double = 0
    private(set) var peakMemoryMB: Double = 0
    private(set) var currentFPS: Int = 60
    private(set) var hitchCount: Int = 0
    private(set) var maxFrameMs: Double = 0
    private(set) var thermalLabel: String = "Normal"
    private(set) var thermalSeverity: Int = 0
    private(set) var isLowPowerMode: Bool = false
    private(set) var sessionUptimeSeconds: Int = 0

    @ObservationIgnored private static let signposter = OSSignposter(subsystem: "com.tlectio.app", category: .pointsOfInterest)
    @ObservationIgnored private var isRunning = false
    @ObservationIgnored private nonisolated(unsafe) var displayLink: CADisplayLink?
    @ObservationIgnored private nonisolated(unsafe) var sampleTimer: Timer?
    @ObservationIgnored private nonisolated(unsafe) var bgObserver: NSObjectProtocol?
    @ObservationIgnored private nonisolated(unsafe) var fgObserver: NSObjectProtocol?
    @ObservationIgnored private var lastFrameTimestamp: CFTimeInterval = 0
    @ObservationIgnored private var frameCounter: Int = 0
    @ObservationIgnored private var fpsWindowStart: CFTimeInterval = 0
    @ObservationIgnored private var sessionStartTime: Date = Date()

    var memoryDeltaMB: Double {
        max(0, currentMemoryMB - baselineMemoryMB)
    }

    var healthLevel: Int {
        if currentMemoryMB >= 320 || thermalSeverity >= 2 || maxFrameMs >= 80 {
            return 2
        }
        if currentMemoryMB >= 200 || thermalSeverity == 1 || hitchCount >= 5 {
            return 1
        }
        return 0
    }

    func setEnabled(_ enabled: Bool) {
        if enabled {
            start()
        } else {
            stop()
        }
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        sessionStartTime = Date()
        let initialMem = Self.currentPhysicalMemoryMB()
        currentMemoryMB = initialMem
        baselineMemoryMB = initialMem
        peakMemoryMB = initialMem
        hitchCount = 0
        maxFrameMs = 0
        sessionUptimeSeconds = 0
        frameCounter = 0
        lastFrameTimestamp = 0
        fpsWindowStart = 0
        updateThermalAndPower()

        let proxy = DisplayLinkProxy { [weak self] dl in
            self?.handleFrame(dl)
        }
        let link = CADisplayLink(target: proxy, selector: #selector(DisplayLinkProxy.tick(_:)))
        link.preferredFrameRateRange = Self.recommendedFrameRateRange(
            isLowPowerMode: isLowPowerMode,
            thermalState: ProcessInfo.processInfo.thermalState
        )
        link.add(to: .main, forMode: .common)
        displayLink = link

        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.sampleSystemMetrics()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        sampleTimer = timer

        // Arka plana geçişte CADisplayLink duraklatılır; kilit/PiP dönüşünde sahte hitch oluşmaz
        bgObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.displayLink?.isPaused = true
                self?.lastFrameTimestamp = 0
                self?.fpsWindowStart = 0
                self?.frameCounter = 0
            }
        }

        fgObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isRunning else { return }
                self.lastFrameTimestamp = 0
                self.fpsWindowStart = 0
                self.frameCounter = 0
                self.displayLink?.isPaused = false
            }
        }
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        displayLink?.invalidate()
        displayLink = nil
        sampleTimer?.invalidate()
        sampleTimer = nil
        if let bg = bgObserver {
            NotificationCenter.default.removeObserver(bg)
            bgObserver = nil
        }
        if let fg = fgObserver {
            NotificationCenter.default.removeObserver(fg)
            fgObserver = nil
        }
        lastFrameTimestamp = 0
        fpsWindowStart = 0
        frameCounter = 0
    }

    func resetCounters() {
        let nowMem = Self.currentPhysicalMemoryMB()
        baselineMemoryMB = nowMem
        peakMemoryMB = nowMem
        currentMemoryMB = nowMem
        hitchCount = 0
        maxFrameMs = 0
        sessionStartTime = Date()
        sessionUptimeSeconds = 0
    }

    private func handleFrame(_ link: CADisplayLink) {
        let ts = link.timestamp
        if fpsWindowStart == 0 {
            fpsWindowStart = ts
            lastFrameTimestamp = ts
            frameCounter = 0
            return
        }

        let deltaMs = (ts - lastFrameTimestamp) * 1000.0
        lastFrameTimestamp = ts

        let hitchThresholdMs = (isLowPowerMode || thermalSeverity >= 2) ? 50.0 : 33.3
        if deltaMs > hitchThresholdMs && deltaMs < 2000.0 {
            hitchCount += 1
            Self.signposter.emitEvent("FrameHitch")
        }
        if deltaMs > maxFrameMs && deltaMs < 2000.0 {
            maxFrameMs = deltaMs
        }

        frameCounter += 1
        let windowElapsed = ts - fpsWindowStart
        if windowElapsed >= 1.0 {
            let measured = Int(round(Double(frameCounter) / windowElapsed))
            currentFPS = max(1, min(120, measured))
            frameCounter = 0
            fpsWindowStart = ts
        }
    }

    private func sampleSystemMetrics() {
        let mem = Self.currentPhysicalMemoryMB()
        currentMemoryMB = mem
        if mem > peakMemoryMB {
            peakMemoryMB = mem
        }
        sessionUptimeSeconds = Int(Date().timeIntervalSince(sessionStartTime))
        updateThermalAndPower()
    }

    private func updateThermalAndPower() {
        let info = ProcessInfo.processInfo
        isLowPowerMode = info.isLowPowerModeEnabled
        switch info.thermalState {
        case .nominal:
            thermalLabel = "Normal"
            thermalSeverity = 0
        case .fair:
            thermalLabel = "Ilık"
            thermalSeverity = 1
        case .serious:
            thermalLabel = "Sıcak"
            thermalSeverity = 2
        case .critical:
            thermalLabel = "Kritik"
            thermalSeverity = 3
        @unknown default:
            thermalLabel = "Normal"
            thermalSeverity = 0
        }
        displayLink?.preferredFrameRateRange = Self.recommendedFrameRateRange(
            isLowPowerMode: isLowPowerMode,
            thermalState: info.thermalState
        )
    }

    /// ProMotion (120 Hz) cihazlarda sabit 120 Hz yenileme baskısını önler;
    /// düşük güç ve yüksek sıcaklıkta 30 Hz'e inerek pil ve ısı yükünü düşürür.
    nonisolated static func recommendedFrameRateRange(
        isLowPowerMode: Bool,
        thermalState: ProcessInfo.ThermalState
    ) -> CAFrameRateRange {
        if isLowPowerMode || thermalState == .serious || thermalState == .critical {
            return CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
        }
        return CAFrameRateRange(minimum: 15, maximum: 60, preferred: 60)
    }

    /// iOS Jetsam ile birebir aynı fiziksel bellek ayak izi (phys_footprint, MB).
    nonisolated static func currentPhysicalMemoryMB() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size) / 4
        let kerr: kern_return_t = withUnsafeMutablePointer(to: &info) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), intPtr, &count)
            }
        }
        guard kerr == KERN_SUCCESS else { return 0 }
        return Double(info.phys_footprint) / 1_048_576.0
    }

    func buildTelemetryJSON(
        engineName: String,
        toleranceName: String,
        isListening: Bool,
        tokenCount: Int,
        currentWordIndex: Int,
        pageCount: Int,
        statusBanner: String
    ) -> String {
        let payload: [String: Any] = [
            "app": "t'Lectio",
            "timestamp": ISO8601DateFormatter().string(from: Date()),
            "uptimeSeconds": sessionUptimeSeconds,
            "memory": [
                "currentMB": round(currentMemoryMB * 10) / 10,
                "baselineMB": round(baselineMemoryMB * 10) / 10,
                "peakMB": round(peakMemoryMB * 10) / 10,
                "deltaMB": round(memoryDeltaMB * 10) / 10
            ],
            "rendering": [
                "fps": currentFPS,
                "hitchCountOver33ms": hitchCount,
                "maxFrameMs": round(maxFrameMs * 10) / 10
            ],
            "device": [
                "thermalState": thermalLabel,
                "lowPowerMode": isLowPowerMode
            ],
            "session": [
                "engine": engineName,
                "tolerance": toleranceName,
                "isListening": isListening,
                "pageCount": pageCount,
                "tokenCount": tokenCount,
                "currentWordIndex": currentWordIndex,
                "statusBanner": statusBanner
            ]
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys]),
              let json = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return json
    }

    deinit {
        displayLink?.invalidate()
        sampleTimer?.invalidate()
        if let bg = bgObserver { NotificationCenter.default.removeObserver(bg) }
        if let fg = fgObserver { NotificationCenter.default.removeObserver(fg) }
    }
}

@MainActor
private final class DisplayLinkProxy: NSObject {
    private let handler: @MainActor (CADisplayLink) -> Void

    init(handler: @escaping @MainActor (CADisplayLink) -> Void) {
        self.handler = handler
    }

    @objc func tick(_ link: CADisplayLink) {
        handler(link)
    }
}
