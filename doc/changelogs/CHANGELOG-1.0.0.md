# ChronAda — Changelog v1.0.0

> Podsumowanie stanu zrealizowanego w ramach Paczek 1–8 (wersja robocza `0.1.0` → wydanie docelowe `1.0.0`).

## Rdzeń i API (`ChronAda`, alias `Log`)
- Poziomy numeryczne `0 .. 100` (`TRACE`, `DEBUG`, `INFO`, `WARN`, `ERROR`, `CRITICAL` / `FATAL`) oraz nazwane własne poziomy (`Register_Level`, np. `AUDIT`).
- Weryfikacja formalna SPARK L1 (`ChronAda.Levels`, 22/22 udowodnionych sprawdzeń).
- Structured logging: pola `KV`, jawne `Secret` oraz automatyczne maskowanie po nazwach kluczy (domyślne + własne z TOML).
- Hierarchiczne gałęzie (`App.Network.HTTP`), dopasowanie case-insensitive, dziedziczenie progów i `Verbose`.
- Kontrola wyjścia: `Verbose` (globalny / per gałąź / per wpis z `src=plik:linia`, `task=...`, ułamkami sekund), `Mute`/`Unmute` i `Focus` (z jednorazowymi powiadomieniami systemowymi).
- Wygodne logowanie wyjątków (`Log_Exception` z `exception`, `exc_msg` i opcjonalnym `exc_info`).
- Tryby pracy: `Mode_Dev`, `Mode_Test`, `Mode_Prod`, `Mode_Simulation_Prod`.

## Formaty, pliki i archiwizacja
- Jednoczesny zapis w formatach: `plain` (`.log`), `json` (ścisły JSON Lines `.jsonl`, RFC 8259) oraz `logfmt` (`.logfmt`, styl `structlog`).
- Układ katalogów: bieżąca sesja na wierzchu w `logs/` (prefiks domyślnie z nazwy programu `Command_Name`, konfigurowalny `file_prefix`), poprzednie sesje przenoszone do `logs/archive/YYYY/MM/DD/`.
- Dublowanie błędów `mirror_errors` (`ERROR` i `CRITICAL` w głównym dzienniku oraz w `<prefix>-error.<ext>`).
- Strategie startu `on_start = "new_file" | "append_daily"`, opcja `split_by_level`, rotacja numerowana (`.001`, `.002`, ...) i rotacja dzienna.
- Retencja w `logs/archive/` oraz weryfikowana kompresja `.tgz` do `logs/backup/YYYY-MM-DD.tgz` (`tar -czf` + test integralności `tar -tzf`, pomijanie dzisiejszego dnia) + wersja współbieżna `Compress_Archive_Async`.

## Konfiguracja TOML
- Loader oparty o `ada_toml` (`ChronAda.Config`) w trybie *fail-safe* z centralnym fallbackiem (`ChronAda.Config.Defaults`).
- 4 gotowe szablony w `data/configs/templates/`: `dev.toml`, `test.toml`, `prod.toml`, `simulation_prod.toml`.
- Obsługa sekcji `[logger]`, `[console]`, `[memory]`, `[file]`, `[security]`, `[throttling]`, `[branches]`, `[focus]`.

## Bezpieczeństwo sesji, wydajność i rozszerzenia
- Identyfikator sesji `run_id`, wykrywanie nieczystego zamknięcia (`.session_lock`), `Flush`, `Crash_Shutdown` (bez `Access_Lock` i bez deadlocka) oraz bezpieczne przycinanie UTF-8 (`max_message_length`).
- Twardy rate limiter, adaptacyjna deduplikacja powtórzeń z podsumowaniami, sampling (`1 na N`) oraz opcjonalna kolejka asynchroniczna z workerem (`Set_Async_Mode`).
- Dziedziczony `Request_ID`, hook/callback (wywoływany poza zamkiem I/O) oraz statystyki loggera (`Stats_Report`).

## Testy, przykłady i dokumentacja
- Wbudowany chroniony bufor FIFO `Memory_Sink` (`Clear`, `Count`, `Contains`).
- 28 testów jednostkowych AUnit w 8 zestawach (wszystkie przechodzące).
- Modułowe przykłady w `examples/app/demo_*.{ads,adb}` i launcher `examples/basic_demo.adb`.
- Kompletny `README.md` z diagramami Mermaid, opisem trybu `dev` oraz przykładami zapytań DuckDB pod `.jsonl`.
