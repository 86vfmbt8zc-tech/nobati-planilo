import Foundation
import MachO
import SwiftUI

/// درع خزنة: يتأكد أن التطبيق يعمل كما نُشر، بلا أن يُضاف إليه ما ليس منه.
/// كل الفحص داخل الهاتف، ولا يغادره شيء. إذا وُجد تعديل، يتوقّف العرض وتبقى الوثائق مقفلة،
/// ويعود كل شيء إلى طبيعته متى أُزيل التعديل أو أُعيد تثبيت نسخة نظيفة.
enum Integrity {
    enum Reason: Equatable {
        case hook(String)      // مكتبة حقن محمّلة داخل التطبيق
        case path(String)      // أداة تعديل على الجهاز
        case watched           // أداة تتبّع متصلة بالتطبيق الآن
    }

    /// أسماء مكتبات الحقن والتلصيص المعروفة. دقيقة عمدًا، فلا تتطابق مع مكتبات أبل أو سويفت
    static let hooks = ["substrate", "substitute", "ellekit", "libhooker", "tweakinject",
                        "rocketbootstrap", "cydiasubstrate", "cephei", "frida", "cynject",
                        "libcycript", "pspawn", "libsparkapplist"]
    /// مسارات أدوات التعديل. لا تظهر في جهاز نظيف
    static let marks = ["/Library/MobileSubstrate", "/var/jb", "/usr/lib/TweakInject",
                        "/Library/Frida", "/usr/lib/frida", "/Applications/Sileo.app",
                        "/Applications/Cydia.app", "/Applications/Zebra.app", "/var/lib/undecimus"]

    /// صورة محمّلة في العملية: مكتبة حقن إذا كان اسمها من المعروفة
    static func suspect(_ path: String) -> Reason? {
        let p = path.lowercased()
        return hooks.first(where: p.contains).map(Reason.hook)
    }

    /// الفحص. فارغ: التطبيق كما نُشر. أثناء التطوير لا نفحص، ويمكن محاكاته بوسيطة للتجربة
    static func check() -> Reason? {
        #if DEBUG
        return forced
        #else
        return scan()
        #endif
    }

    private static func scan() -> Reason? {
        for i in 0..<_dyld_image_count() {
            guard let c = _dyld_get_image_name(i) else { continue }
            if let r = suspect(String(cString: c)) { return r }
        }
        if let m = marks.first(where: FileManager.default.fileExists(atPath:)) { return .path(m) }
        if watched() { return .watched }
        return nil
    }

    /// أداة تتبّع متصلة بالعملية الآن
    private static func watched() -> Bool {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&mib, 4, &info, &size, nil, 0) == 0 else { return false }
        return (info.kp_proc.p_flag & P_TRACED) != 0
    }

    #if DEBUG
    static var forced: Reason? {
        #if targetEnvironment(simulator)
        return ProcessInfo.processInfo.arguments.contains("-tamper") ? .hook("tweakinject") : nil
        #else
        return nil
        #endif
    }
    #endif
}

/// شاشة التوقّف: تملأ كل شيء، ولا تترك بابًا إلى الوثائق
struct TamperBlock: View {
    var body: some View {
        ZStack {
            Ink.wine.ignoresSafeArea()
            VStack(spacing: 22) {
                Spacer()
                Image(systemName: "exclamationmark.shield.fill").font(.system(size: 66)).foregroundStyle(Ink.gilt)
                Text(L("هذا التطبيق تم تعديله")).font(.title.weight(.bold)).foregroundStyle(.white)
                VStack(spacing: 14) {
                    Text(L("نسخة خزنة هذه ليست كما نُشرت: أُضيف إليها ما ليس منها. حمايةً لوثائقك، أوقفنا التطبيق ولم نفتح أيًّا منها."))
                    Text(L("أعد تثبيت نسخة نظيفة من خزنة، أو أزل التعديل، فيعمل كل شيء كالمعتاد. وثائقك المحفوظة لا تُمسّ."))
                }
                .font(.body).foregroundStyle(.white.opacity(0.9)).multilineTextAlignment(.center)
                .frame(maxWidth: 330).fixedSize(horizontal: false, vertical: true)
                Spacer()
                VStack(spacing: 6) {
                    Text(L("للمساعدة، تواصل مع:")).font(.footnote).foregroundStyle(.white.opacity(0.7))
                    Text(ltr("dh4hr1.com")).font(.callout.weight(.semibold)).foregroundStyle(Ink.gilt)
                }
                .padding(.bottom, 24)
            }
            .padding(.horizontal, 28)
        }
        .environment(\.layoutDirection, Lingo.flow)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L("هذا التطبيق تم تعديله. أعد تثبيت نسخة نظيفة من خزنة ليعمل كالمعتاد."))
        .accessibilityIdentifier("tamper")
    }
}
