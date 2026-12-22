//
//  LabApp.swift
//  مختبر ختم: يعرض شاشات ختم الجديدة ببيانات تجريبية ليصوّرها المحاكي.
//  لا يدخل في التطبيق الحقيقي.
//

import SwiftUI
import UIKit

@main
struct KhatmLabApp: App {
	init() {
		KhatmText.apply()
		KhatmInstallIsland.clearStale()
	}

	var body: some Scene {
		WindowGroup {
			LabRoot()
				.modifier(KhatmLanguageRoot())
				.tint(KhatmInk.tint)
				.preferredColorScheme(UserDefaults.standard.bool(forKey: "dark") ? .dark : .light)
		}
	}
}

private struct LabApp: Identifiable {
	let id: String
	let name: String
	let version: String
	let color: Color
	let glyph: String
}

private let labApps: [LabApp] = [
	LabApp(id: "miqat", name: "ميقات", version: "1.0 (36)", color: Color(red: 0.13, green: 0.55, blue: 0.33), glyph: "clock.fill"),
	LabApp(id: "daftar", name: "دفتر", version: "2.4", color: Color(red: 0.07, green: 0.10, blue: 0.38), glyph: "book.closed.fill"),
	LabApp(id: "bousla", name: "بوصلة", version: "1.2", color: Color(red: 0.42, green: 0.20, blue: 0.16), glyph: "location.north.fill"),
	LabApp(id: "qr", name: "QRFast", version: "0.9", color: Color(red: 0.20, green: 0.22, blue: 0.26), glyph: "qrcode"),
]

private struct LabIcon: View {
	let app: LabApp
	var body: some View {
		GeometryReader { geo in
			ZStack {
				app.color
				Image(systemName: app.glyph)
					.font(.system(size: geo.size.width * 0.5, weight: .semibold))
					.foregroundStyle(.white)
			}
			.clipShape(RoundedRectangle(cornerRadius: geo.size.width * 0.23, style: .continuous))
		}
	}

	@MainActor
	static func image(_ app: LabApp) -> UIImage? {
		let renderer = ImageRenderer(content: LabIcon(app: app).frame(width: 120, height: 120))
		renderer.scale = 1
		return renderer.uiImage
	}
}

struct LabRoot: View {
	private let _screen = UserDefaults.standard.string(forKey: "screen") ?? "library"

	var body: some View {
		switch _screen {
		case "signing": LabSigning()
		case "island": LabIsland()
		default: LabTabs(screen: _screen)
		}
	}
}

// MARK: - التبويبات

private struct LabTabs: View {
	let screen: String
	@State private var _tab: Int

	init(screen: String) {
		self.screen = screen
		__tab = State(initialValue: screen == "settings" ? 1 : 0)
	}

	var body: some View {
		TabView(selection: $_tab) {
			LabLibrary(screen: screen)
				.tabItem { Label(NSLocalizedString("Library", comment: ""), systemImage: "square.grid.2x2") }
				.tag(0)
			LabSettings()
				.tabItem { Label(LocalizedStringKey("Settings"), systemImage: "gearshape.2") }
				.tag(1)
		}
	}
}

// MARK: - صفحة التطبيقات

private struct LabLibrary: View {
	let screen: String
	@StateObject private var _flow = InstallFlowModel()
	@State private var _installing = false

	var body: some View {
		NavigationStack {
			Group {
				if screen == "empty" {
					KhatmEmptyLibrary(folderName: "للتوقيع", onImport: {})
				} else {
					List {
						Section {
							KhatmAppRow(
								name: labApps[0].name,
								detail: labApps[0].version,
								update: NSLocalizedString("Update Available", comment: "") + " · 1.1",
								dot: .green,
								action: .update,
								icon: { LabIcon(app: labApps[0]) },
								perform: {}
							)
							KhatmAppRow(
								name: labApps[1].name,
								detail: labApps[1].version + " · " + KhatmText.get("Certificate: %@", _days(212)),
								dot: .green,
								action: .install,
								icon: { LabIcon(app: labApps[1]) },
								perform: {}
							)
							KhatmAppRow(
								name: labApps[2].name,
								detail: labApps[2].version + " · " + KhatmText.get("Certificate: %@", _days(6)),
								dot: .orange,
								action: .install,
								icon: { LabIcon(app: labApps[2]) },
								perform: {}
							)
						} header: {
							Text(verbatim: KhatmText.get("My Apps"))
						}
						Section {
							KhatmAppRow(
								name: labApps[3].name,
								detail: labApps[3].version + " · " + KhatmText.get("Not signed"),
								action: .sign,
								icon: { LabIcon(app: labApps[3]) },
								perform: {}
							)
						} header: {
							Text(verbatim: KhatmText.get("Waiting to be signed"))
						}
					}
				}
			}
			.navigationTitle(NSLocalizedString("Library", comment: ""))
			.toolbar {
				ToolbarItem(placement: .topBarTrailing) {
					Image(systemName: "plus")
				}
			}
		}
		.sheet(isPresented: $_installing) {
			InstallFlowView(
				flow: _flow,
				name: labApps[0].name,
				detail: labApps[0].version,
				icon: { LabIcon(app: labApps[0]) },
				onOpen: {},
				onClose: {}
			)
			.presentationDetents([.height(380)])
			.presentationDragIndicator(.visible)
		}
		.onAppear {
			guard screen == "install" else { return }
			let target = UserDefaults.standard.double(forKey: "progress")
			let waiting = UserDefaults.standard.bool(forKey: "waiting")
			let failure = UserDefaults.standard.string(forKey: "failure")
			_flow.start { InstallReading(progress: target, waitingForApproval: waiting, failure: failure) }
			_installing = true
		}
	}

	private func _days(_ count: Int) -> String {
		let formatter = DateComponentsFormatter()
		formatter.allowedUnits = [.day]
		formatter.unitsStyle = .full
		var calendar = Calendar.current
		calendar.locale = KhatmText.formatLocale
		formatter.calendar = calendar
		return formatter.string(from: TimeInterval(count) * 86400) ?? ""
	}
}

// MARK: - الإعدادات

private struct LabSettings: View {
	var body: some View {
		NavigationStack {
			Form {
				Section {
					KhatmLanguagePicker()
				} footer: {
					Text(verbatim: KhatmText.get("Khatm follows the phone language among Arabic, English, French, German and Turkish."))
				}
				Section {
					// نص يمر من SwiftUI ونص يمر من NSLocalizedString: كلاهما يجب أن يتبع اللغة
					Label(LocalizedStringKey("Certificates"), systemImage: "checkmark.seal")
					Label(NSLocalizedString("Signing Options", comment: ""), systemImage: "signature")
					Label(LocalizedStringKey("Installation"), systemImage: "arrow.down.circle")
				}
				Section {
					LabeledContent("int", value: KhatmDigits.int(1234567890))
					LabeledContent("percent", value: KhatmDigits.percent(0.64))
					LabeledContent("clock", value: KhatmDigits.clock(75))
					LabeledContent("seconds", value: KhatmDigits.seconds(0.3))
					LabeledContent("code", value: KhatmText.code + (KhatmText.isHooked ? " (hooked)" : ""))
				}
			}
			.navigationTitle(NSLocalizedString("Settings", comment: ""))
		}
	}
}

// MARK: - شاشة الختم

private struct LabSigning: View {
	@State private var _done = false

	var body: some View {
		HackerSigningView(done: _done)
			.onAppear {
				let after = UserDefaults.standard.double(forKey: "doneAfter")
				guard after > 0 else { return }
				DispatchQueue.main.asyncAfter(deadline: .now() + after) { _done = true }
			}
	}
}

// MARK: - الجزيرة

/// رحلة تثبيت تجريبية كاملة: تجهيز، انتظار الموافقة، إرسال، تثبيت، تم.
private struct LabIsland: View {
	@StateObject private var _flow = InstallFlowModel()
	@State private var _started = Date()
	@State private var _note = "…"

	var body: some View {
		VStack {
			InstallFlowView(
				flow: _flow,
				name: labApps[0].name,
				detail: labApps[0].version,
				icon: { LabIcon(app: labApps[0]) },
				onOpen: {},
				onClose: {}
			)
			.frame(height: 380)
			Text(verbatim: _note)
				.font(.footnote.monospaced())
				.foregroundStyle(.secondary)
			Spacer()
		}
		.onAppear {
			_started = Date()
			_flow.onChange = { flow in KhatmInstallIsland.shared.update(flow) }
			_flow.onDone = {
				KhatmInstallIsland.shared.finish(_flow, hold: 20) { _note = "island ended" }
			}
			let started = _started
			_flow.start {
				let t = Date().timeIntervalSince(started)
				switch t {
				// الانتظار طويل هنا عمدًا: أول رسم للجزيرة في محاكي الخادم بطيء
				case ..<2: return InstallReading(progress: 0.30 * t / 2)
				case ..<45: return InstallReading(progress: 0.30, waitingForApproval: true)
				case ..<48: return InstallReading(progress: 0.54)
				case ..<56: return InstallReading(progress: 0.55 + 0.45 * (t - 48) / 8)
				default: return InstallReading(progress: 1)
				}
			}
			let ok = KhatmInstallIsland.shared.start(appName: labApps[0].name, icon: LabIcon.image(labApps[0]), flow: _flow)
			_note = ok ? "island started" : "island NOT started"
		}
	}
}
