import AudioToolbox
import AVFoundation
import CoreHaptics
import SwiftUI

/// لكل غلاف صوت خامته ورجّتها حين ينفتح: ورق يُقلب، ونحاس يرن، وحجر ينزلق.
/// يسكت مع كتم الهاتف، صوتًا ورجّة مسموعة، ولا يوقف ما تسمعه
@MainActor enum Foley {
    static let slot = "foley"
    enum Stuff: String, CaseIterable { case paper, tear, leather, metal, cloth, stone, wood, clack, keys, glass, doors }

    static func stuff(_ g: Guise) -> Stuff {
        switch g {
        case .stub: return .tear
        case .book, .ledger, .wallet, .binder: return .leather
        case .brass, .badge, .keytag: return .metal
        case .kilim, .velvet, .denim, .adha: return .cloth
        case .marble, .mosaic, .museum: return .stone
        case .wood: return .wood
        case .board, .tape: return .clack
        case .code, .lab: return .keys
        case .ramadan, .fitr: return .glass
        case .transit, .streak, .titan, .summit, .aurora: return .doors
        default: return .paper
        }
    }
    static func stuff(_ d: Doc) -> Stuff {
        guard d.outfit == .seal else { return stuff(d.outfit) }
        return d.kind == .passport ? .leather : .paper
    }

    private static var players: [Stuff: AVAudioPlayer] = [:]
    private static var engine: CHHapticEngine?
    private static var ready = false

    // MARK: كتم الهاتف

    /// الهاتف مكتوم. فارغ: لم نعرف بعد، فنسكت
    private static var muted: Bool?
    private static var hush: SystemSoundID = 0
    /// لا يقول لنا النظام إن الهاتف مكتوم. نشغّل مقطعًا صامتًا مدته نصف ثانية: إن انتهى في لحظته فالهاتف مكتوم
    static func listen() {
        if hush == 0 {
            guard let u = Bundle.main.url(forResource: "hush", withExtension: "wav") else { return }
            AudioServicesCreateSystemSoundID(u as CFURL, &hush)
            var ui: UInt32 = 1, id = hush
            AudioServicesSetProperty(kAudioServicesPropertyIsUISound, UInt32(MemoryLayout<SystemSoundID>.size), &id, UInt32(MemoryLayout<UInt32>.size), &ui)
        }
        let from = CACurrentMediaTime()
        AudioServicesPlaySystemSoundWithCompletion(hush) {
            let quick = CACurrentMediaTime() - from < 0.15
            Task { @MainActor in muted = quick }
        }
    }
    /// أي شيء آخر قد يبدّل نوع الجلسة، فنعيدها في كل مرة إلى النوع الذي يكتمه الهاتف
    private static func obey() {
        guard !Ear.on else { return }
        let s = AVAudioSession.sharedInstance()
        if s.category != .ambient { try? s.setCategory(.ambient) }
    }

    /// يُحضَّر قبل أن تلمس، فيأتي الصوت مع الحركة لا بعدها
    static func warm(_ s: Stuff) {
        if !ready {
            ready = true
            if CHHapticEngine.capabilitiesForHardware().supportsHaptics {
                engine = try? CHHapticEngine()
                engine?.isAutoShutdownEnabled = true
                engine?.playsHapticsOnly = true
            }
        }
        obey()
        if players[s] == nil, let u = Bundle.main.url(forResource: s.rawValue, withExtension: "m4a") {
            players[s] = try? AVAudioPlayer(contentsOf: u)
            players[s]?.volume = 0.35
        }
        players[s]?.prepareToPlay()
    }
    /// الصوت وحده
    static func sound(_ s: Stuff) {
        warm(s)
        defer { listen() }          // ربما كتمته للتو: نعرف قبل المرة القادمة
        guard muted == false, UserDefaults.standard.object(forKey: slot) as? Bool ?? true else { return }
        players[s]?.currentTime = 0
        players[s]?.play()
    }
    static func play(_ s: Stuff) {
        sound(s)
        guard muted == false else { tap(.soft); return }
        guard let engine, let p = try? CHHapticPattern(events: beats(s), parameters: []) else { tap(.soft); return }
        try? engine.start()
        try? engine.makePlayer(with: p).start(atTime: CHHapticTimeImmediate)
    }

    /// متى، وكم قوتها، وكم حدّتها، وكم تدوم (صفر: نقرة)
    private static func beats(_ s: Stuff) -> [CHHapticEvent] {
        let l: [(Double, Float, Float, Double)]
        switch s {
        case .paper: l = [(0.08, 0.22, 0.55, 0.20), (0.33, 0.55, 0.60, 0)]
        case .tear: l = (0..<16).map { (0.03 + Double($0) * 0.031, 0.42, 0.95, 0) } + [(0.53, 0.75, 0.70, 0)]
        case .leather: l = [(0.06, 0.32, 0.18, 0.32), (0.43, 0.85, 0.22, 0)]
        case .metal: l = [(0.02, 0.55, 1.0, 0), (0.095, 0.95, 1.0, 0), (0.215, 0.38, 0.95, 0)]
        case .cloth: l = [(0.08, 0.30, 0.05, 0.34)]
        case .stone: l = [(0.03, 0.45, 0.35, 0.52), (0.60, 1.0, 0.30, 0)]
        case .wood: l = [(0.03, 0.28, 0.45, 0.34), (0.43, 0.85, 0.50, 0), (0.505, 0.35, 0.55, 0)]
        case .clack: l = [0.02, 0.067, 0.118, 0.174, 0.235, 0.302, 0.375, 0.454, 0.541, 0.635].map { ($0, 0.48, 0.80, 0) }
        case .keys: l = [0.02, 0.125, 0.205, 0.345, 0.43].map { ($0, 0.55, 0.65, 0) }
        case .doors: l = [(0, 0.40, 0.30, 0), (0.13, 0.65, 0.35, 0)]
        case .glass: l = [(0.02, 0.42, 0.90, 0), (0.085, 0.32, 0.95, 0), (0.16, 0.34, 0.85, 0), (0.27, 0.20, 0.95, 0)]
        }
        return l.map { t, power, sharp, long in
            let p = [CHHapticEventParameter(parameterID: .hapticIntensity, value: power), CHHapticEventParameter(parameterID: .hapticSharpness, value: sharp)]
            return long > 0 ? CHHapticEvent(eventType: .hapticContinuous, parameters: p, relativeTime: t, duration: long) : CHHapticEvent(eventType: .hapticTransient, parameters: p, relativeTime: t)
        }
    }
}

/// الذهب وحده على الغلاف يلمع مع يدك، وهو أمامك مقفل. يقف حين ينفتح
struct Gilded: ViewModifier {
    static let slot = "gilded"
    let on: Bool
    var power = 1.0             // يخفت والغلاف يبدأ بالانفتاح
    @AppStorage(Gilded.slot) private var wanted = true
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.scenePhase) private var phase
    @State private var joined = false
    private var live: Bool { on && wanted && !calm }

    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !live || Demo.still || phase != .active || ProcessInfo.processInfo.isLowPowerModeEnabled)) { _ in
            let t = Tilt.shared.now
            content.colorEffect(ShaderLibrary.gilded(.boundingRect, .float2(t), .float(power)), isEnabled: live && power > 0)
        }
        .onChange(of: live && phase == .active, initial: true) { _, l in join(l) }
        .onDisappear { join(false) }
    }
    private func join(_ yes: Bool) {
        guard yes != joined else { return }
        joined = yes
        if yes { Tilt.shared.join() } else { Tilt.shared.leave() }
    }
}
