import SwiftUI

// MARK: الإعدادات
// كل قسم يجيب على سؤال واحد، وتحته سطر يشرح ما يفعله.

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var commute = Commute.shared
    @State private var tested = false
    @State private var calendar = PhoneCalendar.on
    @ObservedObject private var wifi = Wifi.shared

    var body: some View {
        NavigationStack {
            Form {
                language
                wake
                reminders
                island
                route
                team
                extras
                about
            }
            .navigationTitle(tr("الإعدادات", "Settings", "Einstellungen", "Impostazioni"))
            .alert(tr("تم", "Done", "Fertig", "Fatto"), isPresented: $tested) {
                Button(tr("حسنًا", "OK", "OK", "OK"), role: .cancel) {}
            } message: {
                Text(tr("اخرج إلى الشاشة الرئيسية الآن. بعد ثوانٍ تنفتح الجزيرة كما تنفتح وقت التنبيه.",
                        "Go to the Home Screen now. In a few seconds the Dynamic Island opens just like a real alert.",
                        "Geh jetzt zum Home-Bildschirm. In ein paar Sekunden öffnet sich die Dynamic Island wie bei einer echten Erinnerung.",
                        "Vai ora alla schermata Home. Tra pochi secondi la Dynamic Island si apre come per un vero avviso."))
            }
        }
    }

    // MARK: اللغة

    private var language: some View {
        Section {
            Picker(selection: Binding(get: { Lang.now }, set: { Language.choose($0) })) {
                ForEach(Lang.allCases, id: \.self) { Text(Language.name($0)).tag($0) }
            } label: {
                SettingLabel(tr("اللغة", "Language", "Sprache", "Lingua"), "globe", Palette.slate)
            }
            .accessibilityIdentifier("language")
        }
    }

    // MARK: الاستيقاظ

    private var wake: some View {
        Section {
            Toggle(isOn: $store.wakeOn) {
                SettingLabel(tr("منبّه الاستيقاظ", "Wake-up alarm", "Wecker", "Sveglia"), "sunrise.fill", Palette.sand)
            }
            if store.wakeOn {
                Stepper(value: $store.wakeMinutes, in: 30...150, step: 5) {
                    SettingLabel(beforeShift(store.wakeMinutes), "timer", Palette.sand)
                }
            }
        } header: {
            Text(tr("الصباح", "Morning", "Morgens", "Mattina"))
        } footer: {
            Text(tr("يرنّ وحده قبل كل نوبة صباح، ويتبعها إذا تغيّرت. وإذا كنت في مدينة أخرى أو كان الثلج يؤخّرك، يوقظك أبكر.",
                    "Rings by itself before every morning shift and follows it if it changes. If you're in another town or snow slows you down, it wakes you earlier.",
                    "Klingelt von selbst vor jeder Frühschicht und passt sich an, wenn sie sich ändert. Bist du in einer anderen Stadt oder hält dich Schnee auf, weckt er dich früher.",
                    "Suona da sola prima di ogni turno del mattino e lo segue se cambia. Se sei in un'altra città o la neve ti rallenta, ti sveglia prima."))
        }
        .onChange(of: store.wakeOn) { Task { await store.schedule() } }
        .onChange(of: store.wakeMinutes) { Task { await store.schedule() } }
    }

    // MARK: ملخص الليلة والروزنامة

    private var extras: some View {
        Section {
            Toggle(isOn: $store.nightOn) {
                SettingLabel(tr("ملخص الغد كل ليلة", "Tomorrow's summary every night", "Abends Überblick für morgen", "Riepilogo di domani ogni sera"), "moon.stars.fill", Palette.slate)
            }
            Toggle(isOn: $calendar) {
                SettingLabel(tr("نوباتك في روزنامة الآيفون", "Shifts in iPhone Calendar", "Schichten im iPhone-Kalender", "Turni nel Calendario iPhone"), "calendar", .red)
            }
        } header: {
            Text(tr("الليلة والروزنامة", "Night and calendar", "Abend und Kalender", "Sera e calendario"))
        } footer: {
            Text(tr("يصلك الملخص الساعة \(loc("9")) ليلًا أو بعد نهاية نوبتك. وتُكتب النوبات في روزنامة خاصة اسمها ميقات.",
                    "The summary arrives at 9 in the evening, or after your shift ends. Shifts go into their own calendar, called ميقات.",
                    "Der Überblick kommt um 9 Uhr abends oder nach deiner Schicht. Die Schichten stehen in einem eigenen Kalender namens ميقات.",
                    "Il riepilogo arriva alle 9 di sera, o dopo la fine del turno. I turni vanno in un calendario a parte, chiamato ميقات."))
        }
        .onChange(of: store.nightOn) { Task { await store.schedule() } }
        .onChange(of: calendar) { _, on in
            if on { PhoneCalendar.on = true; Task { await PhoneCalendar.sync(store.days) } } else { PhoneCalendar.turnOff() }
        }
    }

    // MARK: التنبيهات

    private var reminders: some View {
        Section {
            Toggle(isOn: $store.remindersOn) {
                SettingLabel(tr("التنبيه قبل النوبة", "Alert before a shift", "Vor der Schicht erinnern", "Avviso prima del turno"), "bell.fill", .red)
            }
            if store.remindersOn {
                Picker(selection: $store.simpleMinutes) {
                    Text(tr("ساعتان", "2 hours", "2 Stunden", "2 ore")).tag(120)
                    Text(tr("ساعة", "1 hour", "1 Stunde", "1 ora")).tag(60)
                    Text(spanText(45 * 60)).tag(45)
                } label: {
                    SettingLabel(tr("التذكير الأول", "First reminder", "Erste Erinnerung", "Primo promemoria"), "bell", Palette.sand)
                }
                Picker(selection: $store.strongMinutes) {
                    Text(tr("ساعة", "1 hour", "1 Stunde", "1 ora")).tag(60)
                    Text(tr("نصف ساعة", "30 min", "30 min", "30 min")).tag(30)
                    Text(spanText(15 * 60)).tag(15)
                } label: {
                    SettingLabel(tr("التنبيه القوي", "Main alert", "Haupterinnerung", "Avviso principale"), "alarm.fill", Palette.sand)
                }
                Button {
                    Task {
                        await store.testNow()
                        tested = true
                    }
                } label: {
                    SettingLabel(tr("جرّب التنبيه الآن", "Try the alert now", "Jetzt ausprobieren", "Prova l'avviso"), "play.fill", .gray)
                }
                .foregroundStyle(.primary)
            }
        } header: {
            Text(tr("التنبيهات", "Alerts", "Erinnerungen", "Avvisi"))
        } footer: {
            Text(tr("تنفتح الجزيرة بصوت قبل كل نوبة ثم تصغر وحدها. وإذا أوقف الآيفون التطبيق في الخلفية يصلك إشعار بدلًا منها.",
                    "The Dynamic Island opens with a sound before each shift, then shrinks by itself. If iPhone has stopped the app in the background, you get a notification instead.",
                    "Die Dynamic Island öffnet sich mit Ton vor jeder Schicht und wird dann von selbst kleiner. Hat das iPhone die App im Hintergrund beendet, kommt stattdessen eine Mitteilung.",
                    "La Dynamic Island si apre con un suono prima di ogni turno, poi si richiude da sola. Se l'iPhone ha chiuso l'app in background, ricevi una notifica."))
        }
    }

    // MARK: الجزيرة

    private var island: some View {
        Section {
            Toggle(isOn: $commute.liveEarnings) {
                SettingLabel(tr("الأرباح مباشرة أثناء النوبة", "Live earnings during the shift", "Verdienst live während der Schicht", "Guadagno in diretta nel turno"), "eurosign", .green)
            }
            Button(role: .destructive) {
                store.stopActivity()
            } label: {
                SettingLabel(tr("أخفِ الجزيرة الآن", "Hide the island now", "Island jetzt ausblenden", "Nascondi ora l'isola"), "stop.fill", .gray)
            }
        } header: {
            Text(tr("الجزيرة", "Dynamic Island", "Dynamic Island", "Dynamic Island"))
        } footer: {
            Text(tr("تعرض الجزيرة ما ربحته وما بقي من نوبتك. ليتجدّد المبلغ والتطبيق مغلق يبقى الموقع يعمل من بداية النوبة إلى نهايتها، ويستهلك القليل من البطارية.",
                    "The island shows what you've earned and what's left of your shift. To keep the amount up to date while the app is closed, location stays on from start to end of the shift and uses a little battery.",
                    "Die Island zeigt deinen Verdienst und was von der Schicht noch bleibt. Damit der Betrag auch bei geschlossener App aktuell bleibt, läuft die Ortung während der ganzen Schicht und braucht etwas Akku.",
                    "L'isola mostra quanto hai guadagnato e quanto manca alla fine del turno. Per aggiornare l'importo ad app chiusa, la posizione resta attiva per tutto il turno e consuma un po' di batteria."))
        }
    }

    // MARK: الطريق

    private var route: some View {
        Section {
            place(tr("البيت", "Home", "Zuhause", "Casa"), "house.fill", .blue, saved: commute.homeSet, hint: tr("اضغط وأنت في البيت", "Tap while you're at home", "Tippe, wenn du zu Hause bist", "Tocca quando sei a casa")) {
                commute.setHere(home: true)
            }
            place(tr("مكان العمل", "Work", "Arbeit", "Lavoro"), "briefcase.fill", .brown, saved: commute.workSet, hint: tr("اضغط وأنت في العمل", "Tap while you're at work", "Tippe, wenn du in der Arbeit bist", "Tocca quando sei al lavoro")) {
                commute.setHere(home: false)
            }
            network(tr("ويفي البيت", "Home Wi-Fi", "WLAN zu Hause", "Wi-Fi di casa"), .home)
            network(tr("ويفي الفندق", "Hotel Wi-Fi", "Hotel-WLAN", "Wi-Fi dell'hotel"), .work)
            Picker(selection: $commute.zoneRadius) {
                Text(distance(50)).tag(50.0)
                Text(distance(100)).tag(100.0)
                Text(distance(150)).tag(150.0)
            } label: {
                SettingLabel(tr("دائرة البيت", "Home radius", "Radius um Zuhause", "Raggio di casa"), "circle.dashed", .teal)
            }
            Picker(selection: $commute.farTravel) {
                Text(Travel.car.how.firstUp).tag(Travel.car)
                Text(Travel.transit.how.firstUp).tag(Travel.transit)
            } label: {
                SettingLabel(tr("إذا كنت بعيدًا", "When you're far", "Wenn du weit weg bist", "Se sei lontano"), "car.fill", Palette.slate)
            }
            if commute.auth != .authorizedAlways {
                Button {
                    commute.requestAlways()
                } label: {
                    SettingLabel(tr("اسمح بالموقع «دائمًا»", "Allow location “Always”", "Standort „Immer“ erlauben", "Consenti posizione “Sempre”"), "location.fill", Palette.sand)
                }
                .foregroundStyle(.red)
            }
        } header: {
            Text(tr("الطريق إلى العمل", "Way to work", "Arbeitsweg", "Strada per il lavoro"))
        } footer: {
            let early = minutesText(commute.earlyMinutes)
            Text(tr("ينبّهك التطبيق متى تنطلق لتصل قبل النوبة بـ \(early). يحسب الطريق من البيت، وإذا كنت في مدينة أخرى يحسبه من موقعك الحالي ويعيد الحساب كلما تنقّلت. وصولك يُحسب حين يتصل هاتفك بويفي الفندق، وخروجك حين ينقطع ويفي البيت، والموقع يؤكد الاثنين.",
                    "The app tells you when to set off so you arrive \(early) before the shift. It counts from home, or from where you are if you're in another town, and recalculates as you move. You've arrived when your phone joins the hotel Wi-Fi and left when the home Wi-Fi drops; location confirms both.",
                    "Die App sagt dir, wann du losmusst, damit du \(early) vor der Schicht da bist. Sie rechnet ab Zuhause oder, wenn du in einer anderen Stadt bist, ab deinem Standort, und rechnet unterwegs neu. Angekommen bist du, wenn sich das Handy mit dem Hotel-WLAN verbindet, und losgegangen, wenn das WLAN zu Hause abbricht. Der Standort bestätigt beides.",
                    "L'app ti dice quando partire per arrivare \(early) prima del turno. Calcola da casa o, se sei in un'altra città, da dove ti trovi, e ricalcola mentre ti sposti. Sei arrivato quando il telefono si collega al Wi-Fi dell'hotel e uscito quando si stacca quello di casa; la posizione conferma entrambi."))
        }
    }

    // الشبكة تُحفظ وحدها أول مرة تكون في المكان. الزر لمن يريد إضافتها بيده
    private func network(_ title: String, _ spot: Spot) -> some View {
        let known = !spot.networks.isEmpty, here = spot.match(wifi.current) != .none
        return Button {
            if let id = wifi.current { spot.learn(id); commute.objectWillChange.send() }
        } label: {
            HStack {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                        Text(networkNote(known: known, here: here))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    SettingIcon("wifi", .green)
                }
                Spacer()
                Image(systemName: known ? "checkmark.circle.fill" : "plus.circle")
                    .foregroundStyle(known ? Color.green : Color.secondary)
            }
        }
        .foregroundStyle(.primary)
        .disabled(wifi.current == nil || here)
    }

    private func networkNote(known: Bool, here: Bool) -> String {
        if here { return tr("متصل بها الآن", "Connected now", "Jetzt verbunden", "Connesso ora") }
        if wifi.current == nil {
            return known ? tr("محفوظة", "Saved", "Gespeichert", "Salvata")
                         : tr("تُحفظ وحدها حين تتصل بها هناك", "Saved by itself when you connect there", "Wird dort beim Verbinden von selbst gespeichert", "Si salva da sola quando ti colleghi lì")
        }
        return known ? tr("محفوظة. اضغط لإضافة الشبكة الحالية", "Saved. Tap to add the current network", "Gespeichert. Tippe, um das aktuelle Netz hinzuzufügen", "Salvata. Tocca per aggiungere la rete attuale")
                     : tr("اضغط إذا كنت متصلًا بها الآن", "Tap if you're connected to it now", "Tippe, wenn du gerade damit verbunden bist", "Tocca se sei collegato ora")
    }

    private func distance(_ m: Int) -> String { loc("\(m)") + tr(" متر", " m", " m", " m") }

    private func beforeShift(_ m: Int) -> String {
        let t = minutesText(m)
        return tr("قبل النوبة بـ \(t)", "\(t) before the shift", "\(t) vor der Schicht", "\(t) prima del turno")
    }

    private func place(_ title: String, _ icon: String, _ color: Color, saved: Bool, hint: String,
                       action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                        Text(saved ? tr("محفوظ. \(hint) لتحديثه", "Saved. \(hint) to update it", "Gespeichert. \(hint), um es zu ändern", "Salvato. \(hint) per aggiornarlo") : hint)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    SettingIcon(icon, color)
                }
                Spacer()
                Image(systemName: saved ? "checkmark.circle.fill" : "plus.circle")
                    .foregroundStyle(saved ? Color.green : Color.secondary)
            }
        }
        .foregroundStyle(.primary)
    }

    // MARK: الفريق

    private var team: some View {
        Section {
            HStack {
                SettingLabel(tr("مفتاح الفريق", "Team key", "Team-Schlüssel", "Chiave del team"), "key.fill", Palette.slate)
                SecureField(tr("الصق المفتاح", "Paste the key", "Schlüssel einfügen", "Incolla la chiave"), text: $store.teamKey)
                    .multilineTextAlignment(.trailing)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit { Task { await store.refresh() } }
            }
        } header: {
            Text(tr("الفريق", "Team", "Team", "Team"))
        } footer: {
            Text(tr("المفتاح يفتح نوباتك وجدول زملائك.", "The key opens your shifts and your colleagues' schedule.", "Der Schlüssel öffnet deine Schichten und den Plan deiner Kollegen.", "La chiave apre i tuoi turni e l'orario dei colleghi."))
        }
    }

    // MARK: عن التطبيق

    private var about: some View {
        Section {
            if let at = store.updatedAt {
                LabeledContent(tr("آخر تحديث للجدول", "Schedule updated", "Plan aktualisiert", "Orario aggiornato")) {
                    Text(relativeDayName(at).firstUp + comma + ltr(clockText(at)))
                }
            }
            LabeledContent(tr("الإصدار", "Version", "Version", "Versione")) {
                Text(loc(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                     + " (" + loc(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") + ")")
            }
        } header: {
            Text(tr("عن التطبيق", "About", "Info", "Informazioni"))
        } footer: {
            Text(tr("يتحدّث الجدول وحده عدة مرات في اليوم، وكلما فتحت التطبيق.",
                    "The schedule updates by itself several times a day, and whenever you open the app.",
                    "Der Plan aktualisiert sich mehrmals am Tag von selbst und jedes Mal, wenn du die App öffnest.",
                    "L'orario si aggiorna da solo più volte al giorno, e ogni volta che apri l'app."))
        }
    }
}

// MARK: أيقونات الإعدادات

/// أيقونة بيضاء على مربّع ملوّن، مثل إعدادات النظام
struct SettingIcon: View {
    let name: String
    let color: Color

    init(_ name: String, _ color: Color) {
        self.name = name
        self.color = color
    }

    var body: some View {
        Image(systemName: name)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 29, height: 29)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}

struct SettingLabel: View {
    let title: String
    let icon: String
    let color: Color

    init(_ title: String, _ icon: String, _ color: Color) {
        self.title = title
        self.icon = icon
        self.color = color
    }

    var body: some View {
        Label {
            Text(title)
        } icon: {
            SettingIcon(icon, color)
        }
    }
}
