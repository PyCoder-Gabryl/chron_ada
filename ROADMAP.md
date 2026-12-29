## Podsumowanie całej rozmowy + dokumentacja projektowa loggera

Poniżej znajdziesz kompletny materiał, na którym możesz opierać implementację:

1. **Podsumowanie ustaleń** z całej rozmowy
2. **Szczegółowa dokumentacja projektowa** (jak ma działać)
3. **Roadmapa prac** – od najprostszej wersji do docelowej
4. **Cykl rozwoju** i kolejne fazy

# 1. Podsumowanie ustaleń z rozmowy


| Temat                  | Decyzja                                                                |
| ---------------------- | ---------------------------------------------------------------------- |
| Język / dystrybucja   | Ada, biblioteka na GitHubie + docelowo Alire                           |
| Poziomy                | TRACE, DEBUG, INFO, WARN, ERROR,**CRITICAL**(alias FATAL)              |
| Własne poziomy        | Opcjonalne, kilka naraz, każdy na osobnej wartości numerycznej       |
| Gałęzie / hierarchia | Nazwy z kropkami (`App.Network`), dziedziczenie poziomów              |
| Structured logging     | Tak – kontekst klucz-wartość                                        |
| Formaty plików        | `json`,`plain`,`fmd`– dowolna kombinacja                              |
| Pliki per poziom       | Konfigurowalne (`split_by_level`)                                      |
| Struktura katalogów   | `logs/YYYY/MM/DD/`                                                     |
| Start programu         | Nowy plik**lub**dopisywanie do dziennego – konfigurowalne             |
| Rotacja                | Po rozmiarze i/lub dacie                                               |
| Retencja               | Kasowanie lub archiwizacja do`.tgz`– wszystko w configu               |
| Sinki                  | Console, File, Memory, Null (Network w przyszłości)                  |
| Kolory                 | Tylko w konsoli                                                        |
| Verbose                | Globalnie / per gałąź / per komunikat – wzbogaca automatyczne pola |
| Throttling + limiter   | Tak, z podsumowaniami pominiętych wiadomości                         |
| Dane wrażliwe         | Oznaczanie pól + maskowanie                                           |
| Tryby                  | `dev`,`test`,`prod`,`simulation_prod`                                  |
| Wyciszanie             | Per gałąź +`Focus`na jeden moduł + jednorazowe powiadomienie       |
| Sesje                  | `SESSION START`/ \`SESSION END (clean                                  |
| Statystyki             | O samym loggerze (liczniki, gałęzie, throttling…)                   |
| Wielowątkowość      | Tak – thread-safe                                                     |
| Konfiguracja           | TOML + gotowe szablony                                                 |
| Testy                  | Memory\_Sink + asercje (`Contains`,`Count`…)                          |
| Budowa                 | Od prostego rdzenia, potem kolejne warstwy                             |

# 2. Dokumentacja projektowa – jak ma działać logger

## 2.1 Cele biblioteki

* Łatwy w użyciu w małych i dużych projektach Ada
* Wysoce konfigurowalny
* Modułowy i rozwijalny
* Bezpieczny wielowątkowo
* Wydajny przy dużym natężeniu logów
* Przyjazny zarówno człowiekowi (konsola), jak i analizie (JSON + DuckDB)

## 2.2 Podstawowe pojęcia

**Logger** – obiekt (lub globalny interfejs), przez który wysyła się komunikaty.
**Gałąź (named logger)** – logger o nazwie hierarchicznej (`App.Database`).
**Poziom** – TRACE … CRITICAL (+ własne).
**Sink** – miejsce docelowe (konsola, plik, pamięć…).
**Formatter** – sposób zamiany rekordu logu na tekst/JSON.
**Kontekst** – mapa klucz → wartość dołączana do wiadomości.
**Sesja** – jedno uruchomienie programu (oznaczona START/END).

## 2.3 Poziomy logowania

Tekst

```
TRACE < DEBUG < INFO < WARN < ERROR < CRITICAL
```

* CRITICAL ma alias FATAL.
* Użytkownik może dodać własne poziomy i umiejscowić je między istniejącymi.

## 2.4 Gałęzie

* Hierarchia przez kropki.
* Poziom dziedziczony w dół, możliwy do nadpisania.
* Możliwość wyciszenia całej gałęzi lub tylko wybranych poziomów.
* Jednorazowe powiadomienie w logu o wyciszeniu / Focus.

## 2.5 Structured logging + kontekst

Ada

```
Log.Info ("Request finished",
          ("status" => "200", "duration_ms" => "42", "user" => "42"));
```

Pola wrażliwe:

Ada

```
Log.Info ("Login", Sensitive => ("token" => Token));
```

## 2.6 Sinki


| Sink          | Opis                                  |
| ------------- | ------------------------------------- |
| Console\_Sink | Kolorowy, czytelny tekst              |
| File\_Sink    | json / plain / fmd, rotacja, retencja |
| Memory\_Sink  | Do testów i okna GUI                 |
| Null\_Sink    | Całkowite wyciszenie                 |

## 2.7 Formaty plików

* **json** – JSON Lines (domyślny do analizy)
* **plain** – zwykły tekst
* **fmd** – ładniejszy tekst (czytelny dla człowieka)

Można włączyć kilka jednocześnie.

## 2.8 Zarządzanie plikami

Tekst

```
logs/
└── 2026/
    └── 12/
        └── 16/
            ├── app-2026-12-16T02-15-00.jsonl
            ├── app-2026-12-16T02-15-00.log
            └── ...
```

* `on_start = "new_file"` lub `"append_daily"`
* Rotacja po rozmiarze / dacie
* Retencja: kasowanie lub archiwizacja do `.tgz`

## 2.9 Sesje

Tekst

```
=== SESSION START 2026-12-16 02:15:00 run_id=01J... ===
...
=== SESSION END 2026-12-16 02:47:12 (clean) ===
```

Przy braku `SESSION END` przy następnym starcie pojawia się ostrzeżenie o nieczystym zamknięciu.

## 2.10 Throttling i limiter

* Twardy limiter (max N wiadomości na okno czasu).
* Adaptacyjny throttling – sam wykrywa zalew.
* Zawsze z podsumowaniem pominiętych wiadomości.

## 2.11 Verbose

Wzbogaca logi o dodatkowe pola (plik, linia, zadanie, dokładniejszy czas…).
Można włączać:

* globalnie
* per gałąź
* per pojedynczy komunikat

## 2.12 Tryby pracy


| Tryb             | Charakterystyka                                      |
| ---------------- | ---------------------------------------------------- |
| dev              | kolory, dużo informacji, słaby throttling          |
| test             | Memory\_Sink, asercje, powtarzalność, niski narzut |
| prod             | JSON, maskowanie, mocniejszy throttling, wydajność |
| simulation\_prod | zachowanie jak prod, ale uruchamiane lokalnie        |

## 2.13 Statystyki loggera

* Liczba wiadomości per poziom i per gałąź
* Liczba odrzuconych / throttlowanych
* Błędy samych sinków
* Raport na żądanie lub okresowy

## 2.14 Awaryjne zamknięcie

* Flush przy normalnym wyjściu
* Próba zapisu przy last-chance handlerze
* Oznaczenie sesji jako `(crashed)`
* Wykrycie nieczystego zamknięcia przy kolejnym starcie

# 3. Roadmapa prac – cykl rozwoju

Budujemy **przyrostowo**. Każda faza kończy się działającą, używalną biblioteką.

### Faza 0 – Przygotowanie (1–2 dni)

* Repo na GitHubie
* Struktura katalogów projektu Ada (GPR + Alire)
* Podstawowy README
* Szablony konfiguracyjne (puste na razie)
* Decyzja co do konwencji nazewnictwa pakietów (`Logger`, `Log`, `Logger.Sinks` itd.)

### Faza 1 – Minimalny rdzeń (v0.1) – „działa i loguje”

**Cel:** najprostszy używalny logger.

Zakres:

* Poziomy: TRACE … CRITICAL (+ alias FATAL)
* Globalny logger + proste nazwane loggery
* Console\_Sink (kolorowy tekst)
* File\_Sink (na razie tylko plain lub json – jeden format)
* Podstawowe API:
  Ada

  ```
  Log.Info ("komunikat");
  Log.Error ("coś poszło nie tak");
  Log.Get ("App.Network").Debug ("...");
  ```
* Prosty kontekst (mapa)
* Thread-safe (podstawowe zabezpieczenie)
* SESSION START / END (clean)

**Efekt:** można już używać w prawdziwym projekcie.

### Faza 2 – Konfiguracja i pliki (v0.2)

* Wczytywanie TOML
* Wiele formatów jednocześnie (json + plain + fmd)
* Struktura katalogów rok/miesiąc/dzień
* `on_start = new_file | append_daily`
* Rotacja po rozmiarze i dacie
* Podstawowa retencja (kasowanie)
* Szablony konfiguracyjne (`dev.toml`, `prod.toml`…)

### Faza 3 – Wygoda i kontrola (v0.3)

* Verbose (globalny / per gałąź / per komunikat)
* Wyciszanie gałęzi + Focus + jednorazowe powiadomienia
* Maskowanie danych wrażliwych
* Wygodne logowanie wyjątków
* Tryby: dev / test / prod / simulation\_prod
* Memory\_Sink + podstawowe API testowe (`Contains`, `Count`, `Clear`)

### Faza 4 – Wydajność i odporność (v0.4)

* Throttling + limiter + podsumowania
* Asynchroniczne sinki (kolejka + worker) – opcjonalnie
* Lepsze flushowanie i obsługa awaryjnego zamknięcia (crashed)
* Wykrywanie nieczystego zamknięcia poprzedniej sesji
* Maksymalna długość wiadomości
* Run ID

### Faza 5 – Rozszerzenia (v0.5)

* Własne poziomy
* Statystyki loggera + raporty
* Archiwizacja do `.tgz`
* Hooki / callbacki
* Sampling
* Dziedziczenie kontekstu / Request ID (podstawowe)

### Faza 6 – Polerowanie i dystrybucja (v1.0)

* Pełna dokumentacja (README + przykłady + „dobrze/źle”)
* Testy jednostkowe i integracyjne
* Alire package
* Przykłady użycia (mały program + testy)
* Opcjonalnie: proste narzędzie do analizy JSONL (lub przykłady DuckDB)

# 4. Proponowany cykl pracy nad kodem

1. **Projekt** → (ten dokument)
2. **Faza 1** – rdzeń (najważniejsze)
3. Używanie we własnym projekcie → zbieranie tarć
4. **Faza 2** – konfiguracja i pliki
5. Kolejne fazy według potrzeb (nie trzeba wszystkiego na raz)
6. Po każdej fazie:
   * aktualizacja README
   * tag wersji
   * krótki changelog

Zasada przewodnia:
**Najpierw ma działać prosto i niezawodnie, potem dokładamy moce.**

# 5. Szkic publicznego API (docelowy wygląd użycia)

Ada

```
-- Najprostsze
Log.Info ("Serwer uruchomiony");
Log.Critical ("Brak konfiguracji – kończę");

-- Gałąź
Log.Get ("App.Network").Warn ("Timeout");

-- Structured
Log.Info ("Request ended",
          ("status" => "200", "ms" => "42"));

-- Wrażliwe dane
Log.Info ("Login", Sensitive => ("token" => Tok));

-- Verbose tylko tu
Log.Debug ("Bufor", Verbose => True);

-- Wyciszanie / Focus
Log.Get ("App.UI").Mute;
Log.Focus ("App.Database");

-- Tryb
Log.Set_Mode (Log.Simulation_Prod);

-- Testy
Log.Clear;
... 
Assert (Log.Contains (Error, "connection refused"));
```

---

# 6. Plan 8 paczek do realizacji

> **Status prac:** Sekcja robocza do odhaczania postępów na gałęziach rozwojowych.
> Każda paczka przechodzi 2 fazy: **(1) projekt i analiza ryzyk → (2) implementacja, testy i poprawki**.

### Stan wyjściowy (już zrealizowane)

- [x] **Faza 0** — Struktura projektu (`chron_ada.gpr`, `alire.toml`, `.adc`, `README.md`, `AUnit`, `SPARK`, `GNATcov`)
- [x] **Część Fazy 1** — Podstawowe poziomy (`Level_Trace` … `Level_Critical`, `Level_Fatal`), czyste filtrowanie/etykiety SPARK (`ChronAda.Levels`), kolorowa konsola + jeden plik `logs/YYYY/MM/DD/chron-*.log` (`ChronAda.IO`), podstawowy zamek `Suspension_Object`, znaczniki `SESSION START` / `SESSION END (clean)`, szkielet testów AUnit

### Paczki do realizacji (kolejność wdrożenia)

- [x] **Paczka 1 — Kontrakt rdzenia, architektura Sink/Formatter i model poziomów**
  - [x] Docelowe publiczne API (relacja `ChronAda.*` vs skrócony alias `Log.*`)
  - [x] Rozdzielenie `ChronAda.IO` na abstrakcje `Sink` i `Formatter`
  - [x] Model poziomów gotowy na przyszłe własne poziomy numeryczne (decyzja: enum vs integer/typ rozszerzalny)
  - [x] Struktura rekordu logu i prosty kontekst klucz → wartość (*structured logging*)
- [x] **Paczka 2 — Gałęzie (hierarchia loggerów) i testy w pamięci**
  - [x] Nazwane loggery z kropkami (`App.Network`), dziedziczenie i nadpisywanie poziomów
  - [x] `Null_Sink` i `Memory_Sink`
  - [x] API testowe (`Contains`, `Count`, `Clear`)
- [ ] **Paczka 3 — Kontrola wyjścia, tryby i diagnostyka deweloperska**
  - [ ] `Verbose` (globalnie / per gałąź / per komunikat) z automatycznymi polami
  - [ ] Wyciszanie gałęzi, `Focus` na moduł i jednorazowe powiadomienie
  - [ ] Wygodne logowanie wyjątków
  - [ ] Tryby pracy: `dev`, `test`, `prod`, `simulation_prod`
- [x] **Paczka 4 — Konfiguracja TOML i szablony**
  - [x] Schemat konfiguracji TOML i loader oparty o `ada_toml`
  - [x] Gotowe szablony (`dev.toml`, `test.toml`, `prod.toml`, `simulation_prod.toml`)
  - [x] Spięcie konfiguracji z poziomami, gałęziami, sinkami, formatami i trybami
- [x] **Paczka 5 — Wiele formatów i zarządzanie plikami**
  - [x] Formaty `plain`, `json` (JSON Lines) i `logfmt` (dowolna kombinacja naraz)
  - [x] Opcja `split_by_level`
  - [x] `on_start = "new_file" | "append_daily"`
  - [x] Rotacja po rozmiarze i/lub dacie + podstawowa retencja (kasowanie starych plików)
- [x] **Paczka 6 — Bezpieczeństwo danych i odporność sesji**
  - [x] Oznaczanie pól wrażliwych (`Sensitive`) i maskowanie
  - [x] `run_id` i maksymalna długość wiadomości
  - [x] Wykrywanie nieczystego zamknięcia poprzedniej sesji
  - [x] Lepsze flushowanie, obsługa `last-chance handlera` i oznaczanie `(crashed)`
- [x] **Paczka 7 — Wydajność i limiter**
  - [x] Twardy limiter (max N wiadomości / okno czasu) + adaptacyjny throttling z podsumowaniami
  - [x] Opcjonalnie: asynchroniczne sinki (kolejka + worker)
- [ ] **Paczka 8 — Rozszerzenia i wydanie v1.0**
  - [ ] Własne poziomy numeryczne (pełna implementacja)
  - [ ] Statystyki loggera + raporty
  - [ ] Archiwizacja do `.tgz`, hooki/callbacki, sampling, dziedziczenie kontekstu / `Request ID`
  - [ ] Pełna dokumentacja, przykłady użycia, pakietyzacja Alire, ew. przykład analizy JSONL (DuckDB)
