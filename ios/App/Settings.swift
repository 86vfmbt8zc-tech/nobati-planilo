import SwiftUI

// MARK: الإعدادات
// كل قسم يجيب على سؤال واحد، وتحته سطر يشرح ما يفعله.

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var commute = Commute.shared
    @State private var tested = false

    var body: some View {
        NavigationStack {
            Form {
                reminders
                island
                route
                team
                balance
                about
            }
            .navigationTitle("الإعدادات")
            .alert("تم", isPresented: $tested) {
                Button("حسنًا", role: .cancel) {}
            } message: {
                Text("بعد " + loc("5") + " ثوانٍ يصلك إشعار، وبعد " + loc("20") + " ثانية تنبيه قوي، وتظهر الجزيرة الآن.")
            }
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
                    SettingLabel("التذكير الأول", "bell", .orange)
                }
                Picker(selection: $store.strongMinutes) {
                    Text("ساعة").tag(60)
                    Text("نصف ساعة").tag(30)
                    Text(loc("15") + " دقيقة").tag(15)
                } label: {
                    SettingLabel("التنبيه القوي", "alarm.fill", .orange)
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
            Text("تذكير خفيف أولًا، ثم تنبيه قوي بصوت قبل بداية كل نوبة.")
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
                SettingLabel("إذا كنت بعيدًا", "car.fill", .indigo)
            }
            if commute.auth != .authorizedAlways {
                Button {
                    commute.requestAlways()
                } label: {
                    SettingLabel("اسمح بالموقع «دائمًا»", "location.fill", .orange)
                }
                .foregroundStyle(.orange)
            }
        } header: {
            Text("الطريق إلى العمل")
        } footer: {
            Text("ينبّهك التطبيق متى تنطلق لتصل قبل النوبة بـ " + minutesText(Commute.earlyMinutes) + ". يحسب الطريق من البيت، وإذا كنت في مدينة أخرى يحسبه من موقعك الحالي ويعيد الحساب كلما تنقّلت.")
        }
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
                SettingLabel("مفتاح الفريق", "key.fill", .indigo)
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

    // MARK: رصيد الساعات

    private var balance: some View {
        Section {
            Stepper(value: $store.hoursBalance, in: -100...100, step: 0.25) {
                HStack {
                    SettingLabel("الرصيد", "plusminus", .purple)
                    Spacer()
                    Text(ltr(String(format: "%.2f", store.hoursBalance)) + " ساعة")
                        .foregroundStyle(store.hoursBalance < 0 ? Color.red : Color.secondary)
                }
            }
        } header: {
            Text("رصيد الساعات")
        } footer: {
            Text("الساعات الزائدة أو الناقصة عن عقدك. عدّلها حين يتغير الرقم في كشف الراتب.")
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
