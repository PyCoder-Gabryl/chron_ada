--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja testów jednostkowych AUnit dla Paczki 4.
--  ============================================================================
--  PATH:             tests/test_config.adb
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Directories;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with AUnit.Assertions;
with ChronAda.Config;
with ChronAda.Config.Defaults;
with Log;

package body Test_Config is

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;
   use type Log.Level_Type;
   use type Log.Mode_Type;

   procedure Write_Temp_File (Path : in String; Content : in String);
   procedure Test_Parse_Helpers (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Missing_And_Corrupt_Fallback (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Templates_And_Overrides (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Hot_Reload_TOML (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Write_Temp_File (Path : in String; Content : in String) is
      F : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File => F, Mode => Ada.Text_IO.Out_File, Name => Path);
      Ada.Text_IO.Put (File => F, Item => Content);
      Ada.Text_IO.Close (File => F);
   end Write_Temp_File;

   procedure Test_Parse_Helpers (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Valid : Boolean        := False;
      Lv    : Log.Level_Type := Log.Level_Info;
      Md    : Log.Mode_Type  := Log.Mode_Dev;
   begin
      Lv := ChronAda.Config.Parse_Level ("debug", Valid);
      Assert (Lv = Log.Level_Debug and then Valid, "Powinien sparsowac 'debug'");

      Lv := ChronAda.Config.Parse_Level ("FATAL", Valid);
      Assert (Lv = Log.Level_Critical and then Valid, "Powinien sparsowac 'FATAL' jako Level_Critical");

      Lv := ChronAda.Config.Parse_Level ("35", Valid);
      Assert (Lv = 35 and then Valid, "Powinien sparsowac poziom liczbowy 35");

      Lv := ChronAda.Config.Parse_Level ("nie_ma", Valid);
      Assert (Lv = ChronAda.Config.Defaults.Default_Min_Level and then not Valid,
              "Nieznany poziom powinien zwrocic Valid => False");

      Md := ChronAda.Config.Parse_Mode ("DEV", Valid);
      Assert (Md = Log.Mode_Dev and then Valid, "Powinien sparsowac 'DEV'");

      Md := ChronAda.Config.Parse_Mode ("simulation_prod", Valid);
      Assert (Md = Log.Mode_Simulation_Prod and then Valid, "Powinien sparsowac 'simulation_prod'");

      Md := ChronAda.Config.Parse_Mode ("unknown", Valid);
      Assert (Md = ChronAda.Config.Defaults.Default_Mode and then not Valid,
              "Nieznany tryb powinien zwrocic Valid => False");
   end Test_Parse_Helpers;

   procedure Test_Missing_And_Corrupt_Fallback (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Bad_Path : constant String := "obj/test_corrupt_chronada.toml";
      Ok       : Boolean         := True;
      Err      : Unbounded_String;
   begin
      ChronAda.Config.Load_File ("obj/nie_istnieje_chronada.toml", Ok => Ok, Error_Message => Err);
      Assert (not Ok, "Brakujacy plik powinien zwrocic Ok => False");
      Assert (Length (Err) > 0, "Komunikat bledu nie powinien byc pusty");
      Assert (Log.Current_Mode = ChronAda.Config.Defaults.Default_Mode,
              "Fallback powinien ustawic Default_Mode");
      Assert (Log.Current_Level = ChronAda.Config.Defaults.Default_Min_Level,
              "Fallback powinien ustawic Default_Min_Level");

      Write_Temp_File (Bad_Path, "[logger" & Character'Val (10) & "min_level = ");
      ChronAda.Config.Load_File (Bad_Path, Ok => Ok, Error_Message => Err);
      Assert (not Ok, "Uszkodzony TOML powinien zwrocic Ok => False");
      Assert (Log.Current_Mode = ChronAda.Config.Defaults.Default_Mode,
              "Uszkodzony TOML powinien wlaczyc domyslne ustawienia");

      if Ada.Directories.Exists (Bad_Path) then
         Ada.Directories.Delete_File (Bad_Path);
      end if;
   end Test_Missing_And_Corrupt_Fallback;

   procedure Test_Templates_And_Overrides (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Custom_Path : constant String := "obj/test_custom_chronada.toml";
      Ok          : Boolean         := False;
      NL          : constant String := [1 => Character'Val (10)];
      Content     : constant String :=
        "[logger]" & NL
        & "mode = ""prod""" & NL
        & "min_level = ""WARN""" & NL
        & "verbose = true" & NL
        & "[console]" & NL
        & "enabled = false" & NL
        & "[memory]" & NL
        & "enabled = true" & NL
        & "max_entries = 123" & NL
        & "[file]" & NL
        & "log_dir = """"" & NL
        & "[branches]" & NL
        & """App.Network"" = { level = ""DEBUG"", verbose = false }" & NL
        & """App.UI"" = { muted = true }" & NL
        & "[focus]" & NL
        & "target = ""App.Network""" & NL
        & "allow_critical = false" & NL;
   begin
      ChronAda.Config.Load_File ("data/configs/templates/dev.toml", Ok => Ok);
      Assert (Ok, "Szablon dev.toml powinien sie poprawnie wczytac");

      ChronAda.Config.Load_File ("data/configs/templates/test.toml", Ok => Ok);
      Assert (Ok, "Szablon test.toml powinien sie poprawnie wczytac");
      Assert (Log.Current_Mode = Log.Mode_Test, "test.toml powinien ustawic Mode_Test");

      ChronAda.Config.Load_File ("data/configs/templates/prod.toml", Ok => Ok);
      Assert (Ok, "Szablon prod.toml powinien sie poprawnie wczytac");

      ChronAda.Config.Load_File ("data/configs/templates/simulation_prod.toml", Ok => Ok);
      Assert (Ok, "Szablon simulation_prod.toml powinien sie poprawnie wczytac");

      Write_Temp_File (Custom_Path, Content);
      ChronAda.Config.Load_File (Custom_Path, Ok => Ok);
      Assert (Ok, "Wlasny plik TOML powinien sie poprawnie wczytac");
      Assert (Log.Current_Mode = Log.Mode_Prod, "Powinien byc tryb prod");
      Assert (Log.Current_Level = Log.Level_Warn, "min_level powinno nadpisac preset mode");
      Assert (Log.Current_Verbose, "verbose powinno byc True");
      Assert (Log.Get ("App.Network").Effective_Level = Log.Level_Debug, "App.Network powinno miec DEBUG");
      Assert (not Log.Get ("App.Network").Effective_Verbose, "App.Network powinno nadpisac verbose=false");
      Assert (Log.Get ("App.UI").Is_Muted, "App.UI powinno byc wyciszone");
      Assert (Log.Is_Focused and then Log.Focus_Target = "App.Network", "Focus powinien byc ustawiony na App.Network");

      if Ada.Directories.Exists (Custom_Path) then
         Ada.Directories.Delete_File (Custom_Path);
      end if;

      Log.Clear_Focus;
      Log.Reset_All_Branch_Levels;
      Log.Set_Mode (Log.Mode_Test);
   end Test_Templates_And_Overrides;

   procedure Test_Hot_Reload_TOML (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Path     : constant String := "obj/test_hot_reload_chronada.toml";
      NL       : constant String := [1 => Character'Val (10)];
      Ok       : Boolean         := False;
      Reloaded : Boolean         := False;
   begin
      Write_Temp_File
        (Path,
         "[logger]" & NL
         & "mode = ""test""" & NL
         & "min_level = ""INFO""" & NL);

      ChronAda.Config.Load_File (Path, Ok => Ok);
      Assert (Ok, "Poczatkowe zaladowanie TOML powinno sie powiesc");
      Assert (ChronAda.Config.Current_Config_Path = Path, "Sciezka powinna byc sledzona");
      Assert (Log.Current_Level = Log.Level_Info, "Poczatkowy poziom to INFO");

      Log.Reload_Config_If_Changed (Reloaded => Reloaded, Ok => Ok);
      Assert (Ok and then not Reloaded, "Bez zmiany pliku Reloaded powinno byc False");

      --  Zmiana rozmiaru/tresci pliku uruchamia hot-reload.
      Write_Temp_File
        (Path,
         "[logger]" & NL
         & "mode = ""test""" & NL
         & "min_level = ""WARN""" & NL
         & "# updated for hot-reload" & NL);

      Log.Reload_Config_If_Changed (Reloaded => Reloaded, Ok => Ok);
      Assert (Ok and then Reloaded, "Po zmianie pliku Reloaded powinno byc True");
      Assert (Log.Current_Level = Log.Level_Warn, "Po hot-reloadzie poziom powinien byc WARN");

      --  Bledna skladnia nie moze nadpisac dzialajacej konfiguracji.
      Write_Temp_File (Path, "[logger" & NL & "min_level = ");
      Log.Reload_Config_If_Changed (Reloaded => Reloaded, Ok => Ok);
      Assert (not Ok and then not Reloaded, "Bledny TOML powinien zwrocic Ok => False");
      Assert (Log.Current_Level = Log.Level_Warn,
              "Poprzednia poprawna konfiguracja (WARN) musi zostac zachowana");

      if Ada.Directories.Exists (Path) then
         Ada.Directories.Delete_File (Path);
      end if;
   end Test_Hot_Reload_TOML;

   overriding function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("ChronAda.Config_TOML_Tests");
   end Name;

   overriding procedure Register_Tests (T : in out Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Parse_Helpers'Access, "Parsowanie poziomow i trybow (case-insensitive)");
      Register_Routine (T, Test_Missing_And_Corrupt_Fallback'Access, "Fallback przy braku i uszkodzeniu TOML");
      Register_Routine (T, Test_Templates_And_Overrides'Access, "Wszystkie szablony TOML i nadpisania galezi/focus");
      Register_Routine (T, Test_Hot_Reload_TOML'Access, "Hot-reload TOML i ochrona przed bledem skladni");
   end Register_Tests;

end Test_Config;
