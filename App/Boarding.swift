import PhotosUI
import SwiftUI

/// بعد التسجيل للرحلة: صورة أو ملف فيه بطاقة الصعود، فيدخل الرمز والمقعد إلى التذكرة نفسها
struct BoardingAdder: ViewModifier {
    @EnvironmentObject private var vault: Vault
    @Binding var shown: Bool
    let id: UUID
    @State private var files = false
    @State private var gallery = false
    @State private var photo: PhotosPickerItem?
    @State private var busy = false
    @State private var note: String?

    func body(content: Content) -> some View {
        content
            .confirmationDialog("بطاقة الصعود", isPresented: $shown, titleVisibility: .visible) {
                if Native.canScan { Button("صوّرها بالكاميرا") { Task { if let im = await Native.scan().first { await read(images: [im], file: nil) } } } }
                Button("من الصور") { gallery = true }
                Button("من الملفات") { files = true }
                Button("إلغاء", role: .cancel) {}
            } message: { Text("تأخذها من شركة الطيران بعد التسجيل للرحلة.") }
            .photosPicker(isPresented: $gallery, selection: $photo, matching: .images)
            .onChange(of: photo) { _, p in
                guard let p else { return }
                photo = nil
                Task { if let d = try? await p.loadTransferable(type: Data.self), let im = UIImage(data: d) { await read(images: [im], file: nil) } else { note = "تعذّرت قراءة الصورة." } }
            }
            .fileImporter(isPresented: $files, allowedContentTypes: [.pdf, .image]) { r in
                guard case .success(let u) = r else { return }
                let open = u.startAccessingSecurityScopedResource()
                defer { if open { u.stopAccessingSecurityScopedResource() } }
                guard let d = try? Data(contentsOf: u) else { note = "تعذّر فتح الملف."; return }
                Task { if let im = UIImage(data: d) { await read(images: [im], file: nil) } else { await read(images: Paper.images(d, limit: 4, side: 2400), file: d) } }
            }
            .overlay { if busy { ProgressView().controlSize(.large).padding(26).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous)) } }
            .alert("خزنة", isPresented: Binding(get: { note != nil }, set: { if !$0 { note = nil } })) { Button("حسنًا") {} } message: { Text(note ?? "") }
    }

    private func read(images: [UIImage], file: Data?) async {
        busy = true
        defer { busy = false }
        let r = await DocReader.read(images, hint: .ticket, text: file.map(Paper.text) ?? [])
        guard var d = vault.docs.first(where: { $0.id == id }) else { return }
        switch Boarding.merge(r, into: &d) {
        case .none: note = "لم نجد رمز بطاقة الصعود في هذه الصورة. جرّب صورة أوضح يظهر فيها الرمز كاملًا."
        case .some(false): note = "هذه بطاقة صعود لرحلة أخرى، لا لهذه التذكرة."
        case .some(true):
            let extra = file ?? Paper.pdf(images)
            let all = (try? Data(contentsOf: vault.url(d))).flatMap { Paper.merge($0, extra) }
            if vault.put(d, pdf: all, cover: nil) { haptic(.success) }
        }
    }
}

enum Boarding {
    /// فارغ: لا رمز. خطأ: لرحلة أخرى. صحيح: أُضيف
    static func merge(_ r: Reading, into d: inout Doc) -> Bool? {
        let codes = r.codes.filter { BoardingCode.parse($0.text) != nil }
        guard !codes.isEmpty else { return nil }
        var hit = false
        for f in r.flights {
            guard let i = d.flights?.firstIndex(where: { $0.from == f.from && $0.to == f.to && same($0, f) }) else { continue }
            hit = true
            if !f.seat.isEmpty { d.flights![i].seat = f.seat }
            if !f.gate.isEmpty { d.flights![i].gate = f.gate }
            if let b = f.boarding { d.flights![i].boarding = b }
        }
        guard hit else { return false }
        d.codes = (d.codes ?? []).filter { !codes.contains($0) } + codes
        return true
    }
    /// اليوم نفسه بتوقيت مطار الإقلاع. ما لا نعرف تاريخه نقبله
    private static func same(_ a: Flight, _ b: Flight) -> Bool {
        guard let x = a.depart, let y = b.depart else { return true }
        var c = Calendar(identifier: .gregorian)
        c.timeZone = a.start?.tz ?? .current
        return c.isDate(x, inSameDayAs: y)
    }
}
