--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja testu jednostkowego dla sekcji TOML [tail].
--  ============================================================================
--  PATH:             tests/test_tail_config.adb
--  CREATED:          2026-12-30
--  ============================================================================

with Ada.Directories;
with Ada.Text_IO;
with AUnit.Assertions;
with ChronAda.Config;
with ChronAda.Tail_Launcher;

package body Test_Tail_Config is

   use AUnit.Assertions;

   procedure Test_Tail_Toml_Section (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Tail_Toml_Section (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Path : constant String := "obj/test_tail_chronada.toml";
      NL   : constant String := [1 => Character'Val (10)];
      F    : Ada.Text_IO.File_Type;
      Ok   : Boolean := False;
   begin
      Ada.Text_IO.Create (F, Ada.Text_IO.Out_File, Path);
      Ada.Text_IO.Put
        (F,
         "[logger]" & NL
         & "mode = ""test""" & NL
         & "[file]" & NL
         & "log_dir = """"" & NL
         & "[tail]" & NL
         & "auto_open = true" & NL
         & "terminal = ""kitty""" & NL);
      Ada.Text_IO.Close (F);

      ChronAda.Config.Load_File (Path, Ok => Ok);
      Assert (Ok, "TOML z sekcja [tail] powinien sie wczytac");
      Assert (ChronAda.Tail_Launcher.Get_Auto_Open, "auto_open powinno byc True");
      Assert (ChronAda.Tail_Launcher.Get_Terminal = "kitty", "terminal powinien byc kitty");

      if Ada.Directories.Exists (Path) then
         Ada.Directories.Delete_File (Path);
      end if;

      ChronAda.Tail_Launcher.Set_Config (False, "");
   end Test_Tail_Toml_Section;

   overriding function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("ChronAda.Tail_Config_1_1D_Tests");
   end Name;

   overriding procedure Register_Tests (T : in out Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Tail_Toml_Section'Access, "Sekcja TOML [tail] (auto_open, terminal)");
   end Register_Tests;

end Test_Tail_Config;
