# ChronAda — Roadmapa prac

> Zrealizowany zakres wersji `1.0.0` i `1.0.1` znajduje się w
> [`doc/changelogs/CHANGELOG-1.0.0.md`](doc/changelogs/CHANGELOG-1.0.0.md) oraz
> [`doc/changelogs/CHANGELOG-1.0.1.md`](doc/changelogs/CHANGELOG-1.0.1.md).
> Poniżej znajdują się wyłącznie **planowane prace**.

---

## Wersja `1.1.0` — Na warsztacie (gałąź `feat/v1.1.0`)

### Paczka 1.1-A — Ergonomia API i kontekst wątkowy
- [x] Typowane pola strukturalne: `KV_Int`, `KV_Bool`, `KV_Float` (prawdziwe typy JSON w `.jsonl`)
- [x] Kontekst per zadanie (`Ada.Task_Attributes` — izolowany `Request_ID` / kontekst w TUI/GUI/serwerach)
- [x] Bound / Child Loggers (`With_Fields` — „pieczątka” przyklejająca pola do loggera)
- [x] `Is_Enabled`, `Info_Once` / `Warn_Once`, warunkowe `Warn_If` / `Error_If`
- [x] *Punkt kontrolny:* testy AUnit + `make check && make prove-l1` + atomowy commit

### Paczka 1.1-B — Konsola, środowisko i wydajność zapisu
- [ ] `colors = "auto" | "always" | "never"` (automatyczne wykrywanie terminala `isatty`)
- [ ] `errors_to_stderr = true` (`ERROR`/`CRITICAL` na `stderr`, reszta na `stdout`)
- [ ] `CHRON_LOG_LEVEL` ze składnią per gałąź (`"info,App.Network=debug,App.UI=error"`)
- [ ] Polityka pełnej kolejki (`async_overflow = "block" | "drop_newest"`) + interwałowy `flush` + batching (`flush_every_n`; `ERROR`/`CRITICAL` zawsze natychmiast)
- [ ] Limit długości pojedynczych wartości pól `KV` (UTF-8 safe)
- [ ] *Punkt kontrolny:* testy AUnit + `make check && make prove-l1` + atomowy commit

### Paczka 1.1-C — Diagnostyka, bezpieczeństwo i dysk
- [ ] Flight Recorder / Ring Buffer (zrzut ostatnich `N` wpisów `DEBUG`/`TRACE` w pamięci przy `ERROR`/`CRITICAL`)
- [ ] Konfigurowalne lustra poziomów (`mirror_levels`, np. `AUDIT` -> `<prefix>-audit.jsonl`)
- [ ] Łańcuch skrótów (*tamper-evident hash chaining*) dla logów audytowych
- [ ] Progi alertowania (*sliding-window*: np. >= 5 `ERROR` w 10 s -> `Alert_Hook`)
- [ ] Wybór kompresji w TOML (`archive_format = "tgz" | "zst"`, domyślnie `tgz`; przy braku `zstd` fallback na `tgz` + komunikat w logu jak zainstalować)
- [ ] Twardy limit miejsca na dysku (`max_total_disk_mb`)
- [ ] *Punkt kontrolny:* testy AUnit + `make check && make prove-l1` + atomowy commit

### Paczka 1.1-D — Narzędzia CLI i finalizacja `1.1.0`
- [ ] `chron-tail` (kolorowy podgląd `.jsonl` + `--follow` + filtry + opcja auto-otwierania okna/zakładki w TOML z wyborem terminala)
- [ ] `chron-log` + helpery `bash`/`zsh` (domyślny prefiks `shell_`)
- [ ] Aktualizacja `example/` o wszystkie nowe możliwości `1.1.0`
- [ ] Końcowy przegląd kodu, `make verify && make example-verify`
- [ ] Aktualizacja `README.md`, `README-en.md`, `CHANGELOG-1.1.0.md`, `VERSION`, `alire.toml`
- [ ] Scalenie `feat/v1.1.0` -> `main`, tag `v1.1.0`, push na GitHub

---

## Wersja `1.2.0+` — Poczekalnia

- [ ] **Interoperacyjność i OpenTelemetry (razem)**
  - [ ] `ChronAda.C_API` (`LIBRARY_TYPE=relocatable` -> `.dylib` / `.so` / `.dll`) + nagłówek `chron_ada.h`
  - [ ] Wrapper dla Pythona (`ctypes` / `cffi`)
  - [ ] OpenTelemetry (`trace_id` / `span_id`, W3C Trace Context)
- [ ] **Osobna paczka bazodanowa (`chron_ada_db`)**
  - [ ] Lokalny sink SQLite (indeksy po `ts`, `level`, `request_id`)
  - [ ] Opcjonalne sinki sieciowe (PostgreSQL / ClickHouse)
- [ ] **Opcjonalne sinki sieciowe (poza rdzeniem)**
  - [ ] `syslog` (RFC 5424)
  - [ ] Batching HTTP (webhook / Grafana Loki)
- [ ] **Dodatkowe usprawnienia z przeglądu loggerów**
  - [ ] Częściowe maskowanie (`sk-***9a2f`, `a***@mail.com`)
  - [ ] Maskowanie wzorców w treści `Message` (np. `Bearer ...`, `token=...`)
  - [ ] Własny szablon linii (`pattern` w TOML)
  - [ ] Dziedziczenie konfiguracji TOML (`extends = "prod.toml"`)
  - [ ] `On_Crash_Hook` (callback przed zapisem `(crashed)`)
  - [ ] `Log.Self_Check` (test zapisu, miejsca na dysku, dostępności `tar`/`zstd`)
  - [ ] Ranking Top N najgłośniejszych gałęzi w `Stats_Report`
  - [ ] Kolorowanie pojedynczych tokenów w linii konsoli
  - [ ] Podgląd surowych bajtów (Hexdump)
  - [ ] Kompresja zrotowanych plików od razu przy rotacji
