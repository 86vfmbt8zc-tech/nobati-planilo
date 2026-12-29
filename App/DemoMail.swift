import Foundation

#if DEBUG && targetEnvironment(simulator)
/// خادم بريد وهمي للتصوير في المحاكي، برسائل مخترعة. لا أثر له في التطبيق على الهاتف
final class DemoMail: Wire {
    private var out = Data("* OK Gimap ready\r\n".utf8)
    private let box: [(uid: Int, raw: Data)]
    init(_ b: [(Int, String)] = DemoMail.sample) { box = b.map { ($0.0, Data($0.1.replacingOccurrences(of: "\n", with: "\r\n").utf8)) } }

    func close() {}
    func read() async throws -> Data { try? await Task.sleep(for: .milliseconds(25)); let k = min(1400, out.count), d = Data(out.prefix(k)); out = Data(out.dropFirst(k)); return d }
    func send(_ d: Data) async throws {
        let s = String(decoding: d, as: UTF8.self), t = s.prefix { $0 != " " }
        func say(_ x: String) { out += Data((x + "\r\n").utf8) }
        func ok() { say("\(t) OK Success") }
        if s.contains("LOGIN") { if s.contains("wrong") { say("\(t) NO [AUTHENTICATIONFAILED] Invalid credentials (Failure)") } else { ok() } }
        else if s.contains("LIST") { say(#"* LIST (\HasNoChildren) "/" "INBOX""#); say(#"* LIST (\All \HasNoChildren) "/" "[Gmail]/&BkMGRA- &BicGRAYoBjEGSgYv-""#); ok() }
        else if s.contains("UID SEARCH") {
            // تذكرة القطار لا تصنّفها قوقل حجزًا: لا تظهر إلا لمن يبحث عن القطار
            let scan = s.contains("category:reservations"), train = s.contains("trenitalia")
            say("* SEARCH " + box.filter { m in m.uid == 15 ? train || box.count == 1 : scan || !train }.map { String($0.uid) }.joined(separator: " ")); ok()
        }
        else if s.contains("UID FETCH") {
            let want = Set(s.components(separatedBy: "UID FETCH ")[1].prefix { $0 != " " }.split(separator: ",").compactMap { Int($0) })
            for m in box where want.contains(m.uid) {
                let part = s.contains("HEADER.FIELDS") ? m.raw[..<(m.raw.range(of: Data("\r\n\r\n".utf8))?.upperBound ?? m.raw.endIndex)] : m.raw[...]
                say("* 1 FETCH (UID \(m.uid) RFC822.SIZE \(m.raw.count) BODY[] {\(part.count)}"); out += Data(part); say(")")
            }
            ok()
        } else { ok() }
    }

    private static func day(_ n: Int, _ f: String) -> String {
        let d = DateFormatter()
        d.locale = Locale(identifier: "en_US_POSIX")
        d.dateFormat = f
        return d.string(from: Date().addingTimeInterval(Double(n) * 86400))
    }
    /// تذكرة بصيغة رسائل شركات الطيران، ثم رسالة ثانية عن الرحلة نفسها، ثم فندق ببيانات مخفية، ثم حجز لم يكتمل
    static var sample: [(Int, String)] {
        [(11, """
        Subject: Your reservation info
        From: "Confirmation" <confirmation@example.com>
        Date: \(day(-20, "EEE, d MMM yyyy HH:mm:ss")) +0000
        Content-Type: text/html; charset=utf-8

        \(ticket)
        """), (12, """
        Subject: Discover our services plus
        From: contact@example.com
        Date: \(day(-19, "EEE, d MMM yyyy HH:mm:ss")) +0000
        Content-Type: text/html; charset=utf-8

        <p>Dear Mario Rossi,</p><p>Your booking is confirmed !</p><p>BJ123 De Verona-Villafranca (VRN) vers Carthage (TUN) - \(day(31, "dd MMM yyyy")) à 10:20</p>
        """), (13, """
        Subject: =?UTF-8?Q?Prenotazione_confermata_presso_Hotel_Aurora?=
        From: "Hotel Aurora" <booking@example.com>
        Date: \(day(-12, "EEE, d MMM yyyy HH:mm:ss")) +0000
        Content-Type: text/html; charset=utf-8

        <script type="application/ld+json">{"@type":"LodgingReservation","reservationNumber":"000000000","underName":{"name":"Mario Rossi"},"reservationFor":{"@type":"LodgingBusiness","name":"Hotel Aurora","address":{"streetAddress":"Via Esempio 1","addressLocality":"Verona"}},"checkinTime":"\(day(30, "yyyy-MM-dd"))T15:00:00+01:00","checkoutTime":"\(day(31, "yyyy-MM-dd"))T10:00:00+01:00"}</script>
        <h2>Hotel Aurora</h2><p>Grazie Mario, la tua prenotazione è confermata.</p>
        """), (14, """
        Subject: Complete your booking
        From: contact@example.com
        Date: \(day(-22, "EEE, d MMM yyyy HH:mm:ss")) +0000
        Content-Type: text/html; charset=utf-8

        <p>Dear Mario Rossi,</p><p>Reservation reference : 21YYYY BJ123 De Verona (VRN) vers Carthage (TUN) prévu le \(day(31, "dd MMM yyyy")) à 10:20 was not finalized</p>
        """), train]
    }
    /// تذكرتا قطار لمسافرين في رسالة واحدة، كما ترسلها شركات القطار. كل ما فيها مخترع
    static var train: (Int, String) {
        let d = day(31, "dd/MM/yyyy")
        func one(_ n: String, _ s: String) -> String {
            "<tr><td><b>Frecciarossa 9999</b> of \(d)</td></tr><tr><td>Bolzano Bozen (05:55) - Bologna Centrale (08:32)</td></tr><tr><td>Passenger</td><td>\(n)</td></tr><tr><td>Coach/Seat</td><td>7/\(s)</td></tr><tr><td>PNR</td><td>ABC123</td></tr><tr><td>Buyer</td><td>Mario Rossi</td></tr>"
        }
        return (15, """
        Subject: Il tuo biglietto
        From: "Treni" <biglietti@example.com>
        Date: \(day(-1, "EEE, d MMM yyyy HH:mm:ss")) +0000
        Content-Type: text/html; charset=utf-8

        <html><body><h2>Treno Bolzano Bologna</h2><table>\(one("Mario Rossi", "12D"))</table><table>\(one("Lucia Bianchi", "11D"))</table><p><a href="https://www.example.com/wallet/apple?resourceId=000"><img alt="Add to Apple Wallet" src="cid:apple_wallet_badge"></a></p></body></html>
        """)
    }
    static var ticket: String {
        """
        <html><head><title>*|MC:SUBJECT|*</title><style>td{font:14px Arial}</style></head><body><center><table width="600"><tr><td><p><b>RESERVATION NUMBER (PNR):</b> 21XXXX</p><p>DEAR<br/>MARIO ROSSI,</p><p>Thank you for choosing us</p></td></tr>
        <tr><td><h3>FLIGHT</h3><h1>\(day(31, "dd MMMM yyyy").uppercased())</h1></td></tr>
        <tr><td><table><tbody><tr><td><span>FROM</span></td><td></td><td><font>TO</font></td></tr><tr><td width="40%"><h1>VRN</h1><h1>10:20</h1><span>Verona-Villafranca(VRN)</span></td><td width="20%"><img src="x.gif"></td><td width="40%"><h1>TUN</h1><h1>12:05</h1><span>Tunis</span></td></tr></tbody></table>
        <table align="right"><tr><td>FLIGHT NUMBER</td><td>CLASS</td></tr><tr><td><h2>BJ 123</h2></td><td><h2>X</h2></td></tr></table></td></tr>
        <tr><td><h3>PASSENGERS</h3><p>Mr. MARIO ROSSI</p></td></tr></table></center></body></html>
        """
    }
}
#endif
