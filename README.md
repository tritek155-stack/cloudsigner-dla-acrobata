# CloudSigner dla Acrobata

Mała aplikacja na macOS, dzięki której **Adobe Acrobat widzi certyfikat z CryptoTech CloudSigner** (np. mSzafir) i można nim podpisywać dokumenty **bez wyłączania trybu chronionego** w Acrobacie.

> [!IMPORTANT]
> **To nieoficjalne, tymczasowe obejście.** Projekt nie jest związany z CryptoTech ani z Adobe, nie jest przez nie wspierany ani zatwierdzony. Służy wyłącznie do czasu, gdy CloudSigner zostanie zaktualizowany do wersji, która sama obsługuje sandbox (tryb chroniony) Adobe Acrobat. Gdy taka wersja się pojawi, odinstaluj tę aplikację.
>
> Aplikacja nie podpisuje dokumentów i nie ma dostępu do certyfikatów, kluczy ani PIN-ów. Podpis nadal wykonuje CloudSigner. Za ważność podpisów odpowiada dostawca usługi.

## Pobierz

**[⬇ Pobierz CloudSigner dla Acrobata 1.0.0 (ZIP)](https://github.com/tritek155-stack/cloudsigner-dla-acrobata/releases/download/v1.0.0/CloudSigner-dla-Acrobata-1.0.0.zip)**

macOS 13 lub nowszy. Po pobraniu przejdź do [instalacji](#instalacja-raz). Wszystkie wersje i sumy SHA-256 są w zakładce [Releases](../../releases).

## Na czym polega problem

Nowsze wersje Adobe Acrobat na macOS działają w trybie chronionym (sandbox). W tym trybie moduł CloudSignera nie znajduje swojego pliku z ustawieniami połączenia. Skutki:

- Acrobat nie pokazuje certyfikatu CloudSigner przy podpisywaniu,
- albo zawiesza się po kliknięciu pola podpisu, gdy w kontenerze Acrobata została nieaktualna kopia ustawień.

Ta aplikacja na bieżąco przekazuje Acrobatowi aktualne ustawienia CloudSignera, także po każdym jego ponownym uruchomieniu.

## Wymagania

- macOS 13 Ventura lub nowszy, Mac z procesorem Apple lub Intel
- Adobe Acrobat (Pro lub darmowy Reader w tej samej aplikacji Adobe Acrobat), uruchomiony co najmniej raz
- zainstalowany CryptoTech CloudSigner z aktywnym certyfikatem

## Instalacja (raz)

1. Pobierz plik **[CloudSigner-dla-Acrobata-1.0.0.zip](https://github.com/tritek155-stack/cloudsigner-dla-acrobata/releases/download/v1.0.0/CloudSigner-dla-Acrobata-1.0.0.zip)**.
2. Otwórz pobrany plik. Przeciągnij aplikację **CloudSigner dla Acrobata** do folderu **Programy**.
3. Kliknij aplikację dwukrotnie. Przy pierwszym uruchomieniu macOS ją zablokuje (powód w sekcji [Dlaczego macOS ostrzega](#dlaczego-macos-ostrzega-przed-aplikacją)):
   1. W komunikacie kliknij **Gotowe** (albo **OK**).
   2. Otwórz **Ustawienia systemowe → Prywatność i ochrona**.
   3. Przewiń w dół, przy „CloudSigner dla Acrobata” kliknij **Otwórz mimo to** i potwierdź hasłem lub Touch ID.
   4. W kolejnym okienku kliknij **Otwórz**.
4. Przeczytaj krótki komunikat i kliknij **OK**.
5. Pojawi się okno z folderem Acrobata. **Niczego nie zmieniaj**, po prostu kliknij **Zezwól**.
6. Podłącz CloudSignera w Acrobacie. Jeśli Acrobat już wcześniej widział certyfikat CloudSigner, pomiń ten krok.
   1. Otwórz Adobe Acrobat i wybierz **Acrobat → Ustawienia… → Podpisy**.
   2. Przy **Tożsamości i zaufane certyfikaty** kliknij **Więcej…**.
   3. Wybierz **Identyfikatory cyfrowe → Moduły i tokeny PKCS#11**.
   4. Jeśli na liście nie ma CloudSignera, kliknij **Podłącz moduł**, wpisz dokładnie:
      ```
      /usr/local/lib/libCloudSignerP11.dylib
      ```
      i kliknij **OK**.
   5. Zamknij Acrobata skrótem **⌘Q** i otwórz go ponownie.

Gotowe. W pasku menu, u góry ekranu, pojawi się mała ikonka. Aplikacja będzie się sama uruchamiać po zalogowaniu.

## Codzienne podpisywanie

1. Uruchom **CloudSigner**.
2. Otwórz dokument w **Adobe Acrobat** i podpisz go jak zwykle.

Jeśli pojawi się komunikat **„Uruchom ponownie Adobe Acrobat”**, zapisz dokument, zamknij Acrobata (**⌘Q**) i otwórz go jeszcze raz. Zdarza się to, gdy CloudSigner zostanie uruchomiony ponownie, a Acrobat jest otwarty.

## Ikonka w pasku menu

| Ikonka | Znaczenie | Co zrobić |
|---|---|---|
| ✓ pieczęć | Wszystko gotowe | Możesz podpisywać |
| ⏸ pauza | CloudSigner jest wyłączony | Uruchom CloudSigner |
| ⚠ trójkąt | Problem | Kliknij ikonkę i przeczytaj opis |

Po kliknięciu ikonki są dostępne opcje:
- **Uruchamiaj po zalogowaniu**: włącza lub wyłącza autostart,
- **Nadaj dostęp do Acrobata ponownie…**: gdy aplikacja zgłasza brak dostępu,
- **Zakończ**.

## Gdy coś nie działa

| Objaw | Rozwiązanie |
|---|---|
| Acrobat nie widzi certyfikatu, a ikonka pokazuje ✓ | Sprawdź krok 6 instalacji (moduł PKCS#11), potem zamknij i otwórz Acrobata |
| Acrobat zawiesza się po kliknięciu pola podpisu | Wymuś zamknięcie Acrobata, sprawdź, czy ikonka pokazuje ✓, i otwórz Acrobata ponownie |
| „Nie znaleziono danych Adobe Acrobat” | Otwórz raz Acrobata, zamknij go i uruchom aplikację ponownie |
| „Brak dostępu do Acrobata” | Kliknij ikonkę → **Nadaj dostęp do Acrobata ponownie…** → **Zezwól** |
| „Nieznany format ustawień CloudSignera” | Twoja wersja CloudSignera zapisuje ustawienia inaczej. Zgłoś to w zakładce Issues |

Zgłaszając problem, podaj wersje macOS, Acrobata i CloudSignera oraz tekst widoczny po kliknięciu ikonki. **Nie załączaj** dokumentów, certyfikatów, PIN-ów ani plików z ustawieniami.

## Odinstalowanie

1. Kliknij ikonkę → **Zakończ**.
2. Przenieś aplikację z folderu **Programy** do kosza.
3. Opcjonalnie: jeśli autostart pozostał na liście, usuń go w **Ustawienia systemowe → Ogólne → Rzeczy otwierane podczas logowania**.

Moduł PKCS#11 w Acrobacie możesz zostawić, bo będzie potrzebny także po aktualizacji CloudSignera.

## Dlaczego macOS ostrzega przed aplikacją

Aplikacja jest podpisana lokalnie (ad hoc), bez płatnego certyfikatu Apple Developer ID i bez notaryzacji Apple. Dlatego przy pierwszym uruchomieniu trzeba kliknąć „Otwórz mimo to”. Jeśli nie chcesz ufać gotowej aplikacji, możesz ją [zbudować samodzielnie ze źródeł](#budowanie-ze-źródeł). Kod jest krótki i otwarty.

Integralność pobranego pliku możesz sprawdzić w Terminalu i porównać wynik z sumą podaną w opisie wydania:

```bash
shasum -a 256 ~/Downloads/CloudSigner-dla-Acrobata-*.zip
```

---

## Informacje techniczne

### Przyczyna

W trybie chronionym Acrobat działa w App Sandbox, a jego katalog domowy to:

```
~/Library/Containers/com.adobe.Acrobat.Pro/Data
```

Moduł PKCS#11 CloudSignera (`libCloudSignerP11.dylib`) odczytuje `$HOME/.local/share/cloudsigner/run.toml`, w którym są porty lokalnego `RepoServer`. Moduł szuka więc pliku w kontenerze Acrobata, gdzie go nie ma, a CloudSigner zapisuje go w `~/.local/share/cloudsigner/run.toml`. Ręczne skopiowanie pliku działa tylko do następnego uruchomienia CloudSignera, bo porty się zmieniają, a nieaktualna kopia zawiesza Acrobata.

### Działanie aplikacji

Co 2 sekundy aplikacja porównuje oryginał z kopią w `<kontener Acrobata>/.local/share/cloudsigner/run.toml`:

- przy zmianie zapisuje kopię atomowo (plik tymczasowy, `fsync`, `rename`) z prawami `0600`,
- gdy CloudSigner jest wyłączony (oryginału nie ma), usuwa kopię, żeby Acrobat nie łączył się z nieaktualnymi portami,
- gdy kopia zmieni się przy otwartym Acrobacie, prosi o jego ponowne uruchomienie.

Plik jest przepisywany w postaci kanonicznej. Przechodzi tylko pięć znanych pól (`server.pid`, `server.ip`, `server.port`, `publisher.ip`, `publisher.port`), adresy wyłącznie `127.0.0.1`, porty 1024–65535, rozmiar do 4 KiB. Każdy inny format jest odrzucany, a kopia pozostaje bez zmian. Ścieżki są otwierane bez podążania za dowiązaniami symbolicznymi.

### Uprawnienia

| | |
|---|---|
| App Sandbox, Hardened Runtime | tak |
| Odczyt | tylko `~/.local/share/cloudsigner/` |
| Zapis | tylko folder danych Acrobata, wskazany raz przez użytkownika (zakładka bezpieczeństwa) |
| Sieć, Apple Events, dostęp do dysku, ekranu, klawiatury | brak |
| Autostart | `SMAppService`, widoczny w Ustawieniach systemowych |

Aplikacja nie ładuje biblioteki CloudSignera, nie łączy się z jego usługą i nie zmienia ustawień Acrobata ani CloudSignera. Nie wymaga wyłączania trybu chronionego, Gatekeepera ani SIP.

### Budowanie ze źródeł

Wymagane: Xcode Command Line Tools (`xcode-select --install`).

```bash
bash test.sh
```

```bash
bash build.sh
```

Aplikacja (arm64 + x86_64) i ZIP trafią do katalogu `dist/`.

| Plik | Rola |
|---|---|
| `Sources/Core.swift` | parser ustawień i bezpieczne kopiowanie |
| `Sources/main.swift` | aplikacja w pasku menu |
| `Tests/CoreTests.swift` | testy rdzenia na katalogach tymczasowych |
| `Resources/` | `Info.plist` i uprawnienia (entitlements) |

### Przetestowano

Pełna ścieżka (wykrycie certyfikatu, podpis PDF, ponowne uruchomienie CloudSignera) została sprawdzona w jednej konfiguracji: macOS 27.2.1 (Apple Silicon), Adobe Acrobat 26.003.22210, CryptoTech CloudSigner 2.0.0.261. Podpisywanie potwierdzono także na macOS 27.3. Inne wersje, Maki z procesorem Intel i starsze systemy nie zostały sprawdzone. Zgłoszenia z innych konfiguracji są mile widziane.

### Znane ograniczenia

- Brak Developer ID i notaryzacji (patrz wyżej).
- Obsługiwana jest aplikacja Adobe Acrobat (`com.adobe.Acrobat.Pro`). Osobny, starszy Adobe Acrobat Reader (`com.adobe.Reader`) nie jest obsługiwany.
- Aplikacja nie sprawdza, czy moduł PKCS#11 jest podłączony w Acrobacie.
- Po zmianie portów otwarty Acrobat trzeba uruchomić ponownie.

## Licencja

[MIT](LICENSE). Nazwy CloudSigner, CryptoTech, Adobe i Acrobat należą do ich właścicieli i są użyte wyłącznie w celu opisania, z czym współpracuje to narzędzie.

---

### In English (short)

Unofficial macOS menu bar helper that lets Adobe Acrobat (in Protected Mode / App Sandbox) use certificates from CryptoTech CloudSigner. Acrobat's sandbox makes the CloudSigner PKCS#11 module look for `run.toml` inside Acrobat's container; this app keeps a validated copy there, updated whenever CloudSigner restarts. Not affiliated with CryptoTech or Adobe. A temporary workaround until CloudSigner supports Acrobat's sandbox natively.
