import SwiftUI

// الخيّاط: لكل نوع من الأيام بدلته. اختر القماش والوردة فتتبدّل أمامك، ومعها الخزانة والقميص والأداة

struct TailorPage: View {
    @State var kind: DayKind
    static var title: String { tr("الخيّاط", "The tailor", "Der Schneider", "Il sarto") }
    var body: some View { Leaf(title: Self.title) { TailorBody(kind: kind == .rest ? .whole : kind) } }
}

struct TailorBody: View {
    @State var kind: DayKind
    @ObservedObject private var attires = Attires.shared
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var angle = 0.0

    var body: some View {
        let a = attires[kind]
        ScrollView {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(DayKind.worn) { k in
                            let on = k == kind
                            Button { UISelectionFeedbackGenerator().selectionChanged(); withAnimation(.snappy(duration: 0.3)) { kind = k }; push() } label: {
                                VStack(spacing: 0) {
                                    Text(k.name).font(.suit(22, on ? .semi : .medium)).foregroundStyle(on ? Ink.chalk : Ink.ash)
                                    Circle().fill(Ink.thread).frame(width: 6, height: 6).opacity(on ? 1 : 0)
                                }
                                .padding(.horizontal, 11).frame(height: 44).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain).accessibilityIdentifier("kind-" + k.rawValue).accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, 12)
                }
                ZStack(alignment: .top) {
                    RadialGradient(colors: [.white.opacity(0.17), .white.opacity(0)], center: UnitPoint(x: 0.5, y: 0.38), startRadius: 10, endRadius: 230)
                    Rectangle().fill(LinearGradient(stops: [.init(color: .white, location: 0), .init(color: Color(hex: 0xB9BCC3), location: 0.30), .init(color: Color(hex: 0x565960), location: 0.62), .init(color: Color(hex: 0x8F9299), location: 1)], startPoint: .top, endPoint: .bottom))
                        .frame(height: 13).shadow(color: .black.opacity(0.55), radius: 8, y: 9).padding(.top, 27)
                    Hanging(attire: a, width: 218, big: true)
                        .id(a.cloth).transition(.opacity.animation(.easeInOut(duration: 0.28)))
                        .rotationEffect(.degrees(angle), anchor: UnitPoint(x: 0.553, y: 0.10))
                }
                .frame(height: 382, alignment: .top)
                .onTapGesture { tap(.soft); push() }
                .accessibilityElement(children: .ignore).accessibilityLabel(kind.name + comma + a.cloth.name + comma + a.flower.name)

                VStack(alignment: .leading, spacing: 14) {
                    Heading(tr("القماش", "Cloth", "Stoff", "Stoffa"))
                    HStack(spacing: 0) {
                        ForEach(Cloth.allCases) { c in
                            let on = a.cloth == c
                            Button { wear(Attire(cloth: c, flower: a.flower)) } label: {
                                VStack(spacing: 4) {
                                    Stud(cloth: c, size: 38).padding(5).overlay { if on { Circle().strokeBorder(Ink.thread, style: StrokeStyle(lineWidth: 2, dash: [5, 3.4])) } }
                                    Text(c.name).font(.suit(18, on ? .semi : .medium)).foregroundStyle(on ? Ink.chalk : Ink.ash).lineLimit(1).minimumScaleFactor(0.6)
                                }
                                .frame(maxWidth: .infinity).contentShape(Rectangle())
                            }
                            .buttonStyle(Squeeze(by: 0.9)).accessibilityLabel(c.name).accessibilityIdentifier("cloth-\(c.rawValue)").accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    Heading(tr("الوردة", "Flower", "Blume", "Fiore")).padding(.top, 6)
                    HStack(spacing: 10) {
                        ForEach(Flower.allCases) { f in
                            let on = a.flower == f
                            Button { wear(Attire(cloth: a.cloth, flower: f)) } label: {
                                VStack(spacing: -2) {
                                    if f == .none { Image(systemName: "circle.slash").font(.system(size: 24, weight: .light)).foregroundStyle(Ink.ash).frame(height: 66) } else { Rose(open: 0.8, flower: f, size: 74).frame(height: 66) }
                                    Text(f.name).font(.suit(18, on ? .semi : .medium)).foregroundStyle(on ? Ink.chalk : Ink.ash).lineLimit(1).minimumScaleFactor(0.6)
                                }
                                .padding(.vertical, 9).padding(.horizontal, 5).frame(maxWidth: .infinity).panel(16)
                                .overlay { if on { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Ink.thread, style: StrokeStyle(lineWidth: 2, dash: [6, 4])) } }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(Squeeze(by: 0.95)).accessibilityLabel(f.name).accessibilityIdentifier("flower-\(f.rawValue)").accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    Button { attires.same(as: a); haptic(.success) } label: { Pill(text: tr("استعملها لكل الأيام", "Use it for every day", "Für alle Tage verwenden", "Usalo per tutti i giorni")) }
                        .buttonStyle(Squeeze()).padding(.top, 10).accessibilityIdentifier("suit-all")
                    Text(tr("لكل نوع من الأيام بدلته. تغيير بدلة الصباح لا يمس بدلة المساء، ويوم الراحة علّاقته فارغة.", "Each kind of day has its own suit. Changing the morning one leaves the evening one alone, and a day off is an empty hanger.", "Jede Tagesart hat ihren eigenen Anzug. Änderst du den für die Frühschicht, bleibt der für die Spätschicht. Ein freier Tag ist ein leerer Bügel.", "Ogni tipo di giornata ha il suo abito. Cambiare quello del mattino non tocca quello della sera, e il riposo è una gruccia vuota."))
                        .font(.suit(18)).foregroundStyle(Ink.ash).padding(.horizontal, 6)
                }
                .padding(.horizontal, 16).padding(.bottom, 36)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
            }
        }
        .scrollIndicators(.hidden)
        .onAppear { push() }
    }

    private func wear(_ a: Attire) {
        guard attires[kind] != a else { return }
        tap()
        withAnimation { attires[kind] = a }
        push()
    }
    private func push() {
        guard !calm, !Demo.still else { return }
        angle = 3.2
        withAnimation(.interpolatingSpring(mass: 1, stiffness: 24, damping: 2.0).speed(1 / Demo.pace)) { angle = 0 }
    }
}
