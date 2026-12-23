import PhotosUI
import SwiftUI

/// يوم السفر ساعة بساعة، والبوابة، ومن يرافقك إليها
struct DayPlan: View {
    @ObservedObject private var day = FlightDay.shared
    @Environment(\.openURL) private var openURL
    let up: Upcoming
    @State private var typing = false
    @State private var typed = ""
    @State private var note: String?
    @State private var gallery = false
    @State private var photo: PhotosPickerItem?
    @State private var reading = false

    /// ما نعرفه من المطار يخص الرحلة التي نتابعها فقط
    private var mine: Bool { day.next?.key == up.key }
    private var state: FlightState { (mine ? day.live : Live()).state(up) }
    private var left: TimeInterval { state.depart.timeIntervalSinceNow }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("يوم السفر").font(.headline).padding(.horizontal, 4)
            if left < Island.lead, state.arrive > Date() {
                TimelineView(.periodic(from: .now, by: 30)) { t in
                    FlightCard(a: up.facts, s: state, t: t.date).padding(16)
                        .background(Gold.ground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                }
                .accessibilityIdentifier("day-card")
            }
            if mine, left < Island.lead, left > 0, Island.allowed, !Island.running {
                Button { Task { await day.showAgain() } } label: { Label("أظهرها في الجزيرة", systemImage: "sparkles.rectangle.stack").frame(maxWidth: .infinity, minHeight: 34) }
                    .buttonStyle(.bordered).buttonBorderShape(.roundedRectangle(radius: 14))
            }
            VStack(spacing: 0) {
                ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                    if i > 0 { Divider().padding(.leading, 56) }
                    row(s)
                }
            }
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            if mine, left < 86400, left > 0 { gate }
            company
        }
        .alert("رقم البوابة", isPresented: $typing) {
            TextField("مثال: 12", text: $typed).textInputAutocapitalization(.characters).autocorrectionDisabled()
            Button("حفظ") { let g = String(typed.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(5)); if !g.isEmpty { put(Board.Row(gate: g)) } }
            Button("إلغاء", role: .cancel) {}
        }
        .alert("خزنة", isPresented: Binding(get: { note != nil }, set: { if !$0 { note = nil } })) { Button("حسنًا") {} } message: { Text(note ?? "") }
        .photosPicker(isPresented: $gallery, selection: $photo, matching: .images)
        .onChange(of: photo) { _, p in
            guard let p else { return }
            photo = nil
            Task { if let d = try? await p.loadTransferable(type: Data.self), let im = UIImage(data: d) { await look(im) } }
        }
    }

    // MARK: الساعات

    private struct Step { var icon: String; var name: String; var at: Date; var zone: TimeZone? }
    private var steps: [Step] {
        let s = state, z = up.flight.start?.tz
        var l = [Step(icon: "sparkles.rectangle.stack", name: "تظهر الرحلة في الجزيرة", at: s.depart.addingTimeInterval(-Island.lead), zone: z)]
        if mine, let g = s.leave, day.follow { l.append(Step(icon: day.ride == .car ? "car.fill" : "tram.fill", name: "انطلق إلى المطار", at: g, zone: nil)) }
        l.append(Step(icon: "suitcase.rolling.fill", name: "كن في المطار", at: s.depart.addingTimeInterval(-FlightNow.ahead), zone: z))
        l.append(Step(icon: "figure.walk", name: s.gate.isEmpty ? "امشِ إلى البوابة" : "امشِ إلى البوابة " + ltr(digits(s.gate)), at: s.board.addingTimeInterval(-FlightNow.walk), zone: z))
        l.append(Step(icon: "door.right.hand.open", name: "الصعود إلى الطائرة", at: s.board, zone: z))
        l.append(Step(icon: "airplane.departure", name: "الإقلاع", at: s.depart, zone: z))
        return l.sorted { $0.at < $1.at }
    }
    private func row(_ s: Step) -> some View {
        let gone = s.at < Date()
        return HStack(spacing: 14) {
            Image(systemName: s.icon).foregroundStyle(Color.accentColor).frame(width: 28)
            Text(s.name)
            Spacer(minLength: 6)
            Text(hourText(s.at, s.zone)).monospacedDigit().foregroundStyle(.secondary)
        }
        .opacity(gone ? 0.45 : 1)
        .padding(.horizontal, 14).frame(minHeight: 46)
        .accessibilityElement(children: .combine)
    }

    // MARK: البوابة

    private var gate: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Image(systemName: "signpost.right.fill").foregroundStyle(Color.accentColor).frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.gate.isEmpty ? "البوابة لم تُعلن بعد" : "البوابة " + ltr(digits(state.gate)))
                    Text(source).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer(minLength: 6)
                if day.asking || reading { ProgressView() } else if Board.has(up.flight.from) {
                    Button { Task { await day.refresh(quiet: true) } } label: { Image(systemName: "arrow.clockwise").frame(width: 44, height: 44) }.accessibilityLabel("اسأل المطار الآن")
                }
            }
            .padding(.leading, 14).padding(.trailing, 6).frame(minHeight: 58)
            Divider().padding(.leading, 56)
            Menu {
                if Native.canShoot { Button("بالكاميرا", systemImage: "camera") { Task { if let im = await Native.shoot() { await look(im) } } } }
                Button("من الصور", systemImage: "photo") { gallery = true }
            } label: { action("اقرأ شاشة المطار", "text.viewfinder") }
            Divider().padding(.leading, 56)
            Button { typed = state.gate; typing = true } label: { action("اكتب رقم البوابة", "keyboard") }
        }
        .buttonStyle(.plain)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
    private var source: String {
        if day.missed { return "رحلتك ليست في لوحة المطار بعد" }
        if let t = state.at { return "آخر تحديث " + hourText(t, nil) }
        return Board.has(up.flight.from) ? "نسأل المطار عنها يوم السفر" : "صوّر شاشة المغادرة ونجد رحلتك فيها"
    }
    private func action(_ t: String, _ icon: String) -> some View {
        HStack(spacing: 14) { Image(systemName: icon).frame(width: 28); Text(t); Spacer() }
            .foregroundStyle(Color.accentColor).padding(.horizontal, 14).frame(minHeight: 50).contentShape(Rectangle())
    }
    private func put(_ r: Board.Row) { Task { await day.take(r); haptic(.success) } }
    private func look(_ im: UIImage) async {
        reading = true
        defer { reading = false }
        let l = await DocReader.boxes(im)
        guard let r = Board.photo(l, up.flight), !r.gate.isEmpty else { note = "لم نجد رحلتك " + ltr(up.flight.number) + " وبوابتها في هذه الصورة. صوّر الشاشة من قريب بحيث يظهر سطرها كاملًا."; return }
        put(r)
    }

    // MARK: المرافقة

    private var company: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(spacing: 0) {
                Toggle(isOn: Binding(get: { day.follow && !day.denied }, set: { on in if on, day.denied { openURL(URL(string: UIApplication.openSettingsURLString)!) } else { day.setFollow(on) } })) {
                    HStack(spacing: 14) { Image(systemName: "location.fill").foregroundStyle(Color.accentColor).frame(width: 28); Text("رافقني إلى البوابة") }
                }
                .padding(.horizontal, 14).frame(minHeight: 54)
                .accessibilityIdentifier("follow")
                if day.follow, day.allowed {
                    Divider().padding(.leading, 56)
                    HStack {
                        Text("إلى المطار").padding(.leading, 42)
                        Spacer()
                        Picker("إلى المطار", selection: $day.ride) { ForEach(Ride.allCases) { Text($0.name).tag($0) } }.labelsHidden()
                    }
                    .padding(.horizontal, 14).frame(minHeight: 50)
                }
            }
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            Text(day.denied ? "الموقع مقفل لتطبيق خزنة. شغّله من إعدادات الهاتف." : Board.has(up.flight.from)
                 ? "يعرف التطبيق وصولك إلى المطار فيقول لك بوابتك، ومتى يبدأ الصعود، وكل تغيير في الموعد. يعمل يوم السفر فقط. موقعك يبقى في هاتفك، وخرائط أبل وحدها تحسب به الطريق."
                 : "يعرف التطبيق وصولك إلى المطار ويذكّرك بالبوابة والصعود. يعمل يوم السفر فقط. موقعك يبقى في هاتفك، وخرائط أبل وحدها تحسب به الطريق.")
                .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 14)
        }
    }
}
