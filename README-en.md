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

A modular, thread-safe logging library for **Ada 2022** with **SPARK** verification (`ChronAda.Levels`), **TOML** configuration (`ada_toml`), **AUnit** tests, and simultaneous output in **plain**, **JSON Lines (`.jsonl`)**, and **logfmt** formats.

> **Wersja polska:** [README.md](README.md)
>
> **Project status:** stable release `1.1.0`.

---

## Table of Contents

1. [Key Features](#key-features)
2. [Requirements & Quick Start](#requirements--quick-start)
3. [First Usage (`Log` vs `ChronAda`)](#first-usage-log-vs-chronada)
4. [Architecture & Entry Pipeline](#architecture--entry-pipeline)
5. [Log Levels: Built-in and Custom](#log-levels-built-in-and-custom)
6. [`dev` Mode & Developer Diagnostics](#dev-mode--developer-diagnostics)
7. [Context Fields & Data Safety](#context-fields--data-safety)
8. [Branch Hierarchy, `Mute`, `Focus`, and `Verbose`](#branch-hierarchy-mute-focus-and-verbose)
9. [Logging Exceptions](#logging-exceptions)
10. [File Layout, Formats, Rotation & `.tgz` Archiving](#file-layout-formats-rotation--tgz-archiving)
11. [TOML Configuration & Fallback](#toml-configuration--fallback)
12. [Performance: Rate Limiter, Dedup, Sampling & Async](#performance-rate-limiter-dedup-sampling--async)
13. [RAII Duration Spans (`ChronAda.Spans`)](#raii-duration-spans-chronadaspans)
14. [Extensions: `Request_ID`, Hooks & Statistics](#extensions-request_id-hooks--statistics)
15. [Testing with `Memory_Sink`](#testing-with-memory_sink)
16. [Analyzing `.jsonl` with DuckDB](#analyzing-jsonl-with-duckdb)
17. [Do's and Don'ts](#dos-and-donts)
18. [Directory Layout](#directory-layout)
19. [License & Author](#license--author)

---

## Key Features

- **Numeric levels `0 .. 100`** (`TRACE`, `DEBUG`, `INFO`, `WARN`, `ERROR`, `CRITICAL` / `FATAL`) plus **named custom levels** (`Register_Level`).
- **Hierarchical branches** (`App.Network.HTTP`), case-insensitive, inheriting thresholds, `Verbose`, `Mute`/`Unmute`, and `Focus`.
- **Structured logging**: key–value pairs (`KV`), explicit sensitive fields (`Secret`), and **automatic masking by key name** (defaults + custom TOML keys).
- **Multiple simultaneous formats**: `plain` (`.log`), `json` (strict **JSON Lines** `.jsonl`, RFC 8259), and `logfmt` (`.logfmt`, `structlog`-style).
- **Clean file layout**: active session directly in `logs/` (`file_prefix` defaults to executable name), `mirror_errors` (`<prefix>-error.<ext>`), `logs/archive/YYYY/MM/DD/`, retention, and verified `.tgz` compression into `logs/backup/`.
- **Session resilience**: `run_id`, unclean shutdown detection (`.session_lock`), `Flush`, deadlock-free `Crash_Shutdown`, and UTF-8-safe truncation (`max_message_length`).
- **TOML configuration** (`dev.toml`, `test.toml`, `prod.toml`, `simulation_prod.toml`) with fail-safe fallback to `ChronAda.Config.Defaults`.
- **Performance**: hard rate limiter, adaptive duplicate throttling with summaries, sampling (`1 of N`), and optional async FIFO queue with lazy worker task.
- **Disk-free unit testing**: built-in protected FIFO `Memory_Sink` (`Clear`, `Count`, `Contains`).

---

## Requirements & Quick Start

- **GNAT** (Ada 2022) + **GNATprove** (SPARK) + **Alire** (`alr`)
- optional: **GNATcov**, `tar` (for `.tgz` archiving)

```bash
make check         # syntax (-gnatc) and style (-gnaty, -gnatwe) checks
make build         # build library (debug)
make test-aunit    # run 45 AUnit unit tests
make prove-l1      # SPARK L1 data flow analysis (ChronAda.Levels)
make example-run   # build and run AMU subproject example/
make verify        # full quality gate before merge
```

---

## Using in Another Project (`alire.toml` + `.gpr`)

To use `chron_ada` in your own library or application (before publishing to the Alire Index), add the dependency and GitHub pin in your project's `alire.toml`:

```toml
[[depends-on]]
chron_ada = "*"

[[pins]]
chron_ada = { url = "https://github.com/PyCoder-Gabryl/chron_ada.git" }
```

And in your `.gpr` file:

```ada
with "chron_ada";
```

- **For public repositories:** pinning the GitHub URL ensures `alr build` fetches `chron_ada` automatically for every user.
- **For simultaneous local development:** temporarily run `alr pin chron_ada --use=../chron-ada`, then restore the GitHub `url` before pushing.

---

## First Usage (`Log` vs `ChronAda`)

The library provides the shorthand package alias [`Log`](src/log.ads):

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

   Log.Info ("Server started", [Log.KV ("host", "localhost"), Log.KV ("port", "8080")]);
   Net.Warn ("High latency", [Log.KV ("ms", "420")]);
   Log.Fatal ("Database unavailable");

   Log.Shutdown;
end Main;
```

If your project already defines a `Log` package, import `ChronAda` directly and declare your own alias:

```ada
with ChronAda;
package App_Log renames ChronAda;
```

### Using in Libraries (`Library A -> Library B -> Application`)

In an Ada/Alire executable, `chron_ada` is linked **once** (all libraries and the host app share the same runtime engine and log files):

1. **Import `with ChronAda;` inside libraries** (use a local alias `package Lib_Log renames ChronAda;` in `.adb`), **not `with Log;`** — avoids package name collisions with other libraries or the host app.
2. **Log through a dedicated branch:** `ChronAda.Get ("MyLib.Sub")` (and `ChronAda.Spans.Start_Span`).
3. **Never call `Init`, `Load_Config`, `Set_Mode`, `Clear_Focus`, or `Shutdown` inside a library** — session lifecycle belongs strictly to the final application.
4. The host application then controls the entire library stack from a single TOML file (e.g., `"MyLib" = { level = "WARN" }`).

---

## Architecture & Entry Pipeline

```mermaid
flowchart LR
   A["Log.Info / Logger.Error"] --> B{"Should_Emit\n(Focus -> Mute -> Level)"}
   B -- "dropped" --> X["Done (no I/O lock)"]
   B -- "allowed" --> C{"Rate Limiter\n& Dedup"}
   C -- "limited" --> D["Drop summary"]
   C -- "allowed" --> E{"Sampling\n(<= Up_To_Level)"}
   E -- "skipped" --> Y["Stats: dropped_sampling"]
   E -- "allowed" --> F["UTF-8 Truncate\n+ Auto-mask + Request_ID"]
   F --> G{"Async Mode?"}
   G -- "no" --> H["Dispatch_Record"]
   G -- "yes" --> Q["Async_Queue\n+ Log_Worker_Type"] --> H
   H --> S1["Console_Sink (ANSI)"]
   H --> S2["File_Sink (.log / .jsonl / .logfmt / -error)"]
   H --> S3["Memory_Sink (FIFO)"]
   H --> S4["Extra Sinks"]
   H --> Z["Stats + Hook\n(outside lock)"]
```

---

## Log Levels: Built-in and Custom

Levels span `0 .. 100` in increments of `10`:

| Constant | Value | Label | Purpose |
| :--- | :---: | :--- | :--- |
| `Level_Trace` | `10` | `[TRACE]` | Finer-grained execution tracing |
| `Level_Debug` | `20` | `[DEBUG]` | Developer diagnostics |
| `Level_Info` | `30` | `[INFO ]` | Normal business & operational events |
| `Level_Warn` | `40` | `[WARN ]` | Unexpected but non-critical situations |
| `Level_Error` | `50` | `[ERROR]` | Errors requiring attention (mirrored to `-error.*` by default) |
| `Level_Critical` / `Level_Fatal` | `60` | `[CRIT ]` | Critical failures (bypass `Focus` & limiter by default) |

### Custom Named Levels

```ada
Audit_Level : constant Log.Level_Type := 35;
Log.Register_Level (Audit_Level, "AUDIT");
Log.Emit
  (Level   => Audit_Level,
   Message => "Permission changed",
   Fields  =>
     [Log.KV ("role", "admin")]);
--  Output: [AUDIT] Permission changed | role=admin
```

---

## `dev` Mode & Developer Diagnostics

During active development you need extra diagnostic context (buffer states, source file/line, task ID) that **should not clutter production logs or slow down hot paths**.

| Mode | `Min_Level` | Colors | Console | `Memory_Sink` | Fraction s | Default file format |
| :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| `Mode_Dev` | `DEBUG` | `True` | `True` | `False` | `True` | `plain` (`.log`) |
| `Mode_Test` | `TRACE` | `False` | `False` | `True` | `False` | none (`log_dir = ""`) |
| `Mode_Prod` | `INFO` | `False` | `True` | `False` | `True` | `json` (`.jsonl`, `append_daily`) |
| `Mode_Simulation_Prod` | `INFO` | `False` | `True` | `False` | `True` | `json` + `logfmt` (`file_prefix = "sim"`) |

Filtered `Debug`/`Trace` entries are rejected **before acquiring the I/O lock and before building `Log_Record`**.

---

## Context Fields & Data Safety

```ada
Log.Info
  ("User login",
   [Log.KV ("user", "adam"),
    Log.Secret ("session_id", Raw_Session_Id),
    Log.KV ("password", Raw_Pass)]); --  auto-masked!
```

- **`Log.Secret (Key, Value)`** always renders as `***` in all formatters and `Memory_Sink`.
- **Auto-masking by key name** (enabled by default, case-insensitive substring match):
  `password`, `passwd`, `secret`, `token`, `api_key`, `apikey`, `authorization`.
- Add custom keys via `Log.Add_Sensitive_Key ("pesel");` or TOML `[security] sensitive_keys = ["pesel"]`.
- **UTF-8-safe truncation (`max_message_length`):** defaults to `4096` bytes (`0` = unlimited) with suffix `...[truncated]`.

---

## Branch Hierarchy, `Mute`, `Focus`, and `Verbose`

```ada
Net  : constant Log.Logger_Type := Log.Get ("App.Network");
Http : constant Log.Logger_Type := Log.Get ("app.network.http"); --  case-insensitive
Ui   : constant Log.Logger_Type := Log.Get ("App.UI");

Net.Set_Level (Log.Level_Debug);    --  Http inherits DEBUG
Net.Set_Verbose (True);             --  adds src=file:line, task=..., .fff
Ui.Mute;                            --  one-time system notice
Net.Focus (Allow_Critical => True); --  only App.Network.* and CRITICAL pass
Log.Clear_Focus;
Ui.Unmute;
Net.Reset_Level;
Net.Reset_Verbose;
```

Filter order (lock-free): **`Focus` → `Mute` → `Effective_Level`**.

---

## Logging Exceptions

```ada
begin
   Do_Work;
exception
   when E : others =>
      Log.Get ("App.Worker").Log_Exception
        (E            => E,
         Message      => "Job execution failed",
         Fields       => [Log.KV ("job_id", "42")],
         Include_Info => True);
end;
```

Automatically appends `exception`, `exc_msg`, and optionally `exc_info` (safely escaped in JSONL).

---

## File Layout, Formats, Rotation & `.tgz` Archiving

```mermaid
flowchart TD
   A["logs/\n(active session + .001, .002 parts)"] -->|"new session (on_start = new_file)"| B["logs/archive/YYYY/MM/DD/\n(previous sessions, flat)"]
   B -->|"Compress_Archive / Compress_Archive_Async\n(skips today, verifies tar -tzf)"| C["logs/backup/YYYY-MM-DD.tgz"]
   B -->|"retention (retention_days > 0)"| D["delete expired files"]
```

- **Active session at top level** in `logs/`: `<prefix>.log`, `<prefix>.jsonl`, `<prefix>.logfmt`, plus `<prefix>-error.<ext>` when `mirror_errors = true`.
- **`file_prefix`** defaults to the executable name (`Ada.Command_Line.Command_Name`). Override with `file_prefix = "sim"` or disable with `use_program_prefix = false`.
- **`.jsonl` (JSON Lines / NDJSON):** every line (including `session_start`/`session_end`) is a valid RFC 8259 JSON object.
- **Numbered rotation:** `.001`, `.002`, ... when `max_file_size_bytes > 0` (`0` = disabled).
- **Verified `.tgz` archiving:** always skips today's directory and deletes an archived day directory only after `tar -tzf` succeeds and archive size `> 0`.

---

## TOML Configuration & Fallback

Templates live in `data/configs/templates/`: `dev.toml`, `test.toml`, `prod.toml`, `simulation_prod.toml`.
Runtime hot-reload is supported via `Log.Reload_Config_If_Changed (Reloaded, Ok)` (checks `Modification_Time` and file size; keeps the previous valid config on syntax errors).
Missing or corrupted TOML files never crash the host application; `ChronAda.Config` logs a warning to `stderr` and applies safe defaults from [`src/configs/chronada-config-defaults.ads`](src/configs/chronada-config-defaults.ads).

> **Note:** keep `.toml` files in plain ASCII (required by the bundled `ada_toml` version).

---

## Performance: Rate Limiter, Dedup, Sampling & Async

```ada
Log.Set_Rate_Limit (Max_Per_Window => 100, Window_Ms => 1_000, Bypass_From_Level => Log.Level_Critical);
Log.Set_Dedup_Window (Window_Ms => 500);
Log.Set_Sampling (Every_N => 10, Up_To_Level => Log.Level_Debug);
Log.Set_Async_Mode (True);
Log.Flush;
Log.Set_Async_Mode (False);
```

---

## RAII Duration Spans (`ChronAda.Spans`)

`ChronAda.Spans.Span_Type` uses `Limited_Controlled` and the monotonic `Ada.Real_Time` clock. It logs `duration_ms` automatically on scope exit — **including when an exception unwinds the block**:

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

## Extensions: `Request_ID`, Hooks & Statistics

```ada
Log.Set_Request_Id ("REQ-100");
Log.Set_Hook (My_Callback'Access);
Ada.Text_IO.Put_Line (Log.Stats_Report);
Log.Clear_Request_Id;
Log.Clear_Hook;
```

---

## Testing with `Memory_Sink`

```ada
Log.Set_Mode (Log.Mode_Test);
Log.Clear;
Assert (Log.Count (Log.Level_Error) = 1, "Expected 1 error");
Assert (Log.Contains (Log.Level_Error, "timeout"), "Missing timeout entry");
Assert (not Log.Contains ("secret-token"), "Secret must not leak");
```

---

## Analyzing `.jsonl` with DuckDB

```sql
SELECT ts, level, logger, msg, fields.code AS code
FROM read_json_auto('logs/*.jsonl')
WHERE level IN ('ERROR', 'CRITICAL')
ORDER BY ts DESC;
```

---

## Do's and Don'ts

| Do | Don't |
| :--- | :--- |
| Use `Log.Secret` or add custom keys in `[security]` | Pass raw secrets via `Log.KV` with custom unconfigured key names |
| Keep dev diagnostics on `Debug`/`Trace` (`Mode_Dev`) | Leave `Debug`/`Verbose` enabled permanently in `prod.toml` |
| Use `Log.Focus ("App.Db")` for targeted debugging | Permanently raise global level to `Error` |
| Call `Crash_Shutdown` in top-level `exception` handler | Call `Log.*` inside a custom `Sink.Write` (deadlock risk) |
| Keep `.toml` files plain ASCII | Use multi-byte UTF-8 characters in `.toml` comments |

---

## What's New in `1.1.0` & CLI Tools (`tools/`)

- **Typed fields & ergonomics:** `KV_Int`, `KV_Bool`, `KV_Float` (native JSON numbers/booleans in `.jsonl`), `With_Fields` (bound loggers), `Is_Enabled`, `Info_Once`/`Warn_Once`, `Warn_If`/`Error_If`.
- **Task-local context (`Ada.Task_Attributes`):** isolated `Request_ID` per Ada task across TUI/GUI/servers.
- **Console & env overrides:** `colors = "auto" | "always" | "never"` (`isatty`), `errors_to_stderr`, `CHRON_LOG_LEVEL="info,App.Net=debug"` (`Apply_Level_Spec`), `max_field_value_length = 512`, `flush_every_n` batching, `async_overflow = "block" | "drop_newest"`, and `flush_interval_ms`.
- **Diagnostics & disk safety:** Flight Recorder (`Set_Flight_Recorder` dumps last `N` `DEBUG`/`TRACE` entries on `ERROR`), SHA-256 hash chaining (`Set_Hash_Chaining`), sliding-window alerting (`Configure_Alert`), `mirror_levels`, `archive_format = "tgz" | "zst"` (safe `.tgz` fallback if `zstd` is missing), and `max_total_disk_mb` (`Enforce_Disk_Quota`).
- **CLI tools (`alr exec -- gprbuild -p -P tools/tools.gpr`):**
  - `tools/bin/chron-tail` — color `.jsonl` viewer (`--follow`, `--level`, `--logger`, `--req`, `--grep`, `--spawn` or TOML `[tail] auto_open = true`).
  - `tools/bin/chron-log` + `tools/shell/chron.{sh,zsh}` — shell logging for `bash`/`zsh`/CI scripts (default `shell` prefix).

---

## Directory Layout

| Directory | Purpose |
| :--- | :--- |
| `src/chronada.{ads,adb}`, `src/log.ads` | Public API and shorthand `Log` alias |
| `src/configs/` | TOML loader (`chronada-config`) and defaults (`chronada-config-defaults`) |
| `src/core/` | Levels (`SPARK_Mode On`), hierarchy, records, safety, limiter, extensions, spans |
| `src/driver/` | Formatters (`Plain`, `Json`, `Logfmt`), sinks, I/O dispatcher, `.tgz` archiver |
| `data/configs/` | Compiler `.adc` pragmas and TOML templates |
| `example/` | `src/main.adb` launcher and modular `example/src/app/demo_*.{ads,adb}` |
| `tools/` | CLI tools `chron-tail`, `chron-log` and `shell/chron.{sh,zsh}` helpers |
| `tests/` | AUnit test harness (45 tests across 13 suites) |

---

## License & Author

- **Author:** PyCoder Gabryl (<pycoder.gabryl@gmail.com>)
- **Repository:** [github.com/PyCoder-Gabryl/chron_ada](https://github.com/PyCoder-Gabryl/chron_ada)
- **License:** Apache License 2.0 — see [`LICENSE`](LICENSE)
