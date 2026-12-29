import PhotosUI
import SwiftUI

/// يوم السفر ساعة بساعة، والبوابة، ومن يرافقك إليها
struct DayPlan: View {
    @ObservedObject private var day = FlightDay.shared
    @ObservedObject private var wake = Waker.shared
    @Environment(\.openURL) private var openURL
    let up: Upcoming
    var sky: () -> Void = {}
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
    private var shown: Bool { Date() > Island.begin(state) }
    private var air: Sky? { FlightNow(state) == .air ? (mine ? day.live : Live()).sky(up) : nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L("يوم السفر")).font(.headline).padding(.horizontal, 4)
            if shown, state.arrive > Date() {
                TimelineView(.periodic(from: .now, by: 30)) { t in
                    FlightCard(a: up.facts, s: { var s = state; s.sky = air; return s }(), t: t.date).padding(16)
                        .background(Gold.ground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                }
                .contentShape(Rectangle())
                .onTapGesture { if air != nil { sky() } }
                .accessibilityIdentifier("day-card")
            }
            SkyCard(up: up, sky: air, open: sky)
            if Terminal.has(up.flight.from), left > 0 { AirportMapCard(up: up) }
            if mine, shown, left > 0, Island.allowed, !Island.running {
                Button { Task { await day.showAgain() } } label: { Label(L("أظهرها في الجزيرة"), systemImage: "sparkles.rectangle.stack").frame(maxWidth: .infinity, minHeight: 34) }
                    .glassy()
            }
            VStack(spacing: 0) {
                ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                    if i > 0 { Divider().padding(.leading, 56) }
                    row(s)
                }
            }
            .panel(16)
            if left > 0 { alarm }
            if mine, left < 86400, left > 0 { gate }
            company
        }
        .alert(L("رقم البوابة"), isPresented: $typing) {
            TextField(L("مثال: 12"), text: $typed).textInputAutocapitalization(.characters).autocorrectionDisabled()
            Button(L("حفظ")) { let g = String(typed.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(5)); if !g.isEmpty { put(Board.Row(gate: g)) } }
            Button(L("إلغاء"), role: .cancel) {}
        }
        .alert(L("خزنة"), isPresented: Binding(get: { note != nil }, set: { if !$0 { note = nil } })) { Button(L("حسنًا")) {} } message: { Text(note ?? "") }
        .alert(L("المنبه مقفل"), isPresented: $wake.refused) {
            Button(L("افتح الإعدادات")) { openURL(URL(string: UIApplication.openSettingsURLString)!) }
            Button(L("إلغاء"), role: .cancel) {}
        } message: { Text(L("اسمح لتطبيق خزنة بالمنبهات من إعدادات الهاتف.")) }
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
        var l = [Step(icon: "sparkles.rectangle.stack", name: L("تظهر الرحلة في الجزيرة"), at: Island.begin(s), zone: z)]
        if let g = leave { l.append(Step(icon: day.ride == .car ? "car.fill" : "bus.fill", name: up.rail == nil ? L("انطلق إلى المطار") : L("انطلق إلى محطة %@", up.rail!.fromCity), at: g, zone: nil)) }
        if let r = up.rail, let a = r.depart {
            l.append(Step(icon: "tram.fill", name: L("القطار إلى %@", r.toCity), at: a, zone: r.start?.tz))
            if let b = r.arrive { l.append(Step(icon: "mappin.circle.fill", name: L("تصل إلى %@", r.toCity), at: b, zone: r.end?.tz)) }
        }
        l.append(Step(icon: "suitcase.rolling.fill", name: L("كن في المطار"), at: s.ready, zone: z))
        l.append(Step(icon: "figure.walk", name: s.gate.isEmpty ? L("امشِ إلى البوابة") : L("امشِ إلى البوابة %@", ltr(digits(s.gate))), at: s.board.addingTimeInterval(-FlightNow.walk), zone: z))
        l.append(Step(icon: "door.right.hand.open", name: L("الصعود إلى الطائرة"), at: s.board, zone: z))
        l.append(Step(icon: "airplane.departure", name: L("الإقلاع"), at: s.depart, zone: z))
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

    // MARK: وقت الانطلاق والمنبه

    private var leave: Date? { mine && day.follow ? state.leave : nil }

    private var alarm: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(spacing: 0) {
                if let g = leave {
                    let on = wake.before != nil && wake.at != nil
                    Toggle(isOn: Binding(get: { on }, set: { x in Task { await wake.set(x ? 60 : nil, leave: g, up); if x, !wake.refused { haptic(.success) } } })) {
                        HStack(spacing: 14) {
                            Image(systemName: "alarm.fill").foregroundStyle(Color.accentColor).frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L("منبه السفر"))
                                Text(on ? L("يرن %@", hourText(wake.at!, nil)) : L("لمسة واحدة، قبل انطلاقك بساعة")).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.horizontal, 14).frame(minHeight: 60).accessibilityIdentifier("wake")
                    if on {
                        Divider().padding(.leading, 56)
                        HStack {
                            Text(L("متى يرن")).padding(.leading, 42)
                            Spacer()
                            Picker(L("متى يرن"), selection: Binding(get: { wake.before ?? 60 }, set: { m in Task { await wake.set(m, leave: g, up) } })) { ForEach(Waker.choices, id: \.self) { Text(Waker.name($0)).tag($0) } }.labelsHidden()
                        }
                        .padding(.horizontal, 14).frame(minHeight: 50)
                    }
                } else {
                    Button { if day.denied { openURL(URL(string: UIApplication.openSettingsURLString)!) } else { day.setFollow(true) } } label: { action(L("احسب متى أنطلق من مكاني"), "clock.arrow.circlepath") }
                        .buttonStyle(.plain).accessibilityIdentifier("reckon")
                }
            }
            .panel(16)
            if leave != nil {
                Text(left > 36 * 3600 ? L("وقت الانطلاق تقدير من مكانك الآن. يتحدّث وحده يوم السفر، والمنبه يتبعه.") : L("إذا تغيّر الطريق أو الموعد تحرّك المنبه معه."))
                    .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 14)
            }
        }
    }

    // MARK: البوابة

    private var gate: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Image(systemName: "signpost.right.fill").foregroundStyle(Color.accentColor).frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.gate.isEmpty ? L("البوابة لم تُعلن بعد") : L("البوابة %@", ltr(digits(state.gate))))
                    Text(source).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer(minLength: 6)
                if day.asking || reading { ProgressView().padding(.trailing, 12) }
            }
            .padding(.leading, 14).padding(.trailing, 6).frame(minHeight: 58)
            Divider().padding(.leading, 56)
            Menu {
                if Native.canShoot { Button(L("بالكاميرا"), systemImage: "camera") { Task { if let im = await Native.shoot() { await look(im) } } } }
                Button(L("من الصور"), systemImage: "photo") { gallery = true }
            } label: { action(L("اقرأ شاشة المطار"), "text.viewfinder") }
            Divider().padding(.leading, 56)
            Button { typed = state.gate; typing = true } label: { action(L("اكتب رقم البوابة"), "keyboard") }
        }
        .buttonStyle(.plain)
        .panel(16)
    }
    private var source: String {
        if day.missed { return L("رحلتك ليست في لوحة المطار بعد") }
        if let t = state.at { return L("تتحدّث وحدها، آخر مرة %@", hourText(t, nil)) }
        return Board.has(up.flight.from) ? L("نسأل المطار عنها وحدنا يوم السفر") : L("صوّر شاشة المغادرة ونجد رحلتك فيها")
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
        guard let r = Board.photo(l, up.flight), !r.gate.isEmpty else { note = L("لم نجد رحلتك %@ وبوابتها في هذه الصورة. صوّر الشاشة من قريب بحيث يظهر سطرها كاملًا.", ltr(up.flight.number)); return }
        put(r)
    }

    // MARK: المرافقة

    private var company: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(spacing: 0) {
                Toggle(isOn: Binding(get: { day.follow && !day.denied }, set: { on in if on, day.denied { openURL(URL(string: UIApplication.openSettingsURLString)!) } else { day.setFollow(on) } })) {
                    HStack(spacing: 14) { Image(systemName: "location.fill").foregroundStyle(Color.accentColor).frame(width: 28); Text(L("رافقني إلى البوابة")) }
                }
                .padding(.horizontal, 14).frame(minHeight: 54)
                .accessibilityIdentifier("follow")
                if day.follow, day.allowed {
                    Divider().padding(.leading, 56)
                    HStack {
                        Text(up.rail == nil ? L("إلى المطار") : L("إلى المحطة")).padding(.leading, 42)
                        Spacer()
                        Picker(L("إلى المطار"), selection: $day.ride) { ForEach(Ride.allCases) { Text($0.name).tag($0) } }.labelsHidden()
                    }
                    .padding(.horizontal, 14).frame(minHeight: 50)
                }
            }
            .panel(16)
            Text(day.denied ? L("الموقع مقفل لتطبيق خزنة. شغّله من إعدادات الهاتف.") : Board.has(up.flight.from)
                 ? L("يعرف التطبيق وصولك إلى المطار فيقول لك بوابتك، ومتى يبدأ الصعود، وكل تغيير في الموعد. يعمل يوم السفر فقط. موقعك يبقى في هاتفك، وخرائط أبل وحدها تحسب به الطريق.")
                 : L("يعرف التطبيق وصولك إلى المطار ويذكّرك بالبوابة والصعود. يعمل يوم السفر فقط. موقعك يبقى في هاتفك، وخرائط أبل وحدها تحسب به الطريق."))
                .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 14)
        }
    }
}
