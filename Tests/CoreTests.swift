import Foundation

var failures = 0
var checks = 0
func check(_ ok: Bool, _ label: String, line: Int = #line) {
    checks += 1
    if !ok { failures += 1; print("FAIL [\(line)] \(label)") }
}
func throwsError(_ expected: SyncError, _ body: () throws -> Any) -> Bool {
    do { _ = try body(); return false } catch let e as SyncError { return e == expected } catch { return false }
}

let valid = "[server]\npid = 1234\nip = \"127.0.0.1\"\nport = 49694\n[publisher]\nip = \"127.0.0.1\"\nport = 49695\n"

// --- Parser ---
check((try? RunConfig(data: Data(valid.utf8))) != nil, "poprawny plik")
check((try? RunConfig(data: Data(("# komentarz\n" + valid).utf8))) != nil, "komentarz")
check(try! RunConfig(data: Data(valid.utf8)).canonicalData == Data(valid.utf8), "postać kanoniczna")
for (bad, label) in [
    ("", "pusty"),
    (valid.replacingOccurrences(of: "127.0.0.1\"\nport = 49694", with: "10.0.0.1\"\nport = 49694"), "adres spoza loopback"),
    (valid.replacingOccurrences(of: "49695", with: "49694"), "te same porty"),
    (valid.replacingOccurrences(of: "49695", with: "80"), "port < 1024"),
    (valid.replacingOccurrences(of: "49695", with: "70000"), "port > 65535"),
    (valid.replacingOccurrences(of: "pid = 1234", with: "pid = 1"), "pid < 2"),
    (valid + "extra = 1\n", "nieznane pole"),
    (valid + "[server]\n", "powtórzona sekcja"),
    (valid.replacingOccurrences(of: "pid = 1234\n", with: ""), "brak pola"),
    (valid.replacingOccurrences(of: "port = 49694", with: "port = -5"), "liczba ujemna"),
    ("x = 1\n" + valid, "pole poza sekcją"),
    (String(repeating: "#", count: 5000), "za duży"),
] {
    check(throwsError(.invalidConfig) { try RunConfig(data: Data(bad.utf8)) }, "odrzuca: \(label)")
}

// --- Synchronizacja na katalogach tymczasowych ---
let root = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("cs-test-" + UUID().uuidString)
let home = root.appendingPathComponent("home")
let srcDir = home.appendingPathComponent(".local/share/cloudsigner")
let src = srcDir.appendingPathComponent("run.toml")
let data = home.appendingPathComponent("Library/Containers/com.adobe.Acrobat.Pro/Data")
let dst = data.appendingPathComponent(".local/share/cloudsigner/run.toml")
let fm = FileManager.default
try! fm.createDirectory(at: srcDir, withIntermediateDirectories: true)
try! fm.createDirectory(at: data, withIntermediateDirectories: true)
defer { try? fm.removeItem(at: root) }
let syncer = Syncer(sourceFile: src, acrobatData: data)

check((try? syncer.sync()) == .cloudSignerNotRunning, "brak źródła i celu")
check(!fm.fileExists(atPath: dst.path), "nic nie utworzono bez źródła")

try! Data(("# z CloudSignera\n" + valid).utf8).write(to: src)
check((try? syncer.sync()) == .updated, "pierwsza synchronizacja tworzy katalogi i plik")
check(fm.contents(atPath: dst.path) == Data(valid.utf8), "cel ma postać kanoniczną")
let perms = (try? fm.attributesOfItem(atPath: dst.path)[.posixPermissions] as? Int) ?? -1
check(perms == 0o600, "cel ma prawa 0600")
check((try? syncer.sync()) == .unchanged, "druga synchronizacja bez zmian")

let restarted = valid.replacingOccurrences(of: "49694", with: "62855").replacingOccurrences(of: "49695", with: "62856")
try! Data(restarted.utf8).write(to: src)
check((try? syncer.sync()) == .updated, "nowe porty po restarcie CloudSignera")
check(fm.contents(atPath: dst.path) == Data(restarted.utf8), "cel ma nowe porty")

try! Data("zepsuty".utf8).write(to: src)
check(throwsError(.invalidConfig) { try syncer.sync() }, "zły format źródła")
check(fm.contents(atPath: dst.path) == Data(restarted.utf8), "zły format nie nadpisuje celu")

try! fm.removeItem(at: src)
check((try? syncer.sync()) == .cloudSignerNotRunning, "zamknięty CloudSigner")
check(!fm.fileExists(atPath: dst.path), "nieaktualna kopia usunięta")

// dowiązanie w miejscu źródła
let elsewhere = root.appendingPathComponent("other.toml")
try! Data(valid.utf8).write(to: elsewhere)
try! fm.createSymbolicLink(at: src, withDestinationURL: elsewhere)
check(throwsError(.unsafeFile) { try syncer.sync() }, "odrzuca dowiązanie jako źródło")
try! fm.removeItem(at: src)

// dowiązanie w ścieżce celu
try! Data(valid.utf8).write(to: src)
try! fm.removeItem(at: data.appendingPathComponent(".local"))
let trap = root.appendingPathComponent("trap")
try! fm.createDirectory(at: trap, withIntermediateDirectories: true)
try! fm.createSymbolicLink(at: data.appendingPathComponent(".local"), withDestinationURL: trap)
check(throwsError(.unsafeFile) { try syncer.sync() }, "odrzuca dowiązanie w ścieżce celu")
check((try? fm.contentsOfDirectory(atPath: trap.path))?.isEmpty == true, "nic nie zapisano przez dowiązanie")
try! fm.removeItem(at: data.appendingPathComponent(".local"))

// źródło zapisywalne dla innych
try! fm.setAttributes([.posixPermissions: 0o666], ofItemAtPath: src.path)
check(throwsError(.unsafeFile) { try syncer.sync() }, "odrzuca źródło zapisywalne dla innych")
try! fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: src.path)
check((try? syncer.sync()) == .updated, "po poprawie praw działa")

// brak dostępu do kontenera
try! fm.setAttributes([.posixPermissions: 0o000], ofItemAtPath: data.path)
check(throwsError(.noAccess) { try syncer.sync() }, "brak dostępu zgłaszany jako noAccess")
try! fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: data.path)

// brak pozostawionych plików tymczasowych
let leftovers = (try? fm.contentsOfDirectory(atPath: dst.deletingLastPathComponent().path)) ?? []
check(leftovers == ["run.toml"], "brak plików tymczasowych: \(leftovers)")

print("\(checks - failures)/\(checks) sprawdzeń OK")
exit(failures == 0 ? 0 : 1)
