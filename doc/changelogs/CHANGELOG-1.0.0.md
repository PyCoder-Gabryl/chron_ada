# ChronAda — Changelog v1.0.0

[Polski](#wersja-polska) | [English](#english-version)

---

## Wersja polska

> Podsumowanie pełnego zakresu wydania stabilnego **`1.0.0`** (Paczki 1–8 + domknięcie jakości).

### Rdzeń i API (`ChronAda`, alias `Log`)
- Poziomy numeryczne `0 .. 100` (`TRACE`, `DEBUG`, `INFO`, `WARN`, `ERROR`, `CRITICAL` / `FATAL`) oraz nazwane własne poziomy (`Register_Level`, np. `AUDIT`).
- Weryfikacja formalna **SPARK L1 i L2 (AoRTE)**: `ChronAda.Levels` (22/22 sprawdzeń) oraz `ChronAda.Pure` (`Clamp_Level`, `Should_Emit_Basic`, `Is_UTF8_Continuation`, `Safe_UTF8_Cut`).
- Structured logging: pola `KV`, jawne `Secret` oraz automatyczne maskowanie po nazwach kluczy (domyślne + własne z TOML).
- Hierarchiczne gałęzie (`App.Network.HTTP`), dopasowanie case-insensitive, dziedziczenie progów i `Verbose`.
- Kontrola wyjścia: `Verbose` (globalny / per gałąź / per wpis z `src=plik:linia`, `task=...`, ułamkami sekund), `Mute`/`Unmute` i `Focus` (z jednorazowymi powiadomieniami systemowymi).
- Wygodne logowanie wyjątków (`Log_Exception` z `exception`, `exc_msg` i opcjonalnym `exc_info`).
- Spany czasu trwania RAII (`ChronAda.Spans`, `Limited_Controlled` + monotoniczny `Ada.Real_Time`, automatyczne `duration_ms` również przy wyjątku).
- Tryby pracy: `Mode_Dev`, `Mode_Test`, `Mode_Prod`, `Mode_Simulation_Prod`.

### Formaty, pliki i archiwizacja
- Jednoczesny zapis w formatach: `plain` (`.log`), `json` (ścisły JSON Lines `.jsonl`, RFC 8259) oraz `logfmt` (`.logfmt`, styl `structlog`).
- Układ katalogów: bieżąca sesja na wierzchu w `logs/` (prefiks domyślnie z nazwy programu `Command_Name`, konfigurowalny `file_prefix`), poprzednie sesje przenoszone do `logs/archive/YYYY/MM/DD/`.
- Dublowanie błędów `mirror_errors` (`ERROR` i `CRITICAL` w głównym dzienniku oraz w `<prefix>-error.<ext>`).
- Strategie startu `on_start = "new_file" | "append_daily"`, opcja `split_by_level`, rotacja numerowana (`.001`, `.002`, ...) i rotacja dzienna.
- Retencja w `logs/archive/` oraz weryfikowana kompresja `.tgz` do `logs/backup/YYYY-MM-DD.tgz` (`tar -czf` + test integralności `tar -tzf`, pomijanie dzisiejszego dnia) + wersja współbieżna `Compress_Archive_Async`.

### Konfiguracja TOML i hot-reload
- Loader oparty o `ada_toml` (`ChronAda.Config`) w trybie *fail-safe* z centralnym fallbackiem (`ChronAda.Config.Defaults`).
- 4 gotowe szablony w `data/configs/templates/`: `dev.toml`, `test.toml`, `prod.toml`, `simulation_prod.toml`.
- Obsługa sekcji `[logger]`, `[console]`, `[memory]`, `[file]`, `[security]`, `[throttling]`, `[branches]`, `[focus]`.
- Hot-reload bez restartu (`Reload_Config_If_Changed`, detekcja `Modification_Time` / `File_Size`) z zachowaniem poprzedniej działającej konfiguracji przy błędzie składni.

### Bezpieczeństwo sesji, wydajność i rozszerzenia
- Identyfikator sesji `run_id`, wykrywanie nieczystego zamknięcia (`.session_lock`), `Flush`, `Crash_Shutdown` (bez `Access_Lock` i bez deadlocka) oraz bezpieczne przycinanie UTF-8 (`max_message_length`).
- Twardy rate limiter, adaptacyjna deduplikacja powtórzeń z podsumowaniami, sampling (`1 na N`) oraz opcjonalna kolejka asynchroniczna z workerem (`Set_Async_Mode`).
- Dziedziczony `Request_ID`, hook/callback (wywoływany poza zamkiem I/O) oraz statystyki loggera (`Stats_Report`).

### Testy, CI, przykłady i dokumentacja
- Wbudowany chroniony bufor FIFO `Memory_Sink` (`Clear`, `Count`, `Contains`).
- **35 testów jednostkowych AUnit w 10 zestawach** (wszystkie przechodzące).
- Modułowe przykłady w `examples/app/demo_*.{ads,adb}` i launcher `examples/basic_demo.adb`.
- Dokumentacja [`README.md`](../../README.md) i [`README-en.md`](../../README-en.md) z diagramami Mermaid, opisem trybu `dev` oraz przykładami zapytań DuckDB pod `.jsonl`.
- Workflow GitHub Actions CI (`.github/workflows/ci.yml`).

---

## English Version

> Summary of the full **`1.0.0`** stable release.

### Core & API (`ChronAda`, alias `Log`)
- Numeric log levels `0 .. 100` (`TRACE`, `DEBUG`, `INFO`, `WARN`, `ERROR`, `CRITICAL` / `FATAL`) plus named custom levels (`Register_Level`, e.g., `AUDIT`).
- **SPARK L1 & L2 (AoRTE)** formal verification: `ChronAda.Levels` (22/22 checks) and `ChronAda.Pure` (`Clamp_Level`, `Should_Emit_Basic`, `Is_UTF8_Continuation`, `Safe_UTF8_Cut`).
- Structured logging: `KV` pairs, explicit `Secret` fields, and automatic key-name masking (built-in + custom TOML keys).
- Hierarchical branches (`App.Network.HTTP`), case-insensitive matching, threshold and `Verbose` inheritance.
- Output control: `Verbose` (global / per-branch / per-call with `src=file:line`, `task=...`, fractional seconds), `Mute`/`Unmute`, and `Focus` (with one-time system notices).
- Exception logging (`Log_Exception` with `exception`, `exc_msg`, and optional `exc_info`).
- RAII duration spans (`ChronAda.Spans`, `Limited_Controlled` + monotonic `Ada.Real_Time`, automatic `duration_ms` even on exception unwind).
- Operating modes: `Mode_Dev`, `Mode_Test`, `Mode_Prod`, `Mode_Simulation_Prod`.

### Formats, File Layout & Archiving
- Simultaneous output in `plain` (`.log`), `json` (strict JSON Lines `.jsonl`, RFC 8259), and `logfmt` (`.logfmt`, `structlog`-style).
- Directory layout: active session at top level in `logs/` (`file_prefix` defaults to executable name `Command_Name`), previous sessions archived to `logs/archive/YYYY/MM/DD/`.
- `mirror_errors` (`ERROR` and `CRITICAL` written to both main log and `<prefix>-error.<ext>`).
- `on_start = "new_file" | "append_daily"`, `split_by_level`, numbered size rotation (`.001`, `.002`, ...), and daily rotation.
- Retention in `logs/archive/` and verified `.tgz` compression into `logs/backup/YYYY-MM-DD.tgz` (`tar -czf` + `tar -tzf` integrity check, skipping today) + concurrent `Compress_Archive_Async`.

### TOML Configuration & Hot-Reload
- Fail-safe `ada_toml` loader (`ChronAda.Config`) with centralized defaults (`ChronAda.Config.Defaults`).
- 4 ready-to-use templates in `data/configs/templates/`: `dev.toml`, `test.toml`, `prod.toml`, `simulation_prod.toml`.
- Supports `[logger]`, `[console]`, `[memory]`, `[file]`, `[security]`, `[throttling]`, `[branches]`, `[focus]`.
- Runtime hot-reload (`Reload_Config_If_Changed`, tracking `Modification_Time` / `File_Size`) preserving the previous valid configuration on syntax errors.

### Session Resilience, Performance & Extensions
- Session `run_id`, unclean shutdown detection (`.session_lock`), `Flush`, deadlock-free `Crash_Shutdown`, and UTF-8-safe truncation (`max_message_length`).
- Hard rate limiter, adaptive duplicate throttling with summaries, sampling (`1 of N`), and optional async FIFO queue with lazy worker task (`Set_Async_Mode`).
- Inherited `Request_ID`, callback hook (invoked outside the I/O lock), and logger statistics (`Stats_Report`).

### Tests, CI, Examples & Documentation
- Built-in thread-safe FIFO `Memory_Sink` (`Clear`, `Count`, `Contains`).
- **35 AUnit unit tests across 10 suites** (all passing).
- Modular examples in `examples/app/demo_*.{ads,adb}` with `examples/basic_demo.adb` launcher.
- [`README.md`](../../README.md) and [`README-en.md`](../../README-en.md) with Mermaid diagrams, `dev` mode guide, and DuckDB `.jsonl` queries.
- GitHub Actions CI workflow (`.github/workflows/ci.yml`).
