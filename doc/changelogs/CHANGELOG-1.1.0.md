# ChronAda — Changelog v1.1.0

[Polski](#wersja-polska) | [English](#english-version)

---

## Wersja polska

> Duża aktualizacja funkcjonalna (`1.1.0`) rozszerzająca ergonomię API, wielowątkowy kontekst zadań, wydajność konsoli/plików, diagnostykę produkcyjną oraz dodająca narzędzia CLI (`chron-tail`, `chron-log`).

### Paczka 1.1-A — Ergonomia API i kontekst wątkowy
- Typowane pola strukturalne: `KV_Int`, `KV_Bool`, `KV_Float`, `Kind_Of` — prawdziwe typy liczbowe i logiczne JSON w `.jsonl`.
- Izolowany kontekst per zadanie (`Ada.Task_Attributes` dla `Request_ID` w CLI/TUI/GUI/serwerach).
- Bound / Child Loggers (`With_Fields` z obsługą łańcuchowania).
- `Is_Enabled`, jednorazowe `Info_Once` / `Warn_Once` (`Reset_Once`) oraz warunkowe `Warn_If` / `Error_If`.

### Paczka 1.1-B — Konsola, środowisko i wydajność zapisu
- Tryby kolorów `colors = "auto" | "always" | "never"` oparte o `isatty` (`Interfaces.C`).
- `errors_to_stderr` kierujące `ERROR` i `CRITICAL` na `stderr`.
- Zmienna środowiskowa `CHRON_LOG_LEVEL` oraz `Apply_Level_Spec` ze składnią per gałąź (`"info,App.Net=debug,App.UI=error"`).
- Polityka pełnej kolejki (`async_overflow = "block" | "drop_newest"`), interwałowy `flush` (`flush_interval_ms` z `select ... or delay`) oraz batching zapisu w `File_Sink` (`flush_every_n`; `ERROR`/`CRITICAL` zawsze natychmiast).
- Limit długości wartości pojedynczych pól `KV` (`max_field_value_length = 512`, UTF-8 safe, wyłącznie `Field_String`, bez przycinania `exc_info`).

### Paczka 1.1-C — Diagnostyka, bezpieczeństwo i dysk
- **Flight Recorder** (`ChronAda.Diagnostics`): bufor kołowy przechowujący ostatnie `N` ukrytych wpisów `DEBUG`/`TRACE` i zrzucający je przy `ERROR`/`CRITICAL` (z flagą `flight_recorder=true`).
- **SHA-256 Hash Chaining** (`GNAT.SHA256`): pola `prev_hash` / `entry_hash` + `Verify_Hash_Step`.
- **Progi alertowania** (*sliding-window*): `Configure_Alert` + `Alert_Hook` wywoływany poza `Access_Lock`.
- Konfigurowalne lustra poziomów (`mirror_levels`, np. `[file.mirror_levels] audit = 35` → `<prefix>-audit.<ext>`).
- Wybór kompresji archiwów w TOML (`archive_format = "tgz" | "zst"`, bezpieczny fallback na `.tgz` z komunikatem instalacji przy braku `zstd`) oraz limit miejsca na dysku (`max_total_disk_mb` / `Enforce_Disk_Quota`).

### Paczka 1.1-D — Narzędzia CLI i powłoka
- `tools/bin/chron-tail` — kolorowy podgląd i filtr `.jsonl` (`--follow` z wykrywaniem rotacji, `--level`, `--logger`, `--req`, `--grep`, `--spawn`, `--terminal`) + sekcja TOML `[tail]` (`auto_open`, `terminal`).
- `tools/bin/chron-log` + `tools/shell/chron.{sh,zsh}` — logowanie ze skryptów `bash`/`zsh`/CI z domyślnym prefiksem `shell`.
- **45 testów jednostkowych AUnit w 13 zestawach**, **42/42 sprawdzenia SPARK L1/L2**, zaktualizowane `example/` i CI.

---

## English Version

> Feature release (`1.1.0`) adding typed JSONL fields, task-local context, console/env ergonomics, async backpressure & batching, Flight Recorder, SHA-256 hash chaining, disk quota, and standalone CLI tools (`chron-tail`, `chron-log`).

### Package 1.1-A — API Ergonomics & Task-Local Context
- Typed structured fields (`KV_Int`, `KV_Bool`, `KV_Float`, `Kind_Of`) rendered as native JSON numbers/booleans in `.jsonl`.
- Task-isolated `Request_ID` via `Ada.Task_Attributes`.
- Bound / Child Loggers (`With_Fields` with chaining), `Is_Enabled`, `Info_Once` / `Warn_Once`, and `Warn_If` / `Error_If`.

### Package 1.1-B — Console, Env Overrides & Write Throughput
- `colors = "auto" | "always" | "never"` using `isatty`, plus `errors_to_stderr`.
- `CHRON_LOG_LEVEL` and `Apply_Level_Spec` (`"info,App.Net=debug,App.UI=error"`).
- `async_overflow = "block" | "drop_newest"`, periodic worker `flush_interval_ms`, `flush_every_n` batching (errors still flush immediately), and UTF-8-safe `max_field_value_length`.

### Package 1.1-C — Diagnostics, Tamper-Evidence & Disk Safety
- **Flight Recorder** ring buffer dumping recent hidden `DEBUG`/`TRACE` entries on `ERROR`/`CRITICAL`.
- **SHA-256 Hash Chaining** (`GNAT.SHA256`, `prev_hash`/`entry_hash`, `Verify_Hash_Step`).
- Sliding-window `Configure_Alert` with non-blocking `Alert_Hook`, custom `mirror_levels`, `archive_format = "tgz" | "zst"` (safe `.tgz` fallback), and `max_total_disk_mb` (`Enforce_Disk_Quota`).

### Package 1.1-D — CLI Tools & Shell Integration
- `tools/bin/chron-tail` (`--follow`, filters, `--spawn`) + TOML `[tail]` section.
- `tools/bin/chron-log` + `tools/shell/chron.{sh,zsh}` (`shell` prefix).
- **45 AUnit tests across 13 suites**, **42/42 SPARK L1/L2 proved**, updated `example/` and GitHub Actions CI.
