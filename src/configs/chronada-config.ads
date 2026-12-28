--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Loader konfiguracji TOML dla biblioteki ChronAda oparty
--                    o bibliotekę ada_toml. Działa w trybie fail-safe: w razie
--                    braku lub uszkodzenia pliku bezpiecznie ładuje ustawienia
--                    domyślne z ChronAda.Config.Defaults.
--  ============================================================================
--  PATH:             src/configs/chronada-config.ads
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Strings.Unbounded;

package ChronAda.Config is
   pragma SPARK_Mode (Off);

   --  =========================================================================
   --  FUNKCJE PARSUJĄCE WARTOŚCI TEKSTOWE (CASE-INSENSITIVE)
   --  =========================================================================

   --  Parsuje nazwę poziomu ("TRACE", "DEBUG", "INFO", "WARN", "ERROR",
   --  "CRITICAL", "FATAL") lub liczbę z zakresu 0 .. 100.
   function Parse_Level
     (Text  : in  String;
      Valid : out Boolean) return Level_Type;

   --  Parsuje nazwę trybu ("dev", "test", "prod", "simulation_prod").
   function Parse_Mode
     (Text  : in  String;
      Valid : out Boolean) return Mode_Type;

   --  =========================================================================
   --  ŁADOWANIE KONFIGURACJI I FALLBACK
   --  =========================================================================

   --  Stosuje bezpieczne ustawienia domyślne z ChronAda.Config.Defaults.
   procedure Apply_Defaults (Mode : in Mode_Type := Mode_Dev);

   --  Wczytuje konfigurację z pliku TOML. W razie błędu ustawia Ok => False,
   --  zapisuje komunikat w Error_Message i stosuje bezpieczne ustawienia domyślne.
   procedure Load_File
     (Path          : in  String;
      Ok            : out Boolean;
      Error_Message : out Ada.Strings.Unbounded.Unbounded_String);

   --  Skrócona wersja bez tekstu komunikatu błędu (fail-safe + ostrzeżenie na stderr).
   procedure Load_File
     (Path : in  String;
      Ok   : out Boolean);

   --  Najprostsza wersja fail-safe: w razie problemu wypisuje ostrzeżenie na stderr
   --  i pozostawia bezpieczną konfigurację domyślną.
   procedure Load_File (Path : in String);

end ChronAda.Config;
