<div align="center">

# ChronAda (`chron_ada`) – Logger in Ada

<p>
  <img src="https://img.shields.io/badge/Ada-2022-blue?logo=ada" alt="Ada 2022" />
  <img src="https://img.shields.io/badge/SPARK-L2%20proved-brightgreen" alt="SPARK L2" />
  <img src="https://img.shields.io/badge/AUnit-45%2F45%20passing-success" alt="AUnit" />
  <img src="https://img.shields.io/badge/version-1.1.0-blue" alt="Version" />
  <img src="https://img.shields.io/badge/license-Apache--2.0-lightgrey" alt="License" />
  <a href="https://github.com/PyCoder-Gabryl/chron_ada/actions/workflows/ci.yml"><img src="https://github.com/PyCoder-Gabryl/chron_ada/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
</p>

</div>

Modułowa, wielowątkowo bezpieczna biblioteka logowania dla języka **Ada 2022** ze wsparciem **SPARK** (weryfikacja rdzenia poziomów `ChronAda.Levels`), konfiguracją **TOML** (`ada_toml`), testami **AUnit** oraz obsługą formatów **plain**, **JSON Lines (`.jsonl`)** i **logfmt**.

> **English version:** [README-en.md](README-en.md)
>
> **Status projektu:** wydanie stabilne `1.1.0`.

---

## Spis treści

1. [Najważniejsze możliwości](#najważniejsze-możliwości)
2. [Wymagania i szybki start](#wymagania-i-szybki-start)
3. [Pierwsze użycie (`Log` vs `ChronAda`)](#pierwsze-użycie-log-vs-chronada)
4. [Architektura i przepływ wpisu](#architektura-i-przepływ-wpisu)
5. [Poziomy logowania: wbudowane i własne](#poziomy-logowania-wbudowane-i-własne)
6. [Tryb i logowanie `dev` (diagnostyka programisty)](#tryb-i-logowanie-dev-diagnostyka-programisty)
7. [Pola kontekstowe i bezpieczeństwo danych](#pola-kontekstowe-i-bezpieczeństwo-danych)
8. [Hierarchia gałęzi, `Mute`, `Focus` i `Verbose`](#hierarchia-gałęzi-mute-focus-i-verbose)
9. [Logowanie wyjątków](#logowanie-wyjątków)
10. [Układ plików, formaty, rotacja i archiwizacja `.tgz`](#układ-plików-formaty-rotacja-i-archiwizacja-tgz)
11. [Konfiguracja TOML i fallback](#konfiguracja-toml-i-fallback)
12. [Wydajność: rate limiter, deduplikacja, sampling i async](#wydajność-rate-limiter-deduplikacja-sampling-i-async)
13. [Rozszerzenia: `Request_ID`, hooki i statystyki](#rozszerzenia-request_id-hooki-i-statystyki)
14. [Testowanie z `Memory_Sink`](#testowanie-z-memory_sink)
15. [Analiza plików `.jsonl` w DuckDB](#analiza-plików-jsonl-w-duckdb)
16. [Dobrze / Źle (najczęstsze pułapki)](#dobrze--źle-najczęstsze-pułapki)
17. [Struktura katalogów](#struktura-katalogów)
18. [Licencja i autor](#licencja-i-autor)

---

## Najważniejsze możliwości

- **Poziomy `0 .. 100`** (`TRACE`, `DEBUG`, `INFO`, `WARN`, `ERROR`, `CRITICAL` / `FATAL`) oraz **nazwane własne poziomy** (`Register_Level`).
- **Hierarchiczne gałęzie** (`App.Network.HTTP`) bez rozróżniania wielkości liter, z dziedziczeniem progów, `Verbose`, `Mute`/`Unmute` oraz trybem `Focus`.
- **Structured logging**: pary klucz–wartość (`KV`), jawne pola wrażliwe (`Secret`) oraz **automatyczne maskowanie po nazwach kluczy** (domyślne + własne z TOML).
- **Wiele formatów jednocześnie**: `plain` (`.log`), `json` (ścisły **JSON Lines** `.jsonl`, RFC 8259) oraz `logfmt` (`.logfmt`, styl `structlog`).
- **Czytelny układ plików**: bieżąca sesja na wierzchu w `logs/` (z `file_prefix` = nazwa programu), `mirror_errors` (`<prefix>-error.<ext>`), archiwum `logs/archive/YYYY/MM/DD/`, retencja i weryfikowana kompresja `.tgz` do `logs/backup/`.
- **Odporność sesji**: `run_id`, wykrywanie nieczystego zamknięcia (`.session_lock`), `Flush`, `Crash_Shutdown` (bez ryzyka deadlocka) oraz bezpieczne przycinanie UTF-8 (`max_message_length`).
- **Konfiguracja TOML** (szablony `dev.toml`, `test.toml`, `prod.toml`, `simulation_prod.toml`) z trybem *fail-safe* i centralnym fallbackiem `ChronAda.Config.Defaults`.
- **Wydajność**: twardy rate limiter, adaptacyjna deduplikacja powtórzeń z podsumowaniami, sampling (`1 na N`) oraz opcjonalna kolejka asynchroniczna z workerem.
- **Testy bez dysku**: wbudowany, chroniony bufor FIFO `Memory_Sink` (`Clear`, `Count`, `Contains`).

---

## Wymagania i szybki start

- **GNAT** (Ada 2022) + **GNATprove** (SPARK) + **Alire** (`alr`)
- opcjonalnie: **GNATcov**, `tar` (do archiwizacji `.tgz`)

```bash
make check         # diagnostyka składni (-gnatc) i stylu (-gnaty, -gnatwe)
make build         # kompilacja biblioteki (debug)
make test-aunit    # uruchomienie 45 testów jednostkowych AUnit
make prove-l1      # analiza przepływu danych SPARK L1 (ChronAda.Levels)
make example-run   # kompilacja i uruchomienie podprojektu example/ (AMU)
make verify        # pełna bramka jakości przed scaleniem
```

---

## Podpięcie w innym projekcie (`alire.toml` + `.gpr`)

Aby użyć `chron_ada` we własnej bibliotece lub aplikacji (zanim paczka trafi do oficjalnego Alire Index), dodaj zależność i pin na GitHuba w `alire.toml` swojego projektu:

```toml
[[depends-on]]
chron_ada = "*"

[[pins]]
chron_ada = { url = "https://github.com/PyCoder-Gabryl/chron_ada.git" }
```

Oraz w pliku `.gpr` projektu:

```ada
with "chron_ada";
```

- **Dla projektów publicznych:** `url = "https://github.com/PyCoder-Gabryl/chron_ada.git"` gwarantuje, że każdy po `alr build` automatycznie pobierze `chron_ada`.
- **Podczas jednoczesnego rozwoju lokalnie:** możesz chwilowo przypiąć lokalny katalog (`alr pin chron_ada --use=../chron-ada`), a przed wysłaniem na GitHuba przywrócić `url`.

---

## Pierwsze użycie (`Log` vs `ChronAda`)

Biblioteka udostępnia gotowy skrócony alias [`Log`](src/log.ads):

```ada
with Log;

procedure Main is
   Net : constant Log.Logger_Type := Log.Get ("App.Network");
begin
   Log.Init
     (Log_Dir     => "logs",
      Min_Level   => Log.Level_Info,
      Use_Colors  => True,
      Use_Console => True,
      Use_Memory  => False);

   Log.Info ("Serwer uruchomiony", [Log.KV ("host", "localhost"), Log.KV ("port", "8080")]);
   Net.Warn ("Wysoka latencja", [Log.KV ("ms", "420")]);
   Log.Fatal ("Brak dostepu do bazy danych");

   Log.Shutdown;
end Main;
```

Jeśli Twój projekt posiada już własny pakiet `Log`, zaimportuj bezpośrednio `ChronAda` i nadaj lokalny alias:

```ada
with ChronAda;
package App_Log renames ChronAda;
```

### Użycie w bibliotekach (łańcuch `Biblioteka A → Biblioteka B → Program`)

W jednym programie Ada/Alire `chron_ada` linkuje się **raz** (wszystkie warstwy współdzielą ten sam silnik i plik logu):

1. **W bibliotece importuj `with ChronAda;`** (a w `.adb` użyj lokalnego aliasu `package Lib_Log renames ChronAda;`), **nie `with Log;`** — unikniesz kolizji z pakietem `Log` w innych bibliotekach lub aplikacji.
2. **Loguj przez własną gałąź:** `ChronAda.Get ("MyLib.Sub")` (oraz `ChronAda.Spans.Start_Span`).
3. **Nie wołaj w bibliotece** `Init`, `Load_Config`, `Set_Mode`, `Clear_Focus` ani `Shutdown` — sesją zarządza wyłącznie program końcowy.
4. Dzięki temu aplikacja końcowa kontroluje cały stos bibliotek z jednego pliku TOML (np. `"MyLib" = { level = "WARN" }`).

---

## Architektura i przepływ wpisu

```mermaid
flowchart LR
   A["Log.Info / Logger.Error"] --> B{"Should_Emit\n(Focus -> Mute -> Level)"}
   B -- "odrzucony" --> X["Koniec (bez zamka I/O)"]
   B -- "przechodzi" --> C{"Rate Limiter\n& Dedup"}
   C -- "limit" --> D["Podsumowanie pominięć"]
   C -- "przechodzi" --> E{"Sampling\n(<= Up_To_Level)"}
   E -- "pominięty" --> Y["Stats: dropped_sampling"]
   E -- "przechodzi" --> F["UTF-8 Truncate\n+ Auto-mask + Request_ID"]
   F --> G{"Async Mode?"}
   G -- "nie" --> H["Dispatch_Record"]
   G -- "tak" --> Q["Async_Queue\n+ Log_Worker_Type"] --> H
   H --> S1["Console_Sink (ANSI)"]
   H --> S2["File_Sink (.log / .jsonl / .logfmt / -error)"]
   H --> S3["Memory_Sink (FIFO)"]
   H --> S4["Extra Sinks"]
   H --> Z["Stats + Hook\n(poza zamkiem)"]
```

---

## Poziomy logowania: wbudowane i własne

Skala ma zakres `0 .. 100` z odstępami co `10`:

| Stała | Wartość | Etykieta | Przeznaczenie |
| :--- | :---: | :--- | :--- |
| `Level_Trace` | `10` | `[TRACE]` | Najbardziej szczegółowe śledzenie przepływu |
| `Level_Debug` | `20` | `[DEBUG]` | Diagnostyka deweloperska |
| `Level_Info` | `30` | `[INFO ]` | Normalne zdarzenia biznesowe i operacyjne |
| `Level_Warn` | `40` | `[WARN ]` | Sytuacje niepożądane, ale niekrytyczne |
| `Level_Error` | `50` | `[ERROR]` | Błędy wymagające uwagi (domyślnie dublowane do `-error.*`) |
| `Level_Critical` / `Level_Fatal` | `60` | `[CRIT ]` | Awarie krytyczne (domyślnie omijają `Focus` i rate limiter) |

### Własne nazwane poziomy numeryczne

Możesz wstawić własny poziom między standardowe i nadać mu nazwę wyświetlaną we wszystkich formatterach (`Plain`, `Json`, `Logfmt`) oraz rozpoznawaną przez parser TOML:

```ada
Audit_Level : constant Log.Level_Type := 35;
Log.Register_Level (Audit_Level, "AUDIT");
Log.Emit
  (Level   => Audit_Level,
   Message => "Zmiana uprawnien",
   Fields  =>
     [Log.KV ("role", "admin")]);
--  Wynik: [AUDIT] Zmiana uprawnien | role=admin
```

---

## Tryb i logowanie `dev` (diagnostyka programisty)

Podczas tworzenia i debugowania oprogramowania często potrzebujesz dodatkowych informacji (stan buforów, parametry zapytań, dokładna linia kodu i nazwa zadania), które **nie powinny zaśmiecać logów produkcyjnych ani spowalniać działającej aplikacji**.

W `ChronAda` rozdzielenie tych dwóch światów realizują **gotowe tryby pracy (`Mode_Type`)**:

| Tryb | `Min_Level` | Kolory | Konsola | `Memory_Sink` | Frakcja s | Domyślny format pliku |
| :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| `Mode_Dev` | `DEBUG` | `True` | `True` | `False` | `True` | `plain` (`.log`) |
| `Mode_Test` | `TRACE` | `False` | `False` | `True` | `False` | brak (`log_dir = ""`) |
| `Mode_Prod` | `INFO` | `False` | `True` | `False` | `True` | `json` (`.jsonl`, `append_daily`) |
| `Mode_Simulation_Prod` | `INFO` | `False` | `True` | `False` | `True` | `json` + `logfmt` (`file_prefix = "sim"`) |

**Zalecany wzorzec pracy programisty:**
- Diagnostykę deweloperską umieszczaj na poziomie **`Debug` / `Trace`** (opcjonalnie z `Verbose => True` lub włączonym `Set_Verbose (True)` na konkretnej gałęzi), co automatycznie dołącza `src=plik:linia`, `task=...` i ułamki sekund.
- Na etapie wytwarzania używaj `dev.toml` (`Mode_Dev`).
- Przed wdrożeniem przełącz konfigurację na `simulation_prod.toml` (lokalna próba z regułami produkcji, bez ryzyka mieszania logów dzięki `file_prefix = "sim"`), a na serwerze użyj `prod.toml`.
- Wpisy `Debug` / `Trace` są w produkcji odfiltrowywane **przed założeniem zamka I/O i przed budową `Log_Record`**, więc nie obciążają ścieżki produkcyjnej.

---

## Pola kontekstowe i bezpieczeństwo danych

```ada
Log.Info
  ("Logowanie uzytkownika",
   [Log.KV ("user", "adam"),
    Log.Secret ("session_id", Raw_Session_Id),
    Log.KV ("password", Raw_Pass)]); --  zamaskowane automatycznie!
```

- **`Log.Secret (Key, Value)`** — zawsze maskuje wartość jako `***` we wszystkich formatterach i w `Memory_Sink`.
- **Auto-maskowanie po nazwie klucza** (domyślnie aktywne) — wykrywa podciągi (case-insensitive):
  `password`, `passwd`, `secret`, `token`, `api_key`, `apikey`, `authorization`.
- **Własne klucze wrażliwe:** przez API (`Log.Add_Sensitive_Key ("pesel");`) lub w TOML (`[security] sensitive_keys = ["pesel", "card_number"]`).
- **Limit długości wiadomości (`max_message_length`):** domyślnie `4096` bajtów (`0` = bez limitu), przycinane w sposób **bezpieczny dla UTF-8** (nie przecina wielobajtowych znaków w połowie) z sufiksem `...[truncated]`.

---

## Hierarchia gałęzi, `Mute`, `Focus` i `Verbose`

```ada
Net  : constant Log.Logger_Type := Log.Get ("App.Network");
Http : constant Log.Logger_Type := Log.Get ("app.network.http"); --  case-insensitive!
Ui   : constant Log.Logger_Type := Log.Get ("App.UI");

Net.Set_Level (Log.Level_Debug);    --  Http dziedziczy DEBUG
Net.Set_Verbose (True);             --  dodaje src=plik:linia, task=..., .fff
Ui.Mute;                            --  jednorazowe powiadomienie systemowe
Net.Focus (Allow_Critical => True); --  przepuszcza tylko App.Network.* i CRITICAL
Log.Clear_Focus;
Ui.Unmute;
Net.Reset_Level;
Net.Reset_Verbose;
```

Kolejność sprawdzania filtrów (bez zakładania zamka I/O): **`Focus` → `Mute` → `Effective_Level`**.

---

## Logowanie wyjątków

```ada
begin
   Do_Work;
exception
   when E : others =>
      Log.Get ("App.Worker").Log_Exception
        (E            => E,
         Message      => "Nie udalo sie wykonac zadania",
         Fields       => [Log.KV ("job_id", "42")],
         Include_Info => True); --  dodaje exc_info (bezpiecznie escapowane w JSONL)
end;
```

Automatycznie dopisuje pola `exception` (`Exception_Name`), `exc_msg` (`Exception_Message`) oraz opcjonalnie `exc_info` (`Exception_Information`).

---

## Układ plików, formaty, rotacja i archiwizacja `.tgz`

```mermaid
flowchart TD
   A["logs/\n(aktywna sesja + części .001, .002)"] -->|"nowa sesja (on_start = new_file)"| B["logs/archive/YYYY/MM/DD/\n(poprzednie sesje, płasko)"]
   B -->|"Compress_Archive / Compress_Archive_Async\n(pomija dzisiejszy dzień, weryfikacja tar -tzf)"| C["logs/backup/YYYY-MM-DD.tgz"]
   B -->|"retencja (retention_days > 0)"| D["usunięcie przeterminowanych plików"]
```

- **Aktywna sesja zawsze na wierzchu** w `logs/`:
  - `<prefix>.log` (`plain`), `<prefix>.jsonl` (`json`), `<prefix>.logfmt` (`logfmt`),
  - `<prefix>-error.<ext>` — gdy `mirror_errors = true`, wpisy `ERROR` i `CRITICAL` trafiają **i** do głównego dziennika (kontekst), **i** do pliku błędów.
- **Prefiks pliku (`file_prefix`):** domyślnie pobierany automatycznie z nazwy programu (`Ada.Command_Line.Command_Name`). Możesz go nadpisać (np. `file_prefix = "sim"`) lub wyłączyć (`use_program_prefix = false`).
- **Format `.jsonl` (JSON Lines / NDJSON):** każda linia (łącznie ze znacznikami `session_start` / `session_end`) jest osobnym, poprawnym obiektem JSON (RFC 8259) — gotowym do strumieniowego odczytu (`tail -f`, `jq`, `DuckDB`).
- **Rotacja numerowana:** gdy `max_file_size_bytes > 0`, zrotowane części otrzymują sufiksy `.001`, `.002`, ... (`0` = wyłączona).
- **Weryfikowana kompresja `.tgz`:**
```ada
Log.Compress_Archive (Log_Dir => "logs", Older_Than_Days => 1, Archived_Count => Cnt, Ok => Ok);
--  lub współbieżnie w tle:
Log.Compress_Archive_Async (Log_Dir => "logs", Older_Than_Days => 1);
```
  Kompresja **zawsze pomija dzisiejszy dzień** i usuwa wyłącznie ten katalog dzienny, którego archiwum przeszło test integralności (`tar -tzf`, kod wyjścia `0`, rozmiar `> 0`).

---

## Konfiguracja TOML i fallback

Gotowe szablony znajdziesz w `data/configs/templates/`: `dev.toml`, `test.toml`, `prod.toml`, `simulation_prod.toml`.

```ada
Ok : Boolean := False;
Log.Load_Config ("data/configs/templates/dev.toml", Ok => Ok);
--  Bezpieczny hot-reload (sprawdza Modification_Time i rozmiar):
Log.Reload_Config_If_Changed (Reloaded => Reloaded, Ok => Ok);
```

W razie braku pliku lub błędu składni `ChronAda.Config` **nie przerywa działania aplikacji** — wypisuje ostrzeżenie na `stderr` i bezpiecznie stosuje wartości z [`src/configs/chronada-config-defaults.ads`](src/configs/chronada-config-defaults.ads).

### Pełny przykład pliku TOML (klucze w ASCII dla `ada_toml`)

```toml
[logger]
mode = "dev"                 # dev | test | prod | simulation_prod
min_level = "DEBUG"          # nazwa (w tym wlasna) lub liczba 0..100
verbose = false
time_fraction = true

[console]
enabled = true
colors = true

[memory]
enabled = false
max_entries = 1000

[file]
log_dir = "logs"             # "" wylacza zapis do pliku
use_program_prefix = true
file_prefix = ""             # np. "sim" nadpisuje nazwe programu
formats = ["plain", "json", "logfmt"]
on_start = "new_file"        # new_file | append_daily
split_by_level = false
mirror_errors = true         # dubluje ERROR i CRITICAL do <prefix>-error.<ext>
max_file_size_bytes = 0      # 0 = rotacja po rozmiarze wylaczona
rotate_daily = true
retention_days = 0           # 0 = retencja w archive/ wylaczona

[security]
auto_mask_keys = true
max_message_length = 4096    # 0 = bez limitu (UTF-8 safe)
sensitive_keys = ["pesel"]

[throttling]
max_per_window = 0           # 0 = rate limiter wylaczony
window_ms = 1000
dedup_window_ms = 0          # 0 = deduplikacja wylaczona
async_mode = false

[branches]
#  Klucze z kropkami piszemy w cudzyslowie:
"App.Network" = { level = "TRACE", verbose = true }
"App.UI"      = { muted = true }

[focus]
target = ""
allow_critical = true
```

> **Ważne:** używana wersja `ada_toml` wymaga czystego ASCII w plikach `.toml` (bez polskich znaków diakrytycznych i myślnika w komentarzach).

---

## Wydajność: rate limiter, deduplikacja, sampling i async

```ada
Log.Set_Rate_Limit (Max_Per_Window => 100, Window_Ms => 1_000, Bypass_From_Level => Log.Level_Critical);
Log.Set_Dedup_Window (Window_Ms => 500);
Log.Set_Sampling (Every_N => 10, Up_To_Level => Log.Level_Debug);
Log.Set_Async_Mode (True);
--  ... praca aplikacji ...
Log.Flush;
Log.Set_Async_Mode (False);
```

- Po zakończeniu okna czasowego (lub przy `Flush` / `Shutdown`) logger wypisuje jedno podsumowanie systemowe, ile wpisów zostało pominiętych.
- Wpisy `>= Level_Critical` domyślnie omijają limiter i sampling.
- `Log.Crash_Shutdown ("Powod")` celowo zapisuje `(crashed)` synchronicznie bez `Access_Lock` i bez kolejki async (brak deadlocka).

---

## Spany czasu trwania (RAII `ChronAda.Spans`)

`ChronAda.Spans.Span_Type` wykorzystuje `Limited_Controlled` i zegar monotoniczny `Ada.Real_Time`. Automatycznie zapisuje pole `duration_ms` przy wyjściu z bloku — **również wtedy, gdy w środku poleci wyjątek**:

```ada
with ChronAda.Spans;
with Log;

declare
   S : ChronAda.Spans.Span_Type :=
     ChronAda.Spans.Start_Span
       (Logger    => Log.Get ("App.Database"),
        Name      => "query.users",
        Level     => Log.Level_Debug,
        Log_Start => True);
begin
   delay 0.015;
   ChronAda.Spans.Finish (S, [Log.KV ("rows", "12")]);
end;
```

---

## Rozszerzenia: `Request_ID`, hooki i statystyki

```ada
Log.Set_Request_Id ("REQ-100");        --  dopisywane jako request_id=REQ-100
Log.Set_Hook (My_Callback'Access);     --  woływane poza zamkiem I/O
Ada.Text_IO.Put_Line (Log.Stats_Report);
Log.Clear_Request_Id;
Log.Clear_Hook;
```

---

## Testowanie z `Memory_Sink`

```ada
Log.Set_Mode (Log.Mode_Test);
Log.Clear;
--  ... kod testowany ...
Assert (Log.Count (Log.Level_Error) = 1, "Oczekiwano 1 bledu");
Assert (Log.Contains (Log.Level_Error, "timeout"), "Brak wpisu timeout");
Assert (not Log.Contains ("tajny-token"), "Secret nie mogl wyciec");
```

---

## Analiza plików `.jsonl` w DuckDB

```sql
--  Wszystkie błędy z bieżącej sesji
SELECT ts, level, logger, msg, fields.code AS code
FROM read_json_auto('logs/*.jsonl')
WHERE level IN ('ERROR', 'CRITICAL')
ORDER BY ts DESC;

--  Podsumowanie z całego archiwum
SELECT level, count(*) AS cnt
FROM read_json_auto('logs/archive/**/*.jsonl', ignore_errors = true)
WHERE level IS NOT NULL
GROUP BY level
ORDER BY cnt DESC;
```

---

## Dobrze / Źle

| Dobrze | Źle |
| :--- | :--- |
| `Log.Secret ("token", Tok)` lub własne klucze w `[security]` | `Log.KV ("my_pass", Raw)` bez dodania `"my_pass"` do `sensitive_keys` |
| Diagnostyka deweloperska na `Debug`/`Trace` (`Mode_Dev`) | Zostawianie `Debug`/`Verbose` na stałe w `prod.toml` |
| `Log.Focus ("App.Db")` do chwilowego debugowania jednego modułu | Zmienianie globalnego `Set_Level (Error)` na stałe |
| `Crash_Shutdown` w globalnym `exception` w `main` | Wołanie `Log.*` wewnątrz własnego `Sink.Write` (ryzyko deadlocka) |
| Pliki `.toml` w czystym ASCII | Polskie znaki diakrytyczne w komentarzach `.toml` (`ada_toml`) |

---

## Nowości `1.1.0` i narzędzia CLI (`tools/`)

- **Typowane pola i ergonomia:** `KV_Int`, `KV_Bool`, `KV_Float` (natywne liczby i booleany w `.jsonl`), `With_Fields` (bound loggers), `Is_Enabled`, `Info_Once`/`Warn_Once`, `Warn_If`/`Error_If`.
- **Kontekst per zadanie (`Ada.Task_Attributes`):** izolowany `Request_ID` między zadaniami w TUI/GUI/serwerach.
- **Konsola i środowisko:** `colors = "auto" | "always" | "never"` (`isatty`), `errors_to_stderr`, `CHRON_LOG_LEVEL="info,App.Net=debug"` (`Apply_Level_Spec`), limit wartości `KV` (`max_field_value_length = 512`), batching `flush_every_n`, `async_overflow = "block" | "drop_newest"` oraz `flush_interval_ms`.
- **Diagnostyka i dysk:** Flight Recorder (`Set_Flight_Recorder` — zrzut ostatnich `N` wpisów `DEBUG`/`TRACE` przy `ERROR`), SHA-256 hash chaining (`Set_Hash_Chaining`), alertowanie sliding-window (`Configure_Alert`), `mirror_levels`, `archive_format = "tgz" | "zst"` (fallback na `.tgz` przy braku `zstd`) oraz `max_total_disk_mb` (`Enforce_Disk_Quota`).
- **Narzędzia CLI (`alr exec -- gprbuild -p -P tools/tools.gpr`):**
  - `tools/bin/chron-tail` — kolorowy podgląd `.jsonl` w osobnym oknie (`--follow`, `--level`, `--logger`, `--req`, `--grep`, `--spawn` lub TOML `[tail] auto_open = true`).
  - `tools/bin/chron-log` + `tools/shell/chron.{sh,zsh}` — logowanie ze skryptów `bash`/`zsh`/CI z domyślnym prefiksem `shell`.

---

## Struktura katalogów

| Katalog | Rola |
| :--- | :--- |
| `src/chronada.{ads,adb}`, `src/log.ads` | Publiczny interfejs biblioteki i alias `Log` |
| `src/configs/` | Loader TOML (`chronada-config`) oraz fallback (`chronada-config-defaults`) |
| `src/core/` | Poziomy (`SPARK_Mode On`), hierarchia, rekordy, bezpieczeństwo, limiter, rozszerzenia |
| `src/driver/` | Formattery (`Plain`, `Json`, `Logfmt`), sinki, dyspozytor I/O i archiwizator `.tgz` |
| `data/configs/` | Pragmy kompilatora `.adc` oraz szablony `templates/{dev,test,prod,simulation_prod}.toml` |
| `example/` | Launcher `src/main.adb` oraz modułowe przykłady w `example/src/app/demo_*.{ads,adb}` |
| `tools/` | Narzędzia CLI `chron-tail`, `chron-log` oraz helpery `shell/chron.{sh,zsh}` |
| `tests/` | Uprząż testowa AUnit (45 testów w 13 zestawach) |

---

## Licencja i autor

- **Autor:** PyCoder Gabryl (<pycoder.gabryl@gmail.com>)
- **Repozytorium:** [github.com/PyCoder-Gabryl/chron_ada](https://github.com/PyCoder-Gabryl/chron_ada)
- **Licencja:** Apache License 2.0 — szczegóły w pliku [`LICENSE`](LICENSE)
