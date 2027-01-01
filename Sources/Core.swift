import Foundation
import Darwin

enum SyncError: Error, Equatable {
    case invalidConfig   // run.toml ma nieznany format
    case unsafeFile      // zły typ, właściciel lub uprawnienia
    case noAccess        // system odmówił dostępu (EPERM/EACCES)
    case io
}

enum SyncResult: Equatable {
    case updated                 // zapisano nową konfigurację w kontenerze Acrobata
    case unchanged               // kopia w kontenerze jest aktualna
    case cloudSignerNotRunning   // brak run.toml; nieaktualna kopia została usunięta
}

/// Konfiguracja CloudSignera. Parser przepuszcza tylko pięć znanych pól i adresy loopback,
/// bo plik trafia do kontenera Acrobata i steruje tym, z czym łączy się moduł PKCS#11.
struct RunConfig: Equatable {
    let pid: Int32
    let server: UInt16
    let publisher: UInt16
    static let limit = 4096

    init(data: Data) throws {
        guard !data.isEmpty, data.count <= Self.limit,
              data.allSatisfy({ ($0 >= 32 && $0 != 127) || [9, 10, 13].contains($0) }),
              let text = String(data: data, encoding: .utf8) else { throw SyncError.invalidConfig }
        let allowed: Set = ["server.pid", "server.ip", "server.port", "publisher.ip", "publisher.port"]
        var section = ""
        var seenSections = Set<String>()
        var values: [String: String] = [:]
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.components(separatedBy: "#")[0].trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            if line == "[server]" || line == "[publisher]" {
                section = String(line.dropFirst().dropLast())
                guard seenSections.insert(section).inserted else { throw SyncError.invalidConfig }
                continue
            }
            let pair = line.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard pair.count == 2, !section.isEmpty else { throw SyncError.invalidConfig }
            let key = section + "." + pair[0].trimmingCharacters(in: .whitespaces)
            guard allowed.contains(key), values[key] == nil else { throw SyncError.invalidConfig }
            values[key] = pair[1].trimmingCharacters(in: .whitespaces)
        }
        guard Set(values.keys) == allowed,
              values["server.ip"] == "\"127.0.0.1\"",
              values["publisher.ip"] == "\"127.0.0.1\"" else { throw SyncError.invalidConfig }
        func number(_ key: String, _ range: ClosedRange<Int>) throws -> Int {
            guard let v = values[key], !v.isEmpty, v.utf8.allSatisfy({ (48...57).contains($0) }),
                  let n = Int(v), range.contains(n) else { throw SyncError.invalidConfig }
            return n
        }
        let p = try number("server.pid", 2...Int(Int32.max))
        let a = try number("server.port", 1024...65535)
        let b = try number("publisher.port", 1024...65535)
        guard a != b else { throw SyncError.invalidConfig }
        pid = Int32(p); server = UInt16(a); publisher = UInt16(b)
    }

    var canonicalData: Data {
        Data("[server]\npid = \(pid)\nip = \"127.0.0.1\"\nport = \(server)\n[publisher]\nip = \"127.0.0.1\"\nport = \(publisher)\n".utf8)
    }
}

/// Kopiuje ~/.local/share/cloudsigner/run.toml do kontenera Acrobata
/// (<Data>/.local/share/cloudsigner/run.toml), bo Acrobat w trybie chronionym
/// widzi swój kontener jako katalog domowy.
struct Syncer {
    let sourceFile: URL
    let acrobatData: URL
    let uid: uid_t

    static let subpath = [".local", "share", "cloudsigner"]

    init(sourceFile: URL, acrobatData: URL, uid: uid_t = getuid()) {
        self.sourceFile = sourceFile; self.acrobatData = acrobatData; self.uid = uid
    }

    func sync() throws -> SyncResult {
        guard let source = try readSource() else {
            // CloudSigner nie działa. Nieaktualna kopia zawiesza Acrobata przy podpisie,
            // więc lepiej ją usunąć: Acrobat wtedy po prostu nie pokaże certyfikatu.
            try removeDestination()
            return .cloudSignerNotRunning
        }
        let wanted = try RunConfig(data: source).canonicalData
        let dir = try openDestinationDir(create: true)!
        defer { close(dir) }
        if (try? readFile(at: dir, name: "run.toml")) == wanted { return .unchanged }
        try writeAtomically(wanted, dir: dir)
        return .updated
    }

    // MARK: - Odczyt źródła

    private func readSource() throws -> Data? {
        let fd = open(sourceFile.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        if fd < 0 {
            if errno == ENOENT { return nil }
            throw Self.posixError()
        }
        defer { close(fd) }
        return try readChecked(fd)
    }

    private func readFile(at dir: Int32, name: String) throws -> Data? {
        let fd = openat(dir, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        if fd < 0 {
            if errno == ENOENT { return nil }
            throw Self.posixError()
        }
        defer { close(fd) }
        return try readChecked(fd)
    }

    private func readChecked(_ fd: Int32) throws -> Data {
        var st = stat()
        guard fstat(fd, &st) == 0 else { throw Self.posixError() }
        guard st.st_mode & S_IFMT == S_IFREG, st.st_uid == uid, st.st_mode & 0o022 == 0 else {
            throw SyncError.unsafeFile
        }
        guard st.st_size <= Int64(RunConfig.limit) else { throw SyncError.invalidConfig }
        var result = Data()
        var buffer = [UInt8](repeating: 0, count: 1024)
        while true {
            let n = read(fd, &buffer, buffer.count)
            if n < 0 { if errno == EINTR { continue }; throw Self.posixError() }
            if n == 0 { break }
            result.append(contentsOf: buffer.prefix(n))
            guard result.count <= RunConfig.limit else { throw SyncError.invalidConfig }
        }
        return result
    }

    // MARK: - Zapis do kontenera Acrobata

    /// Otwiera <Data>/.local/share/cloudsigner krok po kroku, bez podążania za dowiązaniami.
    /// Zwraca nil, gdy create == false i któregoś katalogu nie ma.
    private func openDestinationDir(create: Bool) throws -> Int32? {
        var fd = open(acrobatData.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { throw Self.posixError() }
        for name in Self.subpath {
            var next = openat(fd, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
            if next < 0 && errno == ENOENT {
                if !create { close(fd); return nil }
                if mkdirat(fd, name, 0o700) != 0 && errno != EEXIST { let e = Self.posixError(); close(fd); throw e }
                next = openat(fd, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
            }
            if next < 0 { let e = Self.posixError(); close(fd); throw e }
            close(fd)
            fd = next
            var st = stat()
            guard fstat(fd, &st) == 0, st.st_uid == uid, st.st_mode & 0o022 == 0 else {
                close(fd); throw SyncError.unsafeFile
            }
        }
        return fd
    }

    private func writeAtomically(_ data: Data, dir: Int32) throws {
        let temp = ".run.toml." + UUID().uuidString + ".tmp"
        let fd = openat(dir, temp, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard fd >= 0 else { throw Self.posixError() }
        var committed = false
        defer { close(fd); if !committed { unlinkat(dir, temp, 0) } }
        try data.withUnsafeBytes { raw in
            var offset = 0
            while offset < raw.count {
                let n = write(fd, raw.baseAddress!.advanced(by: offset), raw.count - offset)
                if n < 0 { if errno == EINTR { continue }; throw Self.posixError() }
                offset += n
            }
        }
        guard fsync(fd) == 0, renameat(dir, temp, dir, "run.toml") == 0 else { throw Self.posixError() }
        committed = true
    }

    private func removeDestination() throws {
        guard let dir = try openDestinationDir(create: false) else { return }
        defer { close(dir) }
        if unlinkat(dir, "run.toml", 0) != 0 && errno != ENOENT { throw Self.posixError() }
    }

    private static func posixError() -> SyncError {
        switch errno {
        case EPERM, EACCES: return .noAccess
        case ELOOP, ENOTDIR: return .unsafeFile   // dowiązanie lub plik zamiast katalogu
        default: return .io
        }
    }
}

/// Prawdziwy katalog domowy, niezależny od HOME (w sandboxie HOME wskazuje kontener tej aplikacji).
func realHomeDirectory() -> URL {
    if let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir {
        return URL(fileURLWithPath: String(cString: dir), isDirectory: true)
    }
    return URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
}
