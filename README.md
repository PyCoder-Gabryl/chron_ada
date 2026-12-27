# Chron_ada

> Projekt Ada 2022 / SPARK / Alire utworzony w oparciu o Ada Makefile Utils Framework (AMU, 2026).

## Opis

<!-- Jeden akapit: co robi projekt, dla kogo i po co. -->

## Wymagania

- GNAT + GNATprove (SPARK) oraz Alire (`alr`)
- opcjonalnie: GNATcov (pokrycie kodu), `gh` (GitHub CLI), `fzf` (podgląd TUI)

## Szybki start

```bash
make help         # kokpit poleceń pogrupowany tematycznie
make help-all     # pełny alfabetyczny spis wszystkich celów
make wf           # przewodnik po cyklu życia projektu
make wft          # 4-poziomowa procedura testowania
make check        # diagnostyka + składnia + kontrola stylu
make build        # kompilacja deweloperska (debug)
make run-example  # kompilacja i uruchomienie examples/basic_demo.adb
make test-aunit   # testy jednostkowe AUnit
make prove-l1     # analiza przepływu danych SPARK (L1)
make verify       # pełna bramka jakości przed scaleniem na main
```

## Użycie API

Biblioteka udostępnia gotowy skrócony alias `Log` ([src/log.ads](src/log.ads)):

```ada
with Log;

procedure Main is
   Audit : constant Log.Level_Type := 35;
begin
   Log.Init (Log_Dir => "logs", Min_Level => Log.Level_Info, Use_Colors => True);
   Log.Info ("Request ended", [Log.KV ("status", "200"), Log.Secret ("token", "abc")]);
   Log.Emit (Level => Audit, Message => "Własny poziom pośredni");
   Log.Fatal ("Błąd krytyczny");
   Log.Shutdown;
end Main;
```

Jeśli Twój projekt posiada już własny pakiet `Log`, zaimportuj bezpośrednio `ChronAda` i zdefiniuj lokalny alias:

```ada
with ChronAda;
package App_Log renames ChronAda;
```

## Struktura katalogów

| Katalog | Rola |
| :--- | :--- |
| `src/app/` | Orkiestracja i punkt startowy logiki aplikacji |
| `src/configs/` | Konfiguracja aplikacji (TOML + bezpieczny fallback w kodzie) |
| `src/core/` | Czysta logika dziedzinowa (`SPARK_Mode On`, zero I/O) |
| `src/dbase/` | Repozytoria i warstwa dostępu do danych |
| `src/driver/` | Sterowniki systemowe i integracje zewnętrzne |
| `src/example/` | Przykładowy kod startowy ze SPARK (można usunąć) |
| `src/i18n/` | Warstwa komunikatów i tłumaczeń UI |
| `data/` | Pragmy kompilatora `.adc`, konfiguracje TOML/JSON, zasoby |
| `tests/` | Niezależna uprząż testów jednostkowych AUnit |
| `doc/` | Dokumentacja projektowa |
| `amu/` | Zainstalowany silnik automatyzacji AMU |

## Konwencje

- commity i wersjonowanie: `CONTRIBUTING.md`
- kamienie milowe: `ROADMAP.md`
- nowy moduł: `make new-module NAME=nazwa DIR=core`
- nowy test: `make new-test NAME=nazwa`

## Licencja

Apache License 2.0 - patrz plik `LICENSE`.

## Autor

PyCoder Gabryl <pycoder.gabryl@gmail.com>
