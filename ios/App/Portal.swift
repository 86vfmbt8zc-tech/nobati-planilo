import SwiftUI

// الإعدادات: رأس من القماش وعليه الشعار، وشريط تطبيقات أمين يتحرك، ثم أربعة أبواب.
// كل قسم يجيب على سؤال واحد، وتحته سطر يشرح ما يفعله

struct Portal: View {
    enum Part: String, CaseIterable { case alerts, places, looks, about
        var name: String {
            switch self {
            case .alerts: return tr("التنبيهات", "Alerts", "Hinweise", "Avvisi")
            case .places: return tr("الأماكن", "Places", "Orte", "Luoghi")
            case .looks: return tr("المظهر", "Look", "Aussehen", "Aspetto")
            case .about: return tr("عن ميقات", "About", "Info", "Info")
            }
        }
    }
    @Environment(\.dismiss) private var dismiss
    @AppStorage("lang") private var lang = Lang.ar.rawValue
    @State private var part = Part.first
    @Namespace private var line

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    head
                    Ribbon()
                    tabs
                    Group {
                        switch part {
                        case .alerts: AlertsPart()
                        case .places: PlacesPart()
                        case .looks: LooksPart()
                        case .about: AboutPart()
                        }
                    }
                    .padding(.horizontal, 16).padding(.top, 18).padding(.bottom, 40)
                    .id(part).transition(.opacity)
                }
                .id(lang)           // تغيّرت اللغة: يُرسم كل شيء من جديد، والتبويب يبقى نفسه
            }
            .background(Color(.systemGroupedBackground))
            .headless()
            .navigationTitle(tr("الإعدادات", "Settings", "Einstellungen", "Impostazioni")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1).accessibilityHidden(true) }
                ToolbarItem(placement: .topBarTrailing) { DoneButton { dismiss() } }
            }
        }
    }

    private var head: some View {
        VStack(spacing: 0) {
            LiveCrest(side: 124)
            Text(appName).font(.kufi(32, relativeTo: .title)).foregroundStyle(Ink.gilt)
            Text(tr("نوبات العمل والراتب", "Shifts and pay", "Schichten und Gehalt", "Turni e stipendio")).font(.subheadline).foregroundStyle(.white.opacity(0.92))
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .frame(maxWidth: .infinity).padding(.top, -38).padding(.bottom, 18)
        .background {
            Color.clear.overlay { Image("Cloth").resizable().scaledToFill() }
                .overlay { LinearGradient(colors: [.clear, .black.opacity(0.22)], startPoint: .center, endPoint: .bottom) }
                .clipped().padding(.top, -640)
        }
        .overlay(alignment: .bottom) { Rectangle().fill(Ink.gilt).frame(height: 2) }
        .accessibilityElement(children: .combine)
    }

    private var tabs: some View {
        HStack(spacing: 0) {
            ForEach(Part.allCases, id: \.self) { p in
                let on = p == part
                Button { tap(); withAnimation(.snappy(duration: 0.28)) { part = p } } label: {
                    Text(p.name).fontWeight(on ? .semibold : .regular).foregroundStyle(on ? .primary : .secondary).lineLimit(1).minimumScaleFactor(0.65)
                        .padding(.horizontal, 4).frame(maxWidth: .infinity, minHeight: 46)
                        .overlay(alignment: .bottom) { if on { Capsule().fill(Color.accentColor).frame(height: 3).padding(.horizontal, 12).matchedGeometryEffect(id: "line", in: line) } }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("part-" + p.rawValue).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.horizontal, 8)
        .background(alignment: .bottom) { Divider() }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}
private extension Portal.Part {
    static var first: Portal.Part {
        #if DEBUG
        if let p = UserDefaults.standard.string(forKey: "part").flatMap(Portal.Part.init) { return p }
        #endif
        return .alerts
    }
}

// MARK: الشريط المتحرك

/// بطاقة في الشريط. كلها من صنع أمين، ولا شعار هنا لجهة حقيقية
private struct House: Identifiable {
    let id: String, name: String, line: String, top: Color, low: Color
    static var all: [House] { [
        House(id: "HouseMinistry", name: tr("وزارة البرمجة والتعريب", "Ministry of Code and Arabization", "Ministerium für Code und Arabisierung", "Ministero del Codice e dell'Arabizzazione"), line: tr("برامج تتكلم العربية", "Software that speaks Arabic", "Software, die Arabisch spricht", "Programmi che parlano arabo"), top: Color(hex: 0x12684C), low: Color(hex: 0x07382A)),
        House(id: "HouseHolding", name: tr("الظاهري هولدينغز", "Dhahri Holdings", "Dhahri Holdings", "Dhahri Holdings"), line: tr("سيارات، عقارات، أصول رقمية", "Cars, property, digital assets", "Autos, Immobilien, digitale Werte", "Auto, immobili, beni digitali"), top: Color(hex: 0x1F359A), low: Color(hex: 0x0F1A62)),
        House(id: "HouseKhazna", name: tr("خزنة", "Khazna", "Khazna", "Khazna"), line: tr("وثائقك خلف وجهك", "Your documents, behind your face", "Deine Dokumente hinter deinem Gesicht", "I tuoi documenti, dietro il tuo volto"), top: Color(hex: 0x7E1218), low: Color(hex: 0x40040A)),
        House(id: "HouseAlpha", name: tr("ألفا", "Alpha", "Alpha", "Alpha"), line: tr("تطبيقات صُنعت باليد", "Apps made by hand", "Von Hand gemachte Apps", "App fatte a mano"), top: Color(hex: 0x3A3F4A), low: Color(hex: 0x15171C)),
        House(id: "HouseHisn", name: tr("حصن", "Hisn", "Hisn", "Hisn"), line: tr("الحاسوب من هاتفك", "Your computer, from your phone", "Dein Computer vom Handy aus", "Il computer dal telefono"), top: Color(hex: 0x604026), low: Color(hex: 0x2C1C10))
    ] }
}

/// البطاقات تمر من اليسار إلى اليمين بلا توقف. لا يُعاد رسمها، يتغيّر مكانها فقط
private struct Ribbon: View {
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.scenePhase) private var phase
    @State private var began = Date()
    private static let wide: CGFloat = 268, gap: CGFloat = 10, speed = 30.0

    var body: some View {
        Color(.secondarySystemGroupedBackground).frame(height: 112)
            .overlay(alignment: .leading) {
                TimelineView(.animation(paused: calm || Demo.still || phase != .active)) { t in Lane().equatable().offset(x: place(t.date)) }
            }
            .environment(\.layoutDirection, .leftToRight)
            .clipped().allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(House.all.map(\.name).joined(separator: comma))
    }
    private func place(_ d: Date) -> CGFloat {
        let lap = Double(Self.wide + Self.gap) * Double(House.all.count)
        return CGFloat(20 - 2 * lap + (max(0, d.timeIntervalSince(began)) * Self.speed).truncatingRemainder(dividingBy: lap))
    }

    private struct Lane: View, Equatable {
        nonisolated static func == (a: Lane, b: Lane) -> Bool { true }
        var body: some View {
            HStack(spacing: Ribbon.gap) { ForEach(0..<3, id: \.self) { _ in ForEach(House.all) { card($0) } } }.fixedSize()
        }
        private func card(_ h: House) -> some View {
            HStack(spacing: 11) {
                Image(h.id).resizable().frame(width: 62, height: 62)
                VStack(alignment: .leading, spacing: 2) {
                    Text(h.name).font(Lang.now == .ar ? .headline : .subheadline.weight(.semibold)).lineLimit(Lang.now == .ar ? 1 : 2)
                    Text(h.line).font(.footnote).foregroundStyle(.white.opacity(0.85)).lineLimit(1)
                }
                .minimumScaleFactor(0.62)
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white).padding(.horizontal, 12)
            .frame(width: Ribbon.wide, height: 86)
            .background(LinearGradient(colors: [h.top, h.low], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Ink.gilt.opacity(0.4), lineWidth: 1) }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .environment(\.layoutDirection, Lang.now.rtl ? .rightToLeft : .leftToRight)
        }
    }
}

// MARK: قطع الصفوف

/// قسم: عنوان، وصفوف في سطح واحد، وسطر يشرح
private struct Block<Rows: View>: View {
    let title: String
    var foot: String?
    @ViewBuilder var rows: Rows
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Heading(title)
            VStack(spacing: 0) { rows }.panel()
            if let foot { Text(foot).font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 6) }
        }
        .padding(.bottom, 24)
    }
}
private struct Split: View { var body: some View { Divider().padding(.leading, 67) } }

private struct Row<Tail: View>: View {
    let icon: String, title: String
    var note: String?
    @ViewBuilder var tail: Tail
    var body: some View {
        HStack(spacing: 13) {
            Badge(icon: icon)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let note { Text(note).font(.footnote).foregroundStyle(.secondary) }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            tail
        }
        .padding(.horizontal, 14).padding(.vertical, 10).frame(minHeight: 60).contentShape(Rectangle())
    }
}
private struct Switch: View {
    let icon: String, title: String
    @Binding var on: Bool
    var body: some View {
        Toggle(isOn: $on) { HStack(spacing: 13) { Badge(icon: icon); Text(title).multilineTextAlignment(.leading) } }
            .tint(.accentColor).padding(.horizontal, 14).padding(.vertical, 10).frame(minHeight: 60)
    }
}
/// خيارات قليلة متجاورة، والمختار بلون القماش
private struct Choice<T: Hashable>: View {
    let icon: String, title: String
    let list: [(T, String)]
    @Binding var pick: T
    @Namespace private var chip
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 13) { Badge(icon: icon); Text(title) }
            HStack(spacing: 6) {
                ForEach(Array(list.enumerated()), id: \.offset) { _, x in
                    let on = x.0 == pick
                    Button { guard !on else { return }; UISelectionFeedbackGenerator().selectionChanged(); withAnimation(.snappy(duration: 0.26)) { pick = x.0 } } label: {
                        Text(x.1).font(.subheadline.weight(on ? .semibold : .regular)).foregroundStyle(on ? Ink.gilt : .primary).lineLimit(1).minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity).frame(height: 38)
                            .background { if on { RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Hue.petrol.tone.top.color).matchedGeometryEffect(id: "chip", in: chip) } }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(4).background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
    }
}
private struct Go: View { var body: some View { Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) } }
private struct Tick: View {
    let on: Bool
    var body: some View { Image(systemName: on ? "checkmark.circle.fill" : "plus.circle").font(.title3).foregroundStyle(on ? Color.green : Color.secondary) }
}

// MARK: التنبيهات

private struct AlertsPart: View {
    @EnvironmentObject private var store: Store
    @ObservedObject private var commute = Commute.shared
    @State private var tested = false

    private func before(_ m: Int) -> String {
        let t = minutesText(m)
        return tr("قبل النوبة بـ \(t)", "\(t) before the shift", "\(t) vor der Schicht", "\(t) prima del turno")
    }

    var body: some View {
        VStack(spacing: 0) {
            Block(title: tr("الصباح", "Morning", "Morgens", "Mattina"), foot: tr("يرنّ وحده قبل كل نوبة صباح، ويتبعها إذا تغيّرت. وإذا كنت في مدينة أخرى أو كان الثلج يؤخّرك، يوقظك أبكر. ولإسكاته يومًا واحدًا افتح بطاقة ذلك اليوم.",
                    "Rings by itself before every morning shift and follows it if it changes. If you're in another town or snow slows you down, it wakes you earlier. To mute a single day, open that day's card.",
                    "Klingelt von selbst vor jeder Frühschicht und passt sich an, wenn sie sich ändert. Bist du in einer anderen Stadt oder hält dich Schnee auf, weckt er dich früher. Für einen einzelnen Tag schaltest du ihn auf der Karte des Tages stumm.",
                    "Suona da sola prima di ogni turno del mattino e lo segue se cambia. Se sei in un'altra città o la neve ti rallenta, ti sveglia prima. Per silenziarla un solo giorno, apri la scheda di quel giorno.")) {
                Switch(icon: "alarm.fill", title: tr("منبّه الاستيقاظ", "Wake-up alarm", "Wecker", "Sveglia"), on: $store.wakeOn)
                if store.wakeOn {
                    Split()
                    HStack(spacing: 12) {
                        round("minus", store.wakeMinutes > 30) { store.wakeMinutes -= 5 }
                        VStack(spacing: 0) {
                            Text(minutesText(store.wakeMinutes)).font(.system(.title2, design: .rounded).weight(.bold)).contentTransition(.numericText(value: Double(store.wakeMinutes)))
                            Text(tr("قبل النوبة", "before the shift", "vor der Schicht", "prima del turno")).font(.footnote).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        round("plus", store.wakeMinutes < 150) { store.wakeMinutes += 5 }
                    }
                    .padding(14)
                    .accessibilityElement(children: .contain)
                }
            }
            .onChange(of: store.wakeOn) { Task { await store.schedule() } }
            .onChange(of: store.wakeMinutes) { Task { await store.schedule() } }

            Block(title: tr("قبل النوبة", "Before a shift", "Vor der Schicht", "Prima del turno"), foot: tr("تنفتح الجزيرة بصوت قبل كل نوبة ثم تصغر وحدها. وإذا أوقف الآيفون التطبيق في الخلفية يصلك إشعار بدلًا منها.",
                    "The Dynamic Island opens with a sound before each shift, then shrinks by itself. If iPhone has stopped the app in the background, you get a notification instead.",
                    "Die Dynamic Island öffnet sich mit Ton vor jeder Schicht und wird dann von selbst kleiner. Hat das iPhone die App im Hintergrund beendet, kommt stattdessen eine Mitteilung.",
                    "La Dynamic Island si apre con un suono prima di ogni turno, poi si richiude da sola. Se l'iPhone ha chiuso l'app in background, ricevi una notifica.")) {
                Switch(icon: "bell.fill", title: tr("التنبيه قبل النوبة", "Alert before a shift", "Vor der Schicht erinnern", "Avviso prima del turno"), on: $store.remindersOn)
                if store.remindersOn {
                    if !commute.configured {
                        Split()
                        Choice(icon: "bell", title: tr("التذكير الأول", "First reminder", "Erste Erinnerung", "Primo promemoria"),
                               list: [(120, tr("ساعتان", "2 hours", "2 Stunden", "2 ore")), (60, tr("ساعة", "1 hour", "1 Stunde", "1 ora")), (45, spanText(45 * 60))], pick: $store.simpleMinutes)
                        Split()
                        Choice(icon: "bell.and.waves.left.and.right.fill", title: tr("التنبيه القوي", "Main alert", "Haupterinnerung", "Avviso principale"),
                               list: [(60, tr("ساعة", "1 hour", "1 Stunde", "1 ora")), (30, tr("نصف ساعة", "30 min", "30 min", "30 min")), (15, spanText(15 * 60))], pick: $store.strongMinutes)
                    }
                    Split()
                    Button { tap(); Task { await store.testNow(); tested = true } } label: { Row(icon: "play.fill", title: tr("جرّب التنبيه الآن", "Try the alert now", "Jetzt ausprobieren", "Prova l'avviso")) { Go() } }.buttonStyle(.plain)
                }
            }
            .onChange(of: store.remindersOn) { Task { await store.schedule() } }
            .onChange(of: store.simpleMinutes) { Task { await store.schedule() } }
            .onChange(of: store.strongMinutes) { Task { await store.schedule() } }

            Block(title: tr("الليلة", "Night", "Abend", "Sera"), foot: tr("يصلك الساعة \(loc("9")) ليلًا أو بعد نهاية نوبتك، وفيه ملاحظتك لذلك اليوم.", "It arrives at 9 in the evening, or after your shift ends, and includes your note for that day.", "Er kommt um 9 Uhr abends oder nach deiner Schicht, mit deiner Notiz für den Tag.", "Arriva alle 9 di sera, o dopo la fine del turno, con la tua nota per quel giorno.")) {
                Switch(icon: "moon.stars.fill", title: tr("ملخص الغد كل ليلة", "Tomorrow's summary every night", "Abends Überblick für morgen", "Riepilogo di domani ogni sera"), on: $store.nightOn)
            }
            .onChange(of: store.nightOn) { Task { await store.schedule() } }

            Block(title: tr("الجزيرة", "Dynamic Island", "Dynamic Island", "Dynamic Island"), foot: tr("تعرض الجزيرة ما ربحته وما بقي من نوبتك. ليتجدّد المبلغ والتطبيق مغلق يبقى الموقع يعمل من بداية النوبة إلى نهايتها، ويستهلك القليل من البطارية.",
                    "The island shows what you've earned and what's left of your shift. To keep the amount up to date while the app is closed, location stays on from start to end of the shift and uses a little battery.",
                    "Die Island zeigt deinen Verdienst und was von der Schicht noch bleibt. Damit der Betrag auch bei geschlossener App aktuell bleibt, läuft die Ortung während der ganzen Schicht und braucht etwas Akku.",
                    "L'isola mostra quanto hai guadagnato e quanto manca alla fine del turno. Per aggiornare l'importo ad app chiusa, la posizione resta attiva per tutto il turno e consuma un po' di batteria.")) {
                Switch(icon: "eurosign", title: tr("الأرباح مباشرة أثناء النوبة", "Live earnings during the shift", "Verdienst live während der Schicht", "Guadagno in diretta nel turno"), on: $commute.liveEarnings)
                Split()
                Button { tap(); store.stopActivity() } label: { Row(icon: "stop.fill", title: tr("أخفِ الجزيرة الآن", "Hide the island now", "Island jetzt ausblenden", "Nascondi ora l'isola")) { EmptyView() } }.buttonStyle(.plain)
            }
        }
        .animation(.snappy(duration: 0.3), value: store.wakeOn)
        .animation(.snappy(duration: 0.3), value: store.remindersOn)
        .alert(tr("تم", "Done", "Fertig", "Fatto"), isPresented: $tested) {
            Button(tr("حسنًا", "OK", "OK", "OK"), role: .cancel) {}
        } message: {
            Text(tr("اخرج إلى الشاشة الرئيسية الآن. بعد ثوانٍ تنفتح الجزيرة كما تنفتح وقت التنبيه.",
                    "Go to the Home Screen now. In a few seconds the Dynamic Island opens just like a real alert.",
                    "Geh jetzt zum Home-Bildschirm. In ein paar Sekunden öffnet sich die Dynamic Island wie bei einer echten Erinnerung.",
                    "Vai ora alla schermata Home. Tra pochi secondi la Dynamic Island si apre come per un vero avviso."))
        }
    }

    private func round(_ icon: String, _ can: Bool, _ go: @escaping () -> Void) -> some View {
        Button { tap(); withAnimation(.snappy(duration: 0.2)) { go() } } label: {
            Image(systemName: icon).font(.system(size: 17, weight: .bold)).foregroundStyle(can ? Ink.gilt : .secondary).frame(width: 48, height: 48).background(can ? Hue.petrol.tone.top.color : Color(.tertiarySystemFill), in: Circle())
        }
        .buttonStyle(Squeeze(by: 0.9)).disabled(!can)
        .accessibilityLabel(icon == "plus" ? tr("أبكر بخمس دقائق", "Five minutes earlier", "Fünf Minuten früher", "Cinque minuti prima") : tr("أبعد بخمس دقائق", "Five minutes later", "Fünf Minuten später", "Cinque minuti dopo"))
    }
}

// MARK: الأماكن

private struct PlacesPart: View {
    @EnvironmentObject private var store: Store
    @ObservedObject private var commute = Commute.shared
    @ObservedObject private var wifi = Wifi.shared

    var body: some View {
        VStack(spacing: 0) {
            Block(title: tr("البيت والعمل", "Home and work", "Zuhause und Arbeit", "Casa e lavoro"), foot: tr("وصولك يُحسب حين يتصل هاتفك بويفي الفندق، وخروجك حين ينقطع ويفي البيت، والموقع يؤكد الاثنين.",
                    "You've arrived when your phone joins the hotel Wi-Fi and left when the home Wi-Fi drops; location confirms both.",
                    "Angekommen bist du, wenn sich das Handy mit dem Hotel-WLAN verbindet, und losgegangen, wenn das WLAN zu Hause abbricht. Der Standort bestätigt beides.",
                    "Sei arrivato quando il telefono si collega al Wi-Fi dell'hotel e uscito quando si stacca quello di casa; la posizione conferma entrambi.")) {
                place(tr("البيت", "Home", "Zuhause", "Casa"), "house.fill", commute.homeSet, tr("اضغط وأنت في البيت", "Tap while you're at home", "Tippe, wenn du zu Hause bist", "Tocca quando sei a casa")) { commute.setHere(home: true) }
                Split()
                network(tr("ويفي البيت", "Home Wi-Fi", "WLAN zu Hause", "Wi-Fi di casa"), .home)
                Split()
                place(tr("مكان العمل", "Work", "Arbeit", "Lavoro"), "building.2.fill", commute.workSet, tr("اضغط وأنت في العمل", "Tap while you're at work", "Tippe, wenn du in der Arbeit bist", "Tocca quando sei al lavoro")) { commute.setHere(home: false) }
                Split()
                network(tr("ويفي الفندق", "Hotel Wi-Fi", "Hotel-WLAN", "Wi-Fi dell'hotel"), .work)
            }
            Block(title: tr("الطريق", "The way", "Der Weg", "La strada"), foot: {
                let early = minutesText(commute.earlyMinutes)
                return tr("ينبّهك التطبيق متى تنطلق لتصل قبل النوبة بـ \(early). يحسب الطريق من البيت، وإذا كنت في مدينة أخرى يحسبه من موقعك الحالي ويعيد الحساب كلما تنقّلت.",
                          "The app tells you when to set off so you arrive \(early) before the shift. It counts from home, or from where you are if you're in another town, and recalculates as you move.",
                          "Die App sagt dir, wann du losmusst, damit du \(early) vor der Schicht da bist. Sie rechnet ab Zuhause oder, wenn du in einer anderen Stadt bist, ab deinem Standort, und rechnet unterwegs neu.",
                          "L'app ti dice quando partire per arrivare \(early) prima del turno. Calcola da casa o, se sei in un'altra città, da dove ti trovi, e ricalcola mentre ti sposti.")
            }()) {
                Choice(icon: "circle.dashed", title: tr("دائرة البيت", "Home radius", "Radius um Zuhause", "Raggio di casa"), list: [50.0, 100, 150].map { ($0, loc("\(Int($0))") + tr(" متر", " m", " m", " m")) }, pick: $commute.zoneRadius)
                Split()
                Choice(icon: "car.fill", title: tr("إذا كنت بعيدًا", "When you're far", "Wenn du weit weg bist", "Se sei lontano"), list: [(Travel.car, Travel.car.how.firstUp), (.transit, Travel.transit.how.firstUp)], pick: $commute.farTravel)
                if commute.auth != .authorizedAlways {
                    Split()
                    Button { tap(); commute.requestAlways() } label: { Row(icon: "location.fill", title: tr("اسمح بالموقع «دائمًا»", "Allow location “Always”", "Standort „Immer“ erlauben", "Consenti posizione “Sempre”"), note: tr("بدونه لا يعرف التطبيق خروجك وهو مغلق", "Without it, the app can't tell you left while it's closed", "Sonst merkt die App nicht, dass du losgehst, wenn sie zu ist", "Senza, l'app chiusa non sa quando esci")) { Go() } }.buttonStyle(.plain)
                }
            }
            Block(title: tr("الفريق", "Team", "Team", "Team"), foot: tr("المفتاح يفتح نوباتك وجدول زملائك.", "The key opens your shifts and your colleagues' schedule.", "Der Schlüssel öffnet deine Schichten und den Plan deiner Kollegen.", "La chiave apre i tuoi turni e l'orario dei colleghi.")) {
                HStack(spacing: 13) {
                    Badge(icon: "key.fill")
                    Text(tr("مفتاح الفريق", "Team key", "Team-Schlüssel", "Chiave del team"))
                    SecureField(tr("الصق المفتاح", "Paste the key", "Schlüssel einfügen", "Incolla la chiave"), text: $store.teamKey)
                        .multilineTextAlignment(.trailing).textInputAutocapitalization(.never).autocorrectionDisabled()
                        .onSubmit { Task { await store.refresh() } }
                }
                .padding(.horizontal, 14).padding(.vertical, 10).frame(minHeight: 60)
            }
        }
    }

    private func place(_ title: String, _ icon: String, _ saved: Bool, _ hint: String, _ go: @escaping () -> Void) -> some View {
        Button { haptic(.success); go() } label: {
            Row(icon: icon, title: title, note: saved ? tr("محفوظ. \(hint) لتحديثه", "Saved. \(hint) to update it", "Gespeichert. \(hint), um es zu ändern", "Salvato. \(hint) per aggiornarlo") : hint) { Tick(on: saved) }
        }
        .buttonStyle(.plain)
    }

    // الشبكة تُحفظ وحدها أول مرة تكون في المكان. الزر لمن يريد إضافتها بيده
    private func network(_ title: String, _ spot: Spot) -> some View {
        let known = !spot.networks.isEmpty, here = spot.match(wifi.current) != .none
        return Button { if let id = wifi.current { haptic(.success); spot.learn(id); commute.objectWillChange.send() } } label: {
            Row(icon: "wifi", title: title, note: networkNote(known, here)) { Tick(on: known) }
        }
        .buttonStyle(.plain).disabled(wifi.current == nil || here)
    }
    private func networkNote(_ known: Bool, _ here: Bool) -> String {
        if here { return tr("متصل بها الآن", "Connected now", "Jetzt verbunden", "Connesso ora") }
        if wifi.current == nil {
            return known ? tr("محفوظة", "Saved", "Gespeichert", "Salvata")
                         : tr("تُحفظ وحدها حين تتصل بها هناك", "Saved by itself when you connect there", "Wird dort beim Verbinden von selbst gespeichert", "Si salva da sola quando ti colleghi lì")
        }
        return known ? tr("محفوظة. اضغط لإضافة الشبكة الحالية", "Saved. Tap to add the current network", "Gespeichert. Tippe, um das aktuelle Netz hinzuzufügen", "Salvata. Tocca per aggiungere la rete attuale")
                     : tr("اضغط إذا كنت متصلًا بها الآن", "Tap if you're connected to it now", "Tippe, wenn du gerade damit verbunden bist", "Tocca se sei collegato ora")
    }
}

// MARK: المظهر

private struct LooksPart: View {
    @State private var calendar = PhoneCalendar.on
    @State private var icon = UIApplication.shared.alternateIconName
    @State private var lang = Lang.now

    var body: some View {
        VStack(spacing: 0) {
            Block(title: tr("اللغة", "Language", "Sprache", "Lingua")) {
                ForEach(Array(Lang.allCases.enumerated()), id: \.element) { i, l in
                    if i > 0 { Divider().padding(.leading, 16) }
                    Button { guard l != Lang.now else { return }; tap(); lang = l; Language.choose(l) } label: {
                        HStack {
                            Text(Language.name(l)).fontWeight(l == lang ? .semibold : .regular)
                            Spacer()
                            if l == lang { Image(systemName: "checkmark").font(.body.weight(.semibold)).foregroundStyle(Color.accentColor) }
                        }
                        .padding(.horizontal, 16).frame(minHeight: 50).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("lang-" + l.rawValue).accessibilityAddTraits(l == lang ? .isSelected : [])
                }
            }
            Block(title: tr("الأيقونة", "App icon", "App-Symbol", "Icona")) {
                HStack(spacing: 22) {
                    face("IconGold", nil, tr("الشعار الذهبي", "Gold emblem", "Goldenes Emblem", "Emblema dorato"))
                    face("IconTuxedo", "Tuxedo", tr("بدلة الفندق", "Hotel tuxedo", "Hotel-Smoking", "Smoking dell'hotel"))
                    Spacer(minLength: 0)
                }
                .padding(18)
            }
            Block(title: tr("البطاقات والأداة", "Cards and widget", "Karten und Widget", "Schede e widget"), foot: tr("تُكتب النوبات في روزنامة خاصة اسمها ميقات.", "Shifts go into their own calendar, called ميقات.", "Die Schichten stehen in einem eigenen Kalender namens ميقات.", "I turni vanno in un calendario a parte, chiamato ميقات.")) {
                NavigationLink { LooksBody(kind: .whole).background(Color(.systemGroupedBackground)).navigationTitle(LooksPage.title).navigationBarTitleDisplayMode(.inline) } label: { Row(icon: "paintbrush.fill", title: tr("شكل البطاقات", "Card style", "Kartenstil", "Stile delle schede")) { Go() } }.buttonStyle(.plain)
                Split()
                NavigationLink { WidgetGuide() } label: { Row(icon: "square.grid.2x2.fill", title: tr("أداة الشاشة الرئيسية", "Home Screen widget", "Widget für den Home-Bildschirm", "Widget per la schermata Home")) { Go() } }.buttonStyle(.plain)
                Split()
                Switch(icon: "calendar", title: tr("نوباتك في روزنامة الآيفون", "Shifts in iPhone Calendar", "Schichten im iPhone-Kalender", "Turni nel Calendario iPhone"), on: $calendar)
            }
            .onChange(of: calendar) { _, on in
                if on { PhoneCalendar.on = true; Task { await PhoneCalendar.sync(Store.shared.days) } } else { PhoneCalendar.turnOff() }
            }
        }
    }

    private func face(_ image: String, _ name: String?, _ title: String) -> some View {
        let on = icon == name
        return Button {
            guard !on else { return }
            tap()
            UIApplication.shared.setAlternateIconName(name) { e in Task { @MainActor in if e == nil { withAnimation(.snappy) { icon = name } } else { haptic(.error) } } }
        } label: {
            VStack(spacing: 8) {
                Image(image).resizable().frame(width: 74, height: 74).clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                    .overlay { if on { RoundedRectangle(cornerRadius: 21, style: .continuous).strokeBorder(Color(hex: 0xC9A95A), lineWidth: 2.5).padding(-5) } }
                Text(title).font(.footnote.weight(on ? .semibold : .regular)).foregroundStyle(on ? .primary : .secondary)
            }
        }
        .buttonStyle(Squeeze(by: 0.94)).accessibilityLabel(title).accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// كيف تُضاف الأداة، مرسومة خطوة خطوة
private struct WidgetGuide: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                step(1, tr("اضغط مطوّلًا على مكان فارغ في الشاشة الرئيسية", "Touch and hold an empty spot on the Home Screen", "Halte eine leere Stelle auf dem Home-Bildschirm gedrückt", "Tieni premuto un punto vuoto della schermata Home")) { phone { ForEach(0..<6, id: \.self) { _ in RoundedRectangle(cornerRadius: 6).fill(.white.opacity(0.22)) } } finger: { true } }
                step(2, tr("المس «تعديل» في الأعلى، ثم «إضافة أداة»", "Tap Edit at the top, then Add Widget", "Tippe oben auf „Bearbeiten“, dann auf „Widget hinzufügen“", "Tocca Modifica in alto, poi Aggiungi widget")) { phone { Capsule().fill(Ink.gilt).frame(height: 12).gridCellColumns(3); ForEach(0..<3, id: \.self) { _ in RoundedRectangle(cornerRadius: 6).fill(.white.opacity(0.22)) } } finger: { false } }
                step(3, tr("ابحث عن ميقات واختر المقاس", "Search for Miqat and pick a size", "Suche nach Miqat und wähle eine Größe", "Cerca Miqat e scegli la dimensione")) { Image("IconGold").resizable().frame(width: 62, height: 62).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous)) }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(tr("أداة الشاشة", "Widget", "Widget", "Widget")).navigationBarTitleDisplayMode(.inline)
    }
    private func step(_ n: Int, _ t: String, @ViewBuilder _ art: () -> some View) -> some View {
        HStack(spacing: 16) {
            art().frame(width: 84, height: 108)
            VStack(alignment: .leading, spacing: 6) {
                Text(loc("\(n)")).font(.system(.title2, design: .rounded).weight(.bold)).foregroundStyle(Color.accentColor)
                Text(t).font(.body)
            }
            Spacer(minLength: 0)
        }
        .padding(16).panel().accessibilityElement(children: .combine)
    }
    private func phone(@ViewBuilder _ cells: () -> some View, finger: () -> Bool) -> some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Hue.petrol.tone.top.color)
            .overlay { LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) { cells().frame(minHeight: 16) }.padding(9) }
            .overlay(alignment: .bottom) { if finger() { Image(systemName: "hand.tap.fill").font(.system(size: 26)).foregroundStyle(Ink.gilt).padding(.bottom, 12) } }
            .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Ink.gilt.opacity(0.7), lineWidth: 1.4) }
            .frame(width: 66)
    }
}

// MARK: عن ميقات

private struct AboutPart: View {
    @EnvironmentObject private var store: Store
    @ObservedObject private var changes = Changes.shared
    private func info(_ k: String) -> String { Bundle.main.object(forInfoDictionaryKey: k) as? String ?? "" }

    var body: some View {
        VStack(spacing: 0) {
            NavigationLink { MakerPage() } label: {
                HStack(spacing: 14) {
                    Image("Amine").resizable().scaledToFill().frame(width: 52, height: 52, alignment: .top).background(Hue.petrol.tone.top.color).clipShape(Circle()).overlay { Circle().strokeBorder(Ink.gilt.opacity(0.8), lineWidth: 1.2) }.accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr("هذا التطبيق من المطوّر أمين", "Made by Amine", "Entwickelt von Amine", "Creato da Amine")).font(.body.weight(.medium))
                        Text(tr("مهندس برمجيات", "Software engineer", "Softwareentwickler", "Ingegnere del software")).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Go()
                }
                .foregroundStyle(.primary).padding(14).panel().contentShape(Rectangle())
            }
            .buttonStyle(Squeeze(by: 0.985)).padding(.bottom, 24).accessibilityIdentifier("maker")

            Block(title: tr("الجدول", "Schedule", "Plan", "Orario"), foot: tr("يتحدّث الجدول وحده عدة مرات في اليوم، وكلما فتحت التطبيق.",
                    "The schedule updates by itself several times a day, and whenever you open the app.",
                    "Der Plan aktualisiert sich mehrmals am Tag von selbst und jedes Mal, wenn du die App öffnest.",
                    "L'orario si aggiorna da solo più volte al giorno, e ogni volta che apri l'app.")) {
                if let at = store.updatedAt {
                    Row(icon: "arrow.clockwise", title: tr("آخر تحديث للجدول", "Schedule updated", "Plan aktualisiert", "Orario aggiornato")) { Text(relativeDayName(at).firstUp + comma + ltr(clockText(at))).foregroundStyle(.secondary) }
                    Split()
                }
                NavigationLink { ChangesPage() } label: {
                    Row(icon: "arrow.triangle.2.circlepath", title: tr("سجل التغييرات", "Change log", "Änderungsprotokoll", "Registro delle modifiche"), note: tr("كل يوم بدّله الفندق، كيف كان وكيف صار", "Every day the hotel changed: before and after", "Jeder Tag, den das Hotel geändert hat: vorher und nachher", "Ogni giorno cambiato dall'hotel: prima e dopo")) { HStack(spacing: 8) { Text(loc("\(changes.all.count)")).foregroundStyle(.secondary); Go() } }
                }
                .buttonStyle(.plain).accessibilityIdentifier("change-log")
            }
            VStack(spacing: 3) {
                Text(appName + " " + ltr(info("CFBundleShortVersionString")))
                Text(tr("الجو من أوبن ميتيو", "Weather from Open-Meteo", "Wetter von Open-Meteo", "Meteo da Open-Meteo"))
            }
            .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity)
        }
    }
}

struct ChangesPage: View {
    @ObservedObject private var changes = Changes.shared
    var body: some View {
        ScrollView {
            if changes.all.isEmpty {
                ContentUnavailableView(tr("لا تغييرات بعد", "No changes yet", "Noch keine Änderungen", "Ancora nessuna modifica"), systemImage: "arrow.triangle.2.circlepath", description: Text(tr("حين يبدّل الفندق نوبة منشورة، تجدها هنا بوقتها القديم والجديد.", "When the hotel changes a published shift, you'll find the old and new times here.", "Ändert das Hotel eine veröffentlichte Schicht, findest du hier die alte und neue Zeit.", "Quando l'hotel cambia un turno pubblicato, qui trovi l'orario vecchio e quello nuovo."))).padding(.top, 80)
            }
            VStack(spacing: 12) {
                ForEach(changes.all.sorted { $0.seen > $1.seen }) { c in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(dayNames[rome.component(.weekday, from: c.day) - 1].firstUp + " " + dayMonth(c.day)).font(.headline)
                            Spacer()
                            Text(relativeDayName(c.seen).firstUp + comma + ltr(clockText(c.seen))).font(.footnote).foregroundStyle(.secondary)
                        }
                        HStack(alignment: .top, spacing: 10) {
                            times(c.old, old: true)
                            Image(systemName: "arrow.forward").font(.subheadline.weight(.bold)).foregroundStyle(Color(hex: 0xC9A95A)).padding(.top, 8)
                            times(c.new, old: false)
                        }
                    }
                    .padding(16).panel().accessibilityElement(children: .combine)
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(tr("سجل التغييرات", "Change log", "Änderungsprotokoll", "Registro delle modifiche")).navigationBarTitleDisplayMode(.inline)
    }
    private func times(_ l: [String], old: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            if l.isEmpty { Text(restWord) }
            ForEach(l, id: \.self) { Text(ltr($0)).monospacedDigit() }
        }
        .font(.system(.body, design: .rounded).weight(.semibold)).strikethrough(old).foregroundStyle(old ? .secondary : .primary)
        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 8)
        .background(old ? Color(.tertiarySystemFill) : Color.accentColor.opacity(0.13), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    }
}

private struct MakerPage: View {
    @Environment(\.openURL) private var openURL
    private var ways: [(name: String, icon: String, link: String)] { [
        (tr("الموقع الشخصي", "Personal site", "Persönliche Website", "Sito personale"), "globe", "https://dh4hr1.com"),
        (tr("الظاهري هولدينغز", "Dhahri Holdings", "Dhahri Holdings", "Dhahri Holdings"), "building.2", "https://dhahriholdings.com"),
        (tr("إنستغرام", "Instagram", "Instagram", "Instagram"), "camera", "https://www.instagram.com/dh4hr1/"),
        (tr("راسلني", "Email me", "Schreib mir", "Scrivimi"), "envelope", "mailto:contact@dhahriholdings.com")
    ] }
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                ZStack(alignment: .bottom) {
                    Image("Cloth").resizable().scaledToFill()
                    Rays(middle: UnitPoint(x: 0.5, y: 0.36), color: Ink.gilt.opacity(0.13))
                    Image("Amine").resizable().scaledToFit().padding(.top, 34)
                    LinearGradient(stops: [.init(color: .clear, location: 0.55), .init(color: Hue.petrol.tone.body.color.opacity(0.92), location: 0.86)], startPoint: .top, endPoint: .bottom)
                    VStack(spacing: 3) {
                        Text(tr("أمين الظاهري", "Amine Dhahri", "Amine Dhahri", "Amine Dhahri")).font(.kufi(32, relativeTo: .title)).foregroundStyle(Ink.gilt)
                        Text(tr("مهندس برمجيات", "Software engineer", "Softwareentwickler", "Ingegnere del software")).font(.headline).foregroundStyle(.white)
                    }
                    .padding(.bottom, 22)
                }
                .frame(width: 300, height: 390).clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Ink.gilt.opacity(0.6), lineWidth: 1.2) }
                .shadow(color: .black.opacity(0.28), radius: 16, y: 9)
                .accessibilityElement(children: .combine)
                VStack(spacing: 0) {
                    ForEach(Array(ways.enumerated()), id: \.offset) { i, w in
                        if i > 0 { Split() }
                        Button { tap(); if let u = URL(string: w.link) { openURL(u) } } label: { Row(icon: w.icon, title: w.name) { Image(systemName: "arrow.up.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) } }.buttonStyle(.plain)
                    }
                }
                .panel()
            }
            .padding(20)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(tr("المطوّر", "Developer", "Entwickler", "Sviluppatore")).navigationBarTitleDisplayMode(.inline)
    }
}
