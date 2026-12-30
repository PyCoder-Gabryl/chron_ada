# ChronAda — Roadmapa prac

> Zrealizowany zakres wydan **`1.0.0`**, **`1.0.1`** oraz **`1.1.0`** znajduje sie w
> [`doc/changelogs/`](doc/changelogs/).
> Ponizej znajduja sie wylacznie **planowane prace (poczekalnia `1.2.0+`)**.

---

## Wersja `1.2.0+` — Poczekalnia

- [ ] **Interoperacyjnosc i OpenTelemetry (razem)**
  - [ ] `ChronAda.C_API` (`LIBRARY_TYPE=relocatable` -> `.dylib` / `.so` / `.dll`) + naglowek `chron_ada.h`
  - [ ] Wrapper dla Pythona (`ctypes` / `cffi`)
  - [ ] OpenTelemetry (`trace_id` / `span_id`, W3C Trace Context)
- [ ] **Osobna paczka bazodanowa (`chron_ada_db`)**
  - [ ] Lokalny sink SQLite (indeksy po `ts`, `level`, `request_id`)
  - [ ] Opcjonalne sinki sieciowe (PostgreSQL / ClickHouse)
- [ ] **Opcjonalne sinki sieciowe (poza rdzeniem)**
  - [ ] `syslog` (RFC 5424)
  - [ ] Batching HTTP (webhook / Grafana Loki)
- [ ] **Dodatkowe usprawnienia**
  - [ ] Czesciowe maskowanie (`sk-***9a2f`, `a***@mail.com`)
  - [ ] Maskowanie wzorcow w tresci `Message` (np. `Bearer ...`, `token=...`)
  - [ ] Wlasny szablon linii (`pattern` w TOML)
  - [ ] Dziedziczenie konfiguracji TOML (`extends = "prod.toml"`)
  - [ ] `On_Crash_Hook` (callback przed zapisem `(crashed)`)
  - [ ] `Log.Self_Check` (test zapisu, miejsca na dysku, dostepnosci `tar`/`zstd`)
  - [ ] Ranking Top N najglosniejszych galezi w `Stats_Report`
  - [ ] Kolorowanie pojedynczych tokenow w linii konsoli
  - [ ] Podglad surowych bajtow (Hexdump)
  - [ ] Kompresja zrotowanych plikow od razu przy rotacji
  - [ ] Ochrona przed Log Injection (CRLF stripping w trybie `Plain`)
  - [ ] Ikony statusu w konsoli w TOML (`icons = "none" | "emoji" | "nerd"` - Nerd Font)
  - [ ] Automatyczne lapanie smierci zadan w tle (`Ada.Task_Termination`)
  - [ ] Prog wolnych operacji w `Spans` (`Slow_Threshold_Ms` - loguj tylko wolne)
  - [ ] Exponential Backoff dla powtarzajacych sie bledow (1, 2, 4, 8, 16...)
  - [ ] Czasowe wyciszenie galezi (`Mute_For (Duration)`)
  - [ ] Symlink `latest.log` / `latest.jsonl` do biezacego pliku sesji
  - [ ] Wybor strefy/formatu czasu w TOML (`UTC` | `Local` | `Unix_Ms`) i numer sekwencyjny `seq`
  - [ ] `chron-tail --pretty` (wieloliniowy, czytelny JSON w podgladzie bez psucia `.jsonl`)
  - [ ] Walidator TOML bez przelaczania (`Log.Validate_Config` / `chron-log --check-config`)
  - [ ] Filtrowanie po wartosci pola (`Drop_If_Field`, np. `healthcheck=true`)
  - [ ] Sampling losowy procentowy (np. `10%` zamiast sztywno co N-ty)
  - [ ] Asercja logujaca (`Log.Assert_Log` z wyzwalaniem Flight Recordera)
  - [ ] Statystyki czasow dla `Spans` w `Stats_Report` (`count`, `avg`, `max`)
  - [ ] Opcjonalny sink `systemd-journald` (Linux, poza rdzeniem)
