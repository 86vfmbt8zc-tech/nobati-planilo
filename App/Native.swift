import ContactsUI
import EventKit
import EventKitUI
import UniformTypeIdentifiers
import PassKit
import QuickLook
import UIKit
import VisionKit

/// شاشات النظام نفسها: ماسح الوثائق، جهات الاتصال، المعاينة، المشاركة
@MainActor
enum Native {
    private static var keep: NSObject?
    private static weak var previewing: UIViewController?

    private static var top: UIViewController? {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first { $0.activationState != .background }
        var vc = scene?.windows.first { $0.isKeyWindow }?.rootViewController ?? scene?.windows.first?.rootViewController
        while let next = vc?.presentedViewController, !next.isBeingDismissed { vc = next }
        return vc
    }

    static var canScan: Bool { VNDocumentCameraViewController.isSupported }

    /// صور الصفحات بعد القص، أو فارغة إذا أُلغي المسح
    static func scan() async -> [UIImage] {
        guard canScan, let top else { return [] }
        return await withCheckedContinuation { c in
            let d = ScanDelegate { c.resume(returning: $0) }
            let vc = VNDocumentCameraViewController()
            vc.delegate = d
            vc.isModalInPresentation = true
            keep = d
            top.present(vc, animated: true)
        }
    }

    static var canShoot: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    /// صورة واحدة بالكاميرا العادية
    static func shoot() async -> UIImage? {
        guard canShoot, let top else { return nil }
        return await withCheckedContinuation { c in
            let d = ShotDelegate { c.resume(returning: $0) }
            let vc = UIImagePickerController()
            vc.sourceType = .camera
            vc.delegate = d
            vc.isModalInPresentation = true
            keep = d
            top.present(vc, animated: true)
        }
    }

    /// ملف من تطبيق الملفات. النظام يعطينا نسخة، فيعمل أيضًا مع التطبيقات الموقّعة شخصيًا
    static func file(_ types: [UTType]) async -> URL? {
        guard let top else { return nil }
        return await withCheckedContinuation { c in
            let d = FileDelegate { c.resume(returning: $0) }
            let vc = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
            vc.allowsMultipleSelection = false
            vc.delegate = d
            vc.presentationController?.delegate = d
            keep = d
            top.present(vc, animated: true)
        }
    }

    /// مجلد تختاره أنت، ويبقى معنا إذن الكتابة فيه
    static func folder() async -> URL? {
        if let u = Demo.folder { return u }
        guard let top else { return nil }
        return await withCheckedContinuation { c in
            let d = FileDelegate { c.resume(returning: $0) }
            let vc = UIDocumentPickerViewController(forOpeningContentTypes: [.folder])
            vc.delegate = d
            vc.presentationController?.delegate = d
            keep = d
            top.present(vc, animated: true)
        }
    }

    /// محتوى ملف، من تطبيقنا أو من تطبيق آخر، مع انتظاره إذا كان في السحابة
    static func load(_ u: URL) async -> (Data, String)? {
        let open = u.startAccessingSecurityScopedResource()
        defer { if open { u.stopAccessingSecurityScopedResource() } }
        let d = await Task.detached(priority: .userInitiated) { () -> Data? in
            if let d = try? Data(contentsOf: u) { return d }
            var out: Data?
            NSFileCoordinator().coordinate(readingItemAt: u, options: [], error: nil) { out = try? Data(contentsOf: $0) }
            return out
        }.value
        return d.map { ($0, u.lastPathComponent) }
    }

    static func contact() async -> (name: String, phone: String)? {
        guard let top else { return nil }
        return await withCheckedContinuation { c in
            let d = ContactDelegate { c.resume(returning: $0) }
            let vc = CNContactPickerViewController()
            vc.delegate = d
            vc.displayedPropertyKeys = [CNContactPhoneNumbersKey]
            vc.predicateForEnablingContact = NSPredicate(format: "phoneNumbers.@count > 0")
            vc.predicateForSelectionOfContact = NSPredicate(format: "phoneNumbers.@count == 1")
            vc.isModalInPresentation = true
            keep = d
            top.present(vc, animated: true)
        }
    }

    static func preview(_ url: URL, title: String) {
        guard let top else { return }
        let d = PreviewSource(url: url, title: title)
        let vc = QLPreviewController()
        vc.dataSource = d
        vc.delegate = d
        keep = d
        previewing = vc
        top.present(vc, animated: true)
    }
    /// شاشة أبل نفسها: تعرض البطاقة، وأنت تلمس «إضافة»
    static func wallet(_ l: [PKPass]) {
        guard let top, !l.isEmpty, PKAddPassesViewController.canAddPasses(), let vc = PKAddPassesViewController(passes: l) else { return }
        top.present(vc, animated: true)
    }
    static func closePreview() { previewing?.dismiss(animated: false) }

    /// نسخة باسم مفهوم، تُحذف بعد المشاركة
    static func share(_ data: Data, name: String) { share([(data, name)]) }
    static func share(_ files: [(Data, String)]) {
        guard let top, !files.isEmpty else { return }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        var out: [URL] = []
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            for (data, name) in files {
                let f = dir.appendingPathComponent(name.components(separatedBy: CharacterSet(charactersIn: "/\\:")).joined(separator: " "))
                try data.write(to: f, options: [.atomic, .completeFileProtection])
                out.append(f)
            }
        } catch { return }
        let vc = UIActivityViewController(activityItems: out, applicationActivities: nil)
        vc.completionWithItemsHandler = { _, _, _, _ in try? FileManager.default.removeItem(at: dir) }
        vc.popoverPresentationController?.sourceView = top.view
        top.present(vc, animated: true)
    }

    /// موعد في تقويم أبل، بشاشتها هي: تراه وتحفظه أنت
    static func remind(_ title: String, _ day: Date, monthly: Bool = false) {
        guard let top else { return }
        let store = EKEventStore(), e = EKEvent(eventStore: store), vc = EKEventEditViewController(), d = EventDelegate()
        e.title = title
        e.isAllDay = true
        e.startDate = day
        e.endDate = day
        e.addAlarm(EKAlarm(relativeOffset: -15 * 3600))
        if monthly { e.addRecurrenceRule(EKRecurrenceRule(recurrenceWith: .monthly, interval: 1, end: nil)) }
        vc.eventStore = store
        vc.event = e
        vc.editViewDelegate = d
        keep = d
        top.present(vc, animated: true)
    }
    private final class EventDelegate: NSObject, EKEventEditViewDelegate {
        func eventEditViewController(_ c: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) { c.dismiss(animated: true) }
    }

    private final class ScanDelegate: NSObject, VNDocumentCameraViewControllerDelegate {
        private var done: (([UIImage]) -> Void)?
        init(_ done: @escaping ([UIImage]) -> Void) { self.done = done }
        private func finish(_ vc: UIViewController, _ l: [UIImage]) {
            let d = done
            done = nil
            vc.dismiss(animated: true) { d?(l) }
        }
        func documentCameraViewController(_ c: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            finish(c, (0..<scan.pageCount).map { Paper.shrink(scan.imageOfPage(at: $0), to: 2600) })
        }
        func documentCameraViewControllerDidCancel(_ c: VNDocumentCameraViewController) { finish(c, []) }
        func documentCameraViewController(_ c: VNDocumentCameraViewController, didFailWithError error: Error) { finish(c, []) }
    }

    private final class ShotDelegate: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private var done: ((UIImage?) -> Void)?
        init(_ done: @escaping (UIImage?) -> Void) { self.done = done }
        private func finish(_ vc: UIViewController, _ im: UIImage?) {
            let d = done
            done = nil
            vc.dismiss(animated: true) { d?(im) }
        }
        func imagePickerController(_ p: UIImagePickerController, didFinishPickingMediaWithInfo i: [UIImagePickerController.InfoKey: Any]) { finish(p, (i[.originalImage] as? UIImage).map { Paper.shrink($0, to: 2600) }) }
        func imagePickerControllerDidCancel(_ p: UIImagePickerController) { finish(p, nil) }
    }

    private final class FileDelegate: NSObject, UIDocumentPickerDelegate, UIAdaptivePresentationControllerDelegate {
        private var done: ((URL?) -> Void)?
        init(_ done: @escaping (URL?) -> Void) { self.done = done }
        private func finish(_ u: URL?) {
            let d = done
            done = nil
            d?(u)
        }
        func documentPicker(_ c: UIDocumentPickerViewController, didPickDocumentsAt l: [URL]) { finish(l.first) }
        func documentPickerWasCancelled(_ c: UIDocumentPickerViewController) { finish(nil) }
        func presentationControllerDidDismiss(_ p: UIPresentationController) { finish(nil) }
    }

    private final class ContactDelegate: NSObject, CNContactPickerDelegate {
        private var done: (((name: String, phone: String)?) -> Void)?
        init(_ done: @escaping ((name: String, phone: String)?) -> Void) { self.done = done }
        private func finish(_ c: CNContact?, _ phone: CNPhoneNumber?) {
            let d = done
            done = nil
            guard let c, let phone else { d?(nil); return }
            let n = CNContactFormatter.string(from: c, style: .fullName) ?? c.organizationName
            d?((n.isEmpty ? phone.stringValue : n, phone.stringValue))
        }
        func contactPickerDidCancel(_ p: CNContactPickerViewController) { finish(nil, nil) }
        func contactPicker(_ p: CNContactPickerViewController, didSelect c: CNContact) { finish(c, c.phoneNumbers.first?.value) }
        func contactPicker(_ p: CNContactPickerViewController, didSelect prop: CNContactProperty) { finish(prop.contact, prop.value as? CNPhoneNumber) }
    }

    private final class PreviewSource: NSObject, QLPreviewControllerDataSource, QLPreviewControllerDelegate {
        final class Item: NSObject, QLPreviewItem {
            let previewItemURL: URL?
            let previewItemTitle: String?
            init(_ u: URL, _ t: String) { previewItemURL = u; previewItemTitle = t }
        }
        let item: Item
        init(url: URL, title: String) { item = Item(url, title) }
        func numberOfPreviewItems(in c: QLPreviewController) -> Int { 1 }
        func previewController(_ c: QLPreviewController, previewItemAt i: Int) -> QLPreviewItem { item }
        func previewController(_ c: QLPreviewController, editingModeFor p: QLPreviewItem) -> QLPreviewItemEditingMode { .disabled }
    }
}
