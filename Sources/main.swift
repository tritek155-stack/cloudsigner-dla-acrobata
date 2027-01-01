import AppKit
import ServiceManagement

let acrobatBundleID = "com.adobe.Acrobat.Pro"
let bookmarkKey = "AcrobatDataBookmark"

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let home = realHomeDirectory()
    private lazy var sourceFile = home.appendingPathComponent(".local/share/cloudsigner/run.toml")
    private lazy var expectedData = home.appendingPathComponent("Library/Containers/\(acrobatBundleID)/Data", isDirectory: true)

    private var statusItem: NSStatusItem!
    private let statusLine = NSMenuItem(title: "Sprawdzam…", action: nil, keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Uruchamiaj po zalogowaniu", action: #selector(toggleLogin), keyEquivalent: "")
    private var syncer: Syncer?
    private var grantedURL: URL?
    private var timer: Timer?

    func applicationDidFinishLaunching(_ note: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let menu = NSMenu()
        statusLine.isEnabled = false
        menu.addItem(statusLine)
        menu.addItem(.separator())
        loginItem.target = self
        menu.addItem(loginItem)
        let regrant = NSMenuItem(title: "Nadaj dostęp do Acrobata ponownie…", action: #selector(askForAccess), keyEquivalent: "")
        regrant.target = self
        menu.addItem(regrant)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Zakończ", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = menu
        setStatus("Sprawdzam…", symbol: "hourglass")

        guard FileManager.default.fileExists(atPath: expectedData.path) else {
            alert("Nie znaleziono danych Adobe Acrobat",
                  "Otwórz raz Adobe Acrobat, zamknij go (⌘Q) i uruchom tę aplikację ponownie.")
            NSApp.terminate(nil)
            return
        }

        if !restoreAccess() {
            // Pierwsze uruchomienie: wyjaśnij, poproś o dostęp i włącz autostart.
            alert("CloudSigner dla Acrobata",
                  "Ta aplikacja dba o to, żeby Adobe Acrobat widział Twój certyfikat z CloudSignera.\n\n" +
                  "W następnym oknie kliknij przycisk „Zezwól”. Robisz to tylko raz.")
            askForAccess()
            if grantedURL != nil, SMAppService.mainApp.status != .enabled {
                try? SMAppService.mainApp.register()
            }
        }
        refreshLoginItem()

        // UPROSZCZENIE: sprawdzanie co 2 s zamiast obserwacji zdarzeń systemu plików.
        // Plik ma kilkaset bajtów, a CloudSigner usuwa i tworzy go na nowo przy każdym starcie,
        // co komplikuje obserwację. Zmienić, gdyby trzeba było reagować natychmiast.
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.tick() }
        tick()
    }

    // MARK: - Dostęp do kontenera Acrobata

    /// Odtwarza zapamiętaną zgodę użytkownika na folder danych Acrobata.
    private func restoreAccess() -> Bool {
        guard let data = UserDefaults.standard.data(forKey: bookmarkKey) else { return false }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data, options: [.withSecurityScope, .withoutUI],
                                 bookmarkDataIsStale: &stale),
              isExpectedFolder(url), url.startAccessingSecurityScopedResource() else {
            UserDefaults.standard.removeObject(forKey: bookmarkKey)
            return false
        }
        useGrant(url)
        if stale, let fresh = try? url.bookmarkData(options: .withSecurityScope) {
            UserDefaults.standard.set(fresh, forKey: bookmarkKey)
        }
        return true
    }

    @objc private func askForAccess() {
        while true {
            let panel = NSOpenPanel()
            panel.directoryURL = expectedData
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            panel.allowsMultipleSelection = false
            panel.showsHiddenFiles = false
            panel.prompt = "Zezwól"
            panel.message = "Kliknij „Zezwól”, aby aplikacja mogła przekazywać Acrobatowi ustawienia CloudSignera. Nie zmieniaj wybranego folderu."
            NSApp.activate(ignoringOtherApps: true)
            guard panel.runModal() == .OK, let url = panel.url else {
                if grantedURL == nil { setStatus("Brak dostępu do Acrobata — kliknij tutaj i nadaj dostęp", symbol: "exclamationmark.triangle") }
                return
            }
            guard isExpectedFolder(url) else {
                alert("Wybrano inny folder", "Nie zmieniaj folderu w oknie — po prostu kliknij „Zezwól”.")
                continue
            }
            guard url.startAccessingSecurityScopedResource(),
                  let bookmark = try? url.bookmarkData(options: .withSecurityScope) else {
                alert("Nie udało się uzyskać dostępu", "Spróbuj ponownie.")
                continue
            }
            UserDefaults.standard.set(bookmark, forKey: bookmarkKey)
            useGrant(url)
            tick()
            return
        }
    }

    private func useGrant(_ url: URL) {
        grantedURL?.stopAccessingSecurityScopedResource()
        grantedURL = url
        syncer = Syncer(sourceFile: sourceFile, acrobatData: url)
    }

    private func isExpectedFolder(_ url: URL) -> Bool {
        url.isFileURL && url.resolvingSymlinksInPath().standardizedFileURL.path == expectedData.standardizedFileURL.path
    }

    // MARK: - Synchronizacja

    private func tick() {
        guard let syncer else { return }
        do {
            switch try syncer.sync() {
            case .unchanged:
                setStatus("Gotowe — możesz podpisywać w Acrobacie", symbol: "checkmark.seal")
            case .updated:
                setStatus("Gotowe — możesz podpisywać w Acrobacie", symbol: "checkmark.seal")
                if isAcrobatRunning() {
                    // Otwarty Acrobat trzyma stare porty: wiadomo, że restart Acrobata to naprawia,
                    // a odświeżenie bez restartu nie zostało sprawdzone.
                    alert("Uruchom ponownie Adobe Acrobat",
                          "CloudSigner zmienił ustawienia połączenia.\n\nZapisz dokumenty, zamknij Acrobata (⌘Q) i otwórz go ponownie — wtedy podpis zadziała.")
                }
            case .cloudSignerNotRunning:
                setStatus("Uruchom CloudSigner, aby podpisywać", symbol: "pause.circle")
            }
        } catch SyncError.noAccess {
            setStatus("Brak dostępu do Acrobata — wybierz „Nadaj dostęp…”", symbol: "exclamationmark.triangle")
        } catch SyncError.invalidConfig {
            setStatus("Nieznany format ustawień CloudSignera", symbol: "exclamationmark.triangle")
        } catch SyncError.unsafeFile {
            setStatus("Pliki ustawień mają nieprawidłowe uprawnienia", symbol: "exclamationmark.triangle")
        } catch {
            setStatus("Błąd zapisu ustawień — spróbuję ponownie", symbol: "exclamationmark.triangle")
        }
    }

    private func isAcrobatRunning() -> Bool {
        NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == acrobatBundleID }
    }

    // MARK: - Interfejs

    private func setStatus(_ text: String, symbol: String) {
        guard statusLine.title != text else { return }
        statusLine.title = text
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "CloudSigner: " + text)
        image?.isTemplate = true
        statusItem.button?.image = image
        statusItem.button?.toolTip = "CloudSigner dla Acrobata: " + text
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            alert("Nie udało się zmienić autostartu",
                  "Możesz to zrobić w Ustawieniach systemowych → Ogólne → Rzeczy otwierane podczas logowania.")
        }
        refreshLoginItem()
    }

    private func refreshLoginItem() {
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    private func alert(_ title: String, _ text: String) {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        a.runModal()
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
