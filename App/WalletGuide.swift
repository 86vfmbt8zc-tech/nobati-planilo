import SwiftUI
import UIKit

/// محفظة أبل لا تقبل إلا بطاقة وقّعتها الشركة، أو بطاقة تصنعها أنت داخلها من iOS 27.
/// هذه الصفحة تجهّز لك الاثنتين: ملف الشركة بلمسة، أو الخانات والرمز جاهزة للنسخ
struct WalletGuide: View {
    let doc: Doc
    let flight: Flight
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var copied = ""

    private var code: DocCode? { doc.codes?.first { c in BoardingCode.parse(c.text)?.flights.contains { $0.from == flight.from && $0.to == flight.to } ?? false } }
    private var cells: [(String, String)] {
        var l = [(L("العنوان"), flight.fromCity + " – " + flight.toCity)]
        if let d = flight.depart { l.append((L("التاريخ والوقت"), L("%1$@، %2$@", dayText(d, flight.start?.tz), hourText(d, flight.start?.tz)))) }
        if !flight.number.isEmpty { l.append((L("رقم الرحلة"), flight.number)) }
        if !flight.seat.isEmpty { l.append((L("المقعد"), flight.seat)) }
        if !doc.holder.isEmpty { l.append((L("المسافر"), doc.holder)) }
        if !doc.number.isEmpty { l.append((L("رقم الحجز"), doc.number)) }
        return l
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    row(1, L("سجّل للرحلة من موقع الشركة أو تطبيقها."))
                    row(2, L("إذا أعطتك بطاقة لمحفظة أبل فشاركها إلى خزنة."))
                    row(3, L("يظهر هنا زر «أضف إلى محفظة أبل»، وتبقى نسخة منها عندك."))
                } header: { Text(L("بطاقة الشركة نفسها")) } footer: { Text(L("أبل لا تقبل إلا بطاقة وقّعتها الشركة، فلا يستطيع أي تطبيق أن يصنعها بدلها.")) }
                Section {
                    row(1, L("افتح المحفظة والمس + ثم «إنشاء بطاقة»، واختر أن تصنعها يدويًا بقالب «حدث»."))
                    row(2, L("انسخ إليها هذه الخانات:"))
                    ForEach(cells, id: \.0) { c in
                        Button {
                            UIPasteboard.general.setItems([[UIPasteboard.typeAutomatic: c.1]], options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(600)])
                            withAnimation { copied = c.0 }
                            tap(.light)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 1) { Text(c.0).font(.footnote).foregroundStyle(.secondary); Text(c.1).foregroundStyle(.primary) }
                                Spacer()
                                Image(systemName: copied == c.0 ? "checkmark" : "doc.on.doc").foregroundStyle(copied == c.0 ? Color.green : Color.accentColor)
                            }
                        }
                        .accessibilityHint(L("نسخ"))
                    }
                    if let code, let im = CodeArt.image(code)?.pngData() {
                        row(3, L("المحفظة تقرأ الرمز بالكاميرا: افتحه على شاشة أخرى أو اطبعه، ثم صوّره."))
                        Button { Native.share(im, name: L("رمز بطاقة الصعود") + ".png") } label: { Label(L("أرسل الرمز إلى شاشة أخرى"), systemImage: "square.and.arrow.up") }
                    } else { row(3, L("رمز بطاقة الصعود يأتيك بعد التسجيل للرحلة. أضفه إلى التذكرة أولًا.")) }
                    Button { if let u = URL(string: "shoebox://") { openURL(u) } } label: { Label(L("افتح المحفظة"), systemImage: "wallet.pass") }
                } header: { Text(L("أو اصنعها أنت، من iOS 27")) } footer: { Text(L("بطاقة تصنعها بيدك لا تتغيّر وحدها إذا تغيّرت البوابة. بطاقتك في خزنة تبقى هي المحدّثة.")) }
            }
            .navigationTitle(L("محفظة أبل")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("تم")) { dismiss() } } }
        }
    }
    private func row(_ n: Int, _ t: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(digits(n)).font(.subheadline.bold()).foregroundStyle(Color(.systemBackground)).frame(width: 24, height: 24).background(Color.accentColor, in: Circle())
            Text(t)
        }
    }
}
