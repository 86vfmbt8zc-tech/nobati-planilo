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
                wake
                reminders
                island
                route
                team
                extras
                about
            }
            .navigationTitle("الإعدادات")
            .alert("تم", isPresented: $tested) {
                Button("حسنًا", role: .cancel) {}
            } message: {
                Text("اخرج إلى الشاشة الرئيسية الآن. بعد ثوانٍ تنفتح الجزيرة كما تنفتح وقت التنبيه.")
            }
        }
    }

    // MARK: الاستيقاظ

    private var wake: some View {
        Section {
            Toggle(isOn: $store.wakeOn) {
                SettingLabel("منبّه الاستيقاظ", "sunrise.fill", Palette.sand)
            }
            if store.wakeOn {
                Stepper(value: $store.wakeMinutes, in: 30...150, step: 5) {
                    SettingLabel("قبل النوبة بـ " + minutesText(store.wakeMinutes), "timer", Palette.sand)
                }
            }
        } header: {
            Text("الصباح")
        } footer: {
            Text("يرنّ وحده قبل كل نوبة صباح، ويتبعها إذا تغيّرت. وإذا كنت في مدينة أخرى أو كان الثلج يؤخّرك، يوقظك أبكر.")
        }
        .onChange(of: store.wakeOn) { Task { await store.schedule() } }
        .onChange(of: store.wakeMinutes) { Task { await store.schedule() } }
    }

    // MARK: ملخص الليلة والروزنامة

    private var extras: some View {
        Section {
            Toggle(isOn: $store.nightOn) {
                SettingLabel("ملخص الغد كل ليلة", "moon.stars.fill", Palette.slate)
            }
            Toggle(isOn: $calendar) {
                SettingLabel("نوباتك في روزنامة الآيفون", "calendar", .red)
            }
        } header: {
            Text("الليلة والروزنامة")
        } footer: {
            Text("يصلك الملخص الساعة " + loc("9") + " ليلًا أو بعد نهاية نوبتك. وتُكتب النوبات في روزنامة خاصة اسمها ميقات.")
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
                SettingLabel("التنبيه قبل النوبة", "bell.fill", .red)
            }
            if store.remindersOn {
                Picker(selection: $store.simpleMinutes) {
                    Text("ساعتان").tag(120)
                    Text("ساعة").tag(60)
                    Text(loc("45") + " دقيقة").tag(45)
                } label: {
                    SettingLabel("التذكير الأول", "bell", Palette.sand)
                }
                Picker(selection: $store.strongMinutes) {
                    Text("ساعة").tag(60)
                    Text("نصف ساعة").tag(30)
                    Text(loc("15") + " دقيقة").tag(15)
                } label: {
                    SettingLabel("التنبيه القوي", "alarm.fill", Palette.sand)
                }
                Button {
                    Task {
                        await store.testNow()
                        tested = true
                    }
                } label: {
                    SettingLabel("جرّب التنبيه الآن", "play.fill", .gray)
                }
                .foregroundStyle(.primary)
            }
        } header: {
            Text("التنبيهات")
        } footer: {
            Text("تنفتح الجزيرة بصوت قبل كل نوبة ثم تصغر وحدها. وإذا أوقف الآيفون التطبيق في الخلفية يصلك إشعار بدلًا منها.")
        }
    }

    // MARK: الجزيرة

    private var island: some View {
        Section {
            Toggle(isOn: $commute.liveEarnings) {
                SettingLabel("الأرباح مباشرة أثناء النوبة", "eurosign", .green)
            }
            Button(role: .destructive) {
                store.stopActivity()
            } label: {
                SettingLabel("أخفِ الجزيرة الآن", "stop.fill", .gray)
            }
        } header: {
            Text("الجزيرة")
        } footer: {
            Text("تعرض الجزيرة ما ربحته وما بقي من نوبتك. ليتجدّد المبلغ والتطبيق مغلق يبقى الموقع يعمل من بداية النوبة إلى نهايتها، ويستهلك القليل من البطارية.")
        }
    }

    // MARK: الطريق

    private var route: some View {
        Section {
            place("البيت", "house.fill", .blue, saved: commute.homeSet, hint: "اضغط وأنت في البيت") {
                commute.setHere(home: true)
            }
            place("مكان العمل", "briefcase.fill", .brown, saved: commute.workSet, hint: "اضغط وأنت في العمل") {
                commute.setHere(home: false)
            }
            network("ويفي البيت", .home)
            network("ويفي الفندق", .work)
            Picker(selection: $commute.zoneRadius) {
                Text(loc("50") + " متر").tag(50.0)
                Text(loc("100") + " متر").tag(100.0)
                Text(loc("150") + " متر").tag(150.0)
            } label: {
                SettingLabel("دائرة البيت", "circle.dashed", .teal)
            }
            Picker(selection: $commute.farTravel) {
                Text("بالسيارة").tag(Travel.car)
                Text("بالنقل العام").tag(Travel.transit)
            } label: {
                SettingLabel("إذا كنت بعيدًا", "car.fill", Palette.slate)
            }
            if commute.auth != .authorizedAlways {
                Button {
                    commute.requestAlways()
                } label: {
                    SettingLabel("اسمح بالموقع «دائمًا»", "location.fill", Palette.sand)
                }
                .foregroundStyle(.red)
            }
        } header: {
            Text("الطريق إلى العمل")
        } footer: {
            Text("ينبّهك التطبيق متى تنطلق لتصل قبل النوبة بـ " + minutesText(commute.earlyMinutes) + ". يحسب الطريق من البيت، وإذا كنت في مدينة أخرى يحسبه من موقعك الحالي ويعيد الحساب كلما تنقّلت. وصولك يُحسب حين يتصل هاتفك بويفي الفندق، وخروجك حين ينقطع ويفي البيت، والموقع يؤكد الاثنين.")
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
                        Text(here ? "متصل بها الآن" : wifi.current == nil ? (known ? "محفوظة" : "تُحفظ وحدها حين تتصل بها هناك")
                             : known ? "محفوظة. اضغط لإضافة الشبكة الحالية" : "اضغط إذا كنت متصلًا بها الآن")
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

    private func place(_ title: String, _ icon: String, _ color: Color, saved: Bool, hint: String,
                       action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                        Text(saved ? "محفوظ. " + hint + " لتحديثه" : hint)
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
                SettingLabel("مفتاح الفريق", "key.fill", Palette.slate)
                SecureField("الصق المفتاح", text: $store.teamKey)
                    .multilineTextAlignment(.trailing)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit { Task { await store.refresh() } }
            }
        } header: {
            Text("الفريق")
        } footer: {
            Text("المفتاح يفتح نوباتك وجدول زملائك.")
        }
    }

    // MARK: عن التطبيق

    private var about: some View {
        Section {
            if let at = store.updatedAt {
                LabeledContent("آخر تحديث للجدول") {
                    Text(relativeDayName(at) + "، " + ltr(clockText(at)))
                }
            }
            LabeledContent("الإصدار") {
                Text(loc(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                     + " (" + loc(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") + ")")
            }
        } header: {
            Text("عن التطبيق")
        } footer: {
            Text("يتحدّث الجدول وحده كل ساعتين تقريبًا، وكلما فتحت التطبيق.")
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
