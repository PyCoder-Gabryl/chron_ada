# ChronAda — Roadmapa prac

> Zrealizowany zakres wersji `0.1.0` (Paczki 1–8) oraz spany RAII znajdują się w
> [`doc/changelogs/CHANGELOG-1.0.0.md`](doc/changelogs/CHANGELOG-1.0.0.md).
> Poniżej znajdują się wyłącznie **planowane prace**.

---

## Wersja `1.0.0` — Domknięcie jakości i wydanie

- [ ] **Hot-reload TOML bez restartu**
  - [ ] Wykrywanie zmiany `Modification_Time` / `File_Size` pliku konfiguracyjnego (`Reload_Config_If_Changed`)
  - [ ] Zachowanie poprzedniej działającej konfiguracji przy błędzie składni podczas przeładowania
- [ ] **Rozszerzenie dowodów SPARK (`prove-l2`)**
  - [ ] Przeniesienie kolejnych czystych funkcji pomocniczych pod `SPARK_Mode (On)`
  - [ ] Przejście `make prove-l2` (dowód braku błędów wykonania AoRTE)
- [ ] **GitHub Actions CI i pakietyzacja Alire**
  - [ ] Workflow CI (Linux / macOS): `make check && make test-aunit && make prove-l1`
  - [ ] Końcowy przegląd testów i dokumentacji
  - [ ] Podbicie `alire.toml` do `1.0.0` oraz tag `v1.0.0`

---

## Wersja `1.1.0+` — Ekosystem i rozszerzenia

- [ ] **Przeglądarka `chron-tail` (CLI)**
  - [ ] Kolorowy podgląd plików `.jsonl` w osobnym oknie terminala (`--follow`)
  - [ ] Filtrowanie po `level`, `logger`, `request_id` oraz czytelne formatowanie `exc_info`
- [ ] **Łącze dla powłoki (`bash` / `zsh`)**
  - [ ] Lekkie narzędzie CLI `chron-log` (dla skryptów builda, cronów i CI/CD)
  - [ ] Helpery do sourcowania (`chron.sh` / `chron.zsh`)
- [ ] **Interoperacyjność (C ABI i inne języki)**
  - [ ] Pakiet `ChronAda.C_API` (`LIBRARY_TYPE=relocatable` → `.dylib` / `.so` / `.dll`) + nagłówek `chron_ada.h`
  - [ ] Lekki wrapper dla Pythona (`ctypes` / `cffi`)
- [ ] **Opcjonalne sinki sieciowe (osobne moduły poza rdzeniem)**
  - [ ] `syslog` (RFC 5424)
  - [ ] Batching HTTP (np. webhook / Grafana Loki)
- [ ] **Osobna paczka bazodanowa (`chron_ada_db`)**
  - [ ] Lokalny sink SQLite (indeksy po `ts`, `level`, `request_id`)
  - [ ] Opcjonalne sinki sieciowe (np. PostgreSQL / ClickHouse)
  - [ ] (Dla DuckDB rekomendowanym rozwiązaniem pozostaje bezpośredni odczyt `.jsonl`)
- [ ] **Kontekst rozproszony OpenTelemetry**
  - [ ] Obsługa `trace_id` / `span_id` (W3C Trace Context) jako rozszerzenie `Request_ID`
