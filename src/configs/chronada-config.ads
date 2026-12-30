--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Loader konfiguracji TOML dla biblioteki ChronAda oparty
--                    o bibliotekę ada_toml. Działa w trybie fail-safe: w razie
--                    braku lub uszkodzenia pliku bezpiecznie ładuje ustawienia
--                    domyślne z ChronAda.Config.Defaults. Obsługuje także
--                    hot-reload bez restartu (Modification_Time / File_Size).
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

   function Parse_Level
     (Text  : in  String;
      Valid : out Boolean) return Level_Type;

   function Parse_Mode
     (Text  : in  String;
      Valid : out Boolean) return Mode_Type;

   --  Stosuje specyfikacje poziomow w stylu RUST_LOG: "info,App.Net=debug,App.UI=error".
   procedure Apply_Level_Spec (Spec : in String);

   --  Odczytuje zmienna srodowiskowa CHRON_LOG_LEVEL (jesli istnieje i jest niepusta).
   procedure Apply_Env_Level;

   --  =========================================================================
   --  ŁADOWANIE KONFIGURACJI, FALLBACK I HOT-RELOAD
   --  =========================================================================

   procedure Apply_Defaults (Mode : in Mode_Type := Mode_Dev);

   procedure Load_File
     (Path          : in  String;
      Ok            : out Boolean;
      Error_Message : out Ada.Strings.Unbounded.Unbounded_String);

   procedure Load_File
     (Path : in  String;
      Ok   : out Boolean);

   procedure Load_File (Path : in String);

   --  Zwraca ścieżkę ostatnio śledzonego pliku TOML ("" jeśli brak).
   function Current_Config_Path return String;

   --  Sprawdza, czy śledzony plik TOML zmienił się (Modification_Time lub Size).
   --  Przy błędzie składni zachowuje poprzednią działającą konfigurację.
   procedure Reload_If_Changed
     (Reloaded      : out Boolean;
      Ok            : out Boolean;
      Error_Message : out Ada.Strings.Unbounded.Unbounded_String);

   procedure Reload_If_Changed
     (Reloaded : out Boolean;
      Ok       : out Boolean);

end ChronAda.Config;
