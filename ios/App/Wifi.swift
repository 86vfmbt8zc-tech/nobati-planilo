import Foundation
import Network

// بصمة شبكة الويفي. اسم الشبكة يحتاج إذنًا من أبل لا يعطيه التوقيع المجاني،
// أما عنوان الموجّه فمتاح: عنوان الإصدار السادس يميّز جهازًا واحدًا، وعنوان الإصدار الرابع يتكرر بين البيوت
struct WifiID: Codable, Hashable {
    var router6: [String]
    var router4: [String]
    var subnet: String

    enum Match { case none, weak, strong }

    func match(_ o: WifiID) -> Match {
        if !Set(router6).isDisjoint(with: o.router6) { return .strong }
        if !router6.isEmpty, !o.router6.isEmpty { return .none }      // جهازان مختلفان بنفس العنوان الشائع
        return !Set(router4).isDisjoint(with: o.router4) && subnet == o.subnet ? .weak : .none
    }
}

@MainActor
final class Wifi: ObservableObject {
    static let shared = Wifi()
    /// الشبكة المتصل بها الآن
    @Published private(set) var current: WifiID?
    var onChange: ((WifiID?) -> Void)?

    private let monitor = NWPathMonitor(requiredInterfaceType: .wifi)
    private var started = false

    func start() {
        guard !started else { return }
        started = true
        monitor.pathUpdateHandler = { path in
            let id = path.status == .satisfied ? Wifi.identify(path) : nil
            Task { @MainActor in
                guard Wifi.shared.current != id else { return }
                Wifi.shared.current = id
                Wifi.shared.onChange?(id)
            }
        }
        monitor.start(queue: DispatchQueue(label: "miqat.wifi"))
    }

    #if DEBUG
    /// المحاكي بلا ويفي حقيقي: التجربة تعطيه الشبكات بيدها
    func fake(_ id: WifiID?) {
        monitor.cancel()
        current = id
        onChange?(id)
    }
    #endif

    private nonisolated static func identify(_ path: NWPath) -> WifiID? {
        var six: [String] = [], four: [String] = []
        for g in path.gateways {
            guard case .hostPort(let host, _) = g else { continue }
            switch host {
            case .ipv6(let a): six.append(a.rawValue.map { String(format: "%02x", $0) }.joined())
            case .ipv4(let a): four.append(a.rawValue.map { String($0) }.joined(separator: "."))
            default: break
            }
        }
        guard !six.isEmpty || !four.isEmpty else { return nil }
        return WifiID(router6: six.sorted(), router4: four.sorted(), subnet: subnet() ?? "")
    }

    // نطاق العناوين على واجهة الويفي، مثل 192.168.1.0
    private nonisolated static func subnet() -> String? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return nil }
        defer { freeifaddrs(list) }
        var p = list
        while let i = p {
            defer { p = i.pointee.ifa_next }
            guard String(cString: i.pointee.ifa_name) == "en0",
                  let addr = i.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET),
                  let mask = i.pointee.ifa_netmask else { continue }
            let a = addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { UInt32(bigEndian: $0.pointee.sin_addr.s_addr) }
            let m = mask.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { UInt32(bigEndian: $0.pointee.sin_addr.s_addr) }
            let n = a & m
            return "\(n >> 24).\((n >> 16) & 255).\((n >> 8) & 255).\(n & 255)"
        }
        return nil
    }
}

// الشبكات المعروفة لكل مكان. الفندق فيه أكثر من شبكة، فنحفظ آخر ست
enum Spot: String {
    case home, work

    var networks: [WifiID] {
        get {
            UserDefaults.standard.data(forKey: "wifi-" + rawValue).flatMap { try? JSONDecoder().decode([WifiID].self, from: $0) } ?? []
        }
        nonmutating set {
            UserDefaults.standard.set(try? JSONEncoder().encode(Array(newValue.suffix(6))), forKey: "wifi-" + rawValue)
        }
    }

    func learn(_ id: WifiID) {
        guard !networks.contains(where: { $0.match(id) != .none }) else { return }
        networks.append(id)
    }

    func match(_ id: WifiID?) -> WifiID.Match {
        guard let id else { return .none }
        let all = networks.map { $0.match(id) }
        return all.contains(.strong) ? .strong : all.contains(.weak) ? .weak : .none
    }
}
