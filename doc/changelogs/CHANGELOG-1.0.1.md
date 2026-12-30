# ChronAda — Changelog v1.0.1

[Polski](#wersja-polska) | [English](#english-version)

---

## Wersja polska

> Wydanie poprawkowe (`patch`) dostosowujące podprojekt `example/` do AMU Engine v3.9.1 oraz uzupełniające dokumentację integracyjną.

### Zmiany
- **Migracja `example/` do standardu podprojektu AMU v3.9.1:**
  - dodanie `example/alire.toml` (`[[depends-on]] chron_ada = "*"` + `[[pins]] chron_ada = { path = ".." }`), `example/chron_ada_example.gpr`, `example/data/configs/*.adc` oraz testu integracyjnego `example/tests/` (`make example-verify` + `make example-run`),
  - przeniesienie źródeł do `example/src/main.adb` oraz `example/src/app/demo_*.{ads,adb}`,
  - automatyczne wykrywanie ścieżki `dev.toml` w `demo_config_toml.adb` przy uruchomieniu z katalogu `example/`.
- **Dokumentacja (`README.md`, `README-en.md`):**
  - dodanie instrukcji podpięcia `chron_ada` w innych projektach (`alire.toml` z pinem GitHub URL oraz lokalnym `alr pin`),
  - opis zasad poprawnego użycia `ChronAda` w łańcuchu bibliotek (`with ChronAda;` zamiast `Log`, dedykowana gałąź, brak `Init`/`Shutdown`),
  - aktualizacja ścieżek i poleceń `make example-run` / `make example-verify`.

---

## English Version

> Patch release aligning the `example/` subproject with AMU Engine v3.9.1 and expanding integration documentation.

### Changes
- **Migrated `example/` to the AMU v3.9.1 subproject layout:**
  - added `example/alire.toml` (`[[depends-on]] chron_ada = "*"` + `[[pins]] chron_ada = { path = ".." }`), `example/chron_ada_example.gpr`, `example/data/configs/*.adc`, and integration tests in `example/tests/` (`make example-verify` + `make example-run`),
  - moved sources to `example/src/main.adb` and `example/src/app/demo_*.{ads,adb}`,
  - updated `demo_config_toml.adb` to resolve `dev.toml` when launched from `example/`.
- **Documentation (`README.md`, `README-en.md`):**
  - added `alire.toml` integration guide (GitHub URL pin and local `alr pin`),
  - added guidelines for using `ChronAda` inside library chains (`with ChronAda;` instead of `Log`, dedicated branch, no `Init`/`Shutdown`),
  - updated `example/` paths and `make example-run` / `make example-verify` commands.
