--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja testów jednostkowych AUnit dla Paczki 6.
--  ============================================================================
--  PATH:             tests/test_safety_and_sessions.adb
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with AUnit.Assertions;
with ChronAda.Config;
with ChronAda.Safety;
with Log;

package body Test_Safety_And_Sessions is

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;

   procedure Test_UTF8_Truncation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Auto_Masking_And_Toml (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Run_Id_And_Crash_Detection (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_UTF8_Truncation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Short  : constant String := "krotki";
      Pol    : constant String := "12345" & Character'Val (196) & Character'Val (133) & "xyz";
      Result : constant String := ChronAda.Safety.Truncate_UTF8_Safe (Pol, 20);
   begin
      Assert (ChronAda.Safety.Truncate_UTF8_Safe (Short, 0) = Short,
              "Max_Length = 0 nie powinno przycinac");
      Assert (Result = Pol, "Tekst krotszy od limitu powinien pozostac bez zmian");

      declare
         Cut : constant String := ChronAda.Safety.Truncate_UTF8_Safe ("abcdefghijklmnopqrst", 18);
      begin
         Assert (Cut'Length <= 18, "Przyciety tekst nie moze przekraczac Max_Length");
         Assert (Ada.Strings.Fixed.Index (Cut, ChronAda.Safety.Truncated_Suffix) > 0,
                 "Przyciety tekst powinien zawierac sufiks ...[truncated]");
      end;

      declare
         --  Na pozycji 6 znajduje się 2-bajtowy znak 'ą' (196, 133); cięcie nie może go przeciąć.
         Cut_U : constant String := ChronAda.Safety.Truncate_UTF8_Safe (Pol, 6);
      begin
         Assert (Cut_U = "12345", "Nie wolno przecinac wielobajtowego znaku UTF-8 w polowie");
      end;
   end Test_UTF8_Truncation;

   procedure Test_Auto_Masking_And_Toml (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Path : constant String := "obj/test_security_chronada.toml";
      NL   : constant String := [1 => Character'Val (10)];
      F    : Ada.Text_IO.File_Type;
      Ok   : Boolean := False;
   begin
      Log.Init (Log_Dir => "", Min_Level => Log.Level_Trace, Use_Colors => False,
                Use_Console => False, Use_Memory => True);
      Log.Clear;

      Log.Info ("Auth", [Log.KV ("password", "SuperTajne123"), Log.KV ("user", "adam")]);
      Assert (Log.Contains ("password=***"), "Domyslny klucz password powinien byc zamaskowany");
      Assert (not Log.Contains ("SuperTajne123"), "Haslo nie moze trafic do Memory_Sink");
      Assert (Log.Contains ("user=adam"), "Zwykly klucz user nie powinien byc maskowany");

      Ada.Text_IO.Create (File => F, Mode => Ada.Text_IO.Out_File, Name => Path);
      Ada.Text_IO.Put
        (File => F,
         Item => "[logger]" & NL
                 & "mode = ""test""" & NL
                 & "[security]" & NL
                 & "auto_mask_keys = true" & NL
                 & "max_message_length = 25" & NL
                 & "sensitive_keys = [""pesel""]" & NL);
      Ada.Text_IO.Close (F);

      ChronAda.Config.Load_File (Path, Ok => Ok);
      Assert (Ok, "Plik TOML z sekcja [security] powinien sie wczytac");
      Log.Clear;

      Log.Info ("To jest bardzo dluga wiadomosc do przyciecia", [Log.KV ("pesel", "90010112345")]);
      Assert (Log.Contains ("pesel=***"), "Wlasny klucz 'pesel' z TOML powinien byc zamaskowany");
      Assert (not Log.Contains ("90010112345"), "Wartosc pesel nie moze wyciec");
      Assert (Log.Contains ("...[truncated]"), "Wiadomosc powinna zostac przycieta");

      if Ada.Directories.Exists (Path) then
         Ada.Directories.Delete_File (Path);
      end if;

      ChronAda.Safety.Reset_Sensitive_Keys;
      ChronAda.Safety.Set_Max_Message_Length (ChronAda.Safety.Default_Max_Message_Length);
   end Test_Auto_Masking_And_Toml;

   procedure Test_Run_Id_And_Crash_Detection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Dir   : constant String := "obj/test_chronada_crash";
      Lock  : constant String := Dir & "/.session_lock";
      Id_1  : Unbounded_String;
      Id_2  : Unbounded_String;
      F     : Ada.Text_IO.File_Type;
   begin
      if Ada.Directories.Exists (Dir) then
         Ada.Directories.Delete_Tree (Dir);
      end if;

      Log.Init (Log_Dir => Dir, Min_Level => Log.Level_Info, Use_Colors => False,
                Use_Console => False, Use_Memory => True);
      Log.Clear;
      Id_1 := To_Unbounded_String (Log.Current_Run_Id);
      Assert (Length (Id_1) > 10, "run_id powinno byc niepuste");
      Assert (not Log.Had_Previous_Crash, "Pierwsza sesja nie powinna zglaszac crasha");
      Assert (Ada.Directories.Exists (Lock), "Aktywna sesja powinna miec plik .session_lock");

      Log.Shutdown;
      Assert (not Ada.Directories.Exists (Lock), "Czyste Shutdown powinno usunac .session_lock");

      --  Symulacja nieczystego zamknięcia poprzedniej sesji.
      Ada.Text_IO.Create (File => F, Mode => Ada.Text_IO.Out_File, Name => Lock);
      Ada.Text_IO.Put_Line (File => F, Item => "run_id=STARY-RUN-001");
      Ada.Text_IO.Close (F);

      Log.Init (Log_Dir => Dir, Min_Level => Log.Level_Info, Use_Colors => False,
                Use_Console => False, Use_Memory => True);
      Id_2 := To_Unbounded_String (Log.Current_Run_Id);
      Assert (To_String (Id_1) /= To_String (Id_2), "Kolejne sesje musza miec rozne run_id");
      Assert (Log.Had_Previous_Crash, "Powinno wykryc poprzednie nieczyste zamkniecie");
      Assert (Log.Contains ("STARY-RUN-001"), "Ostrzezenie powinno zawierac poprzednie run_id");

      Log.Crash_Shutdown ("Simulated panic");
      Assert (not Ada.Directories.Exists (Lock), "Crash_Shutdown powinien zamknac lock");

      if Ada.Directories.Exists (Dir) then
         Ada.Directories.Delete_Tree (Dir);
      end if;
   end Test_Run_Id_And_Crash_Detection;

   overriding function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("ChronAda.Safety_And_Sessions_Tests");
   end Name;

   overriding procedure Register_Tests (T : in out Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_UTF8_Truncation'Access, "Bezpieczne przycinanie UTF-8 i limit 0");
      Register_Routine (T, Test_Auto_Masking_And_Toml'Access, "Auto-maskowanie kluczy domyslnych i z TOML");
      Register_Routine (T, Test_Run_Id_And_Crash_Detection'Access, "run_id, wykrywanie crasha i Crash_Shutdown");
   end Register_Tests;

end Test_Safety_And_Sessions;
