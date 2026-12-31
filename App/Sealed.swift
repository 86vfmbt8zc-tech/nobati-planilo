import CryptoKit
import SwiftUI

/// نسخة مشفّرة: لا يفتحها إلا تطبيق خزنة على هاتف آخر ومعه الرمز، وللقراءة فقط، وإلى أجل
enum Sealed {
    static let ext = "khzn"
    enum Life: Int, CaseIterable, Identifiable {
        case hour = 3600, day = 86400, week = 604800
        var id: Int { rawValue }
        var title: String { self == .hour ? L("ساعة") : self == .day ? L("يوم") : L("أسبوع") }
    }
    struct Inside: Codable { var name: String; var until: Date; var pdf: Data }
    struct Made: Identifiable { let id = UUID(); let file: Data, name: String, code: String, until: Date }
    enum Failure: Error { case notOurs, wrongCode, over }

    private static let magic = Data("KHZS1".utf8)
    /// ستة عشر رقمًا: لا يُخمَّن، ويُكتب على أي لوحة مفاتيح
    static func fresh() -> String { String((0..<16).map { _ in Character(String(Int.random(in: 0...9))) }) }
    static func show(_ c: String) -> String { digits(stride(from: 0, to: c.count, by: 4).map { String(c.dropFirst($0).prefix(4)) }.joined(separator: " ")) }
    static func clean(_ s: String) -> String { String(s.compactMap { $0.wholeNumberValue.flatMap { (0...9).contains($0) ? Character(String($0)) : nil } }.prefix(16)) }

    static func make(_ pdf: Data, name: String, life: Life, code: String = fresh(), now: Date = Date()) throws -> Made {
        let e = PropertyListEncoder(), salt = Data((0..<16).map { _ in UInt8.random(in: 0...255) }), until = now.addingTimeInterval(Double(life.rawValue))
        e.outputFormat = .binary
        let box = try AES.GCM.seal(e.encode(Inside(name: name, until: until, pdf: pdf)), using: SymmetricKey(data: Backup.derive(code, salt: salt)), authenticating: magic)
        return Made(file: magic + salt + box.combined!, name: name, code: code, until: until)
    }
    static func open(_ d: Data, code: String, now: Date = Date()) throws -> Inside {
        let d = Data(d)
        guard d.count > 60, d.prefix(5) == magic else { throw Failure.notOurs }
        guard let box = try? AES.GCM.SealedBox(combined: Data(d[21...])),
              let plain = try? AES.GCM.open(box, using: SymmetricKey(data: Backup.derive(clean(code), salt: Data(d[5..<21]))), authenticating: magic),
              let i = try? PropertyListDecoder().decode(Inside.self, from: plain) else { throw Failure.wrongCode }
        guard i.until > now else { throw Failure.over }
        return i
    }
}

/// الرمز بعد التشفير: يُرسل وحده، لا مع الملف
struct CodeCard: View {
    let made: Sealed.Made
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.shield.fill").font(.system(size: 40)).foregroundStyle(Color.accentColor).padding(.top, 26)
            Text(L("النسخة مشفّرة")).font(.title3.weight(.semibold))
            Text(Sealed.show(made.code)).font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).environment(\.layoutDirection, .leftToRight).textSelection(.enabled).accessibilityIdentifier("sealed-code")
            Text(L("أرسل الملف، ثم أرسل هذا الرمز في رسالة أخرى أو قله بالهاتف. بلا الرمز لا يفتحها أحد.")).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Spacer(minLength: 0)
            VStack(spacing: 10) {
                Button { Native.share(made.file, name: L("%@ مشفّرة", made.name) + "." + Sealed.ext) } label: { Label(L("أرسل الملف"), systemImage: "square.and.arrow.up").font(.headline).frame(maxWidth: .infinity, minHeight: 36) }.glassyMain()
                Button {
                    UIPasteboard.general.string = Sealed.show(made.code)
                    haptic(.success)
                    withAnimation { copied = true }
                } label: { Label(copied ? L("نُسخ الرمز") : L("انسخ الرمز"), systemImage: copied ? "checkmark" : "doc.on.doc").frame(maxWidth: .infinity, minHeight: 44) }
            }
        }
        .padding(.horizontal, 22).padding(.bottom, 14)
    }
}

/// وصلك ملف مشفّر: تكتب الرمز، فتراه ولا تأخذه
struct SealedOpen: View {
    let data: Data
    @Environment(\.dismiss) private var dismiss
    @State private var code = ""
    @State private var note: String?
    @State private var busy = false
    @FocusState private var typing: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Image(systemName: "envelope.badge.shield.half.filled.fill").font(.system(size: 54)).symbolRenderingMode(.hierarchical).foregroundStyle(Color.accentColor).padding(.top, 34)
                Text(L("وصلتك وثيقة مشفّرة")).font(.title2.weight(.bold))
                Text(L("اكتب الرمز الذي أعطاك إياه صاحبها. تراها هنا فقط، ولا تُحفظ في هاتفك.")).foregroundStyle(.secondary).multilineTextAlignment(.center)
                // ما يُكتب يبقى كما كُتب، ونعرضه نحن أربعة أربعة. تغييره أثناء الكتابة يُسقط أرقامًا
                TextField("", text: $code)
                    .keyboardType(.numberPad).font(.system(size: 25)).foregroundStyle(.clear).tint(.clear).multilineTextAlignment(.center)
                    .focused($typing).accessibilityLabel(L("الرمز")).accessibilityIdentifier("sealed-field")
                    .padding(.vertical, 16).frame(maxWidth: .infinity)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay {
                        let c = Sealed.clean(code), rest = String(repeating: "0", count: 16 - c.count)
                        let all = Sealed.show(c + rest), n = c.count + max(0, (c.count - 1) / 4)
                        (Text(all.prefix(n)) + Text(all.dropFirst(n)).foregroundColor(.secondary.opacity(0.35)))
                            .font(.system(size: 25, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 12)
                            .environment(\.layoutDirection, .leftToRight).allowsHitTesting(false).accessibilityHidden(true)
                    }
                    .onChange(of: code) { _, v in if !v.isEmpty { note = nil }; if Sealed.clean(v).count == 16, !busy { Task { await open() } } }
                if let note { Text(note).font(.footnote).foregroundStyle(.red).multilineTextAlignment(.center) }
                if busy { ProgressView() }
                Spacer()
            }
            .padding(.horizontal, 24)
            .background(Color(.systemGroupedBackground))
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("إغلاق")) { dismiss() } } }
            .task { typing = true }
        }
    }
    private func open() async {
        busy = true
        defer { busy = false }
        let d = data, c = code
        let r = await Task.detached(priority: .userInitiated) { Result { try Sealed.open(d, code: c) } }.value
        switch r {
        case .success(let i):
            let l = await Task.detached(priority: .userInitiated) { Paper.images(i.pdf, limit: 30, side: 2200) }.value
            guard !l.isEmpty else { note = L("تعذّر فتح الملف."); return }
            haptic(.success)
            typing = false
            HandOver.shared.receive(l)
            dismiss()
        case .failure(let e):
            haptic(.error)
            code = ""
            switch e {
            case Sealed.Failure.over: note = L("انتهت مدة هذه النسخة. اطلب من صاحبها نسخة أخرى.")
            case Sealed.Failure.notOurs: note = L("هذا الملف ليس من خزنة.")
            default: note = L("الرمز غير صحيح.")
            }
        }
    }
}
