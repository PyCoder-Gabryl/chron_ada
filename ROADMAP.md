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
