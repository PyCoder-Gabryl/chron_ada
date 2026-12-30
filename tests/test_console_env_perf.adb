--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja testów jednostkowych AUnit dla Paczki 1.1-B.
--  ============================================================================
--  PATH:             tests/test_console_env_perf.adb
--  CREATED:          2026-12-30
--  ============================================================================

with Ada.Calendar;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with AUnit.Assertions;
with ChronAda.Config;
with ChronAda.IO;
with ChronAda.Records;
with ChronAda.Safety;
with ChronAda.Sinks;
with GNAT.OS_Lib;
with Log;

package body Test_Console_Env_Perf is

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;
   use type Log.Async_Overflow_Policy;
   use type Log.Color_Mode_Type;
   use type GNAT.OS_Lib.File_Descriptor;
   use type Log.Level_Type;

   procedure Test_Env_Level_Spec (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Field_Value_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Toml_1_1B_And_Batch_Flush (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Env_Level_Spec (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Log.Reset_All_Branch_Levels;
      Log.Set_Mode (Log.Mode_Test);
      Log.Apply_Level_Spec ("warn, App.Net = debug, App.UI=error, garbage, =bad");

      Assert (Log.Current_Level = Log.Level_Warn, "Globalny poziom powinien byc WARN");
      Assert (Log.Get ("App.Net").Effective_Level = Log.Level_Debug, "App.Net powinno miec DEBUG");
      Assert (Log.Get ("App.Net.HTTP").Effective_Level = Log.Level_Debug, "Potomek dziedziczy DEBUG");
      Assert (Log.Get ("App.UI").Effective_Level = Log.Level_Error, "App.UI powinno miec ERROR");

      Log.Reset_All_Branch_Levels;
   end Test_Env_Level_Spec;

   procedure Test_Field_Value_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Long_Str : constant String (1 .. 40) := [others => 'x'];
   begin
      Log.Set_Mode (Log.Mode_Test);
      Log.Clear;
      Log.Set_Max_Field_Value_Length (20);

      Log.Info
        ("Field cap test",
         [Log.KV ("payload", Long_Str),
          Log.KV ("exc_info", Long_Str),
          Log.KV_Int ("big_num", 123456789012345)]);

      Assert (Log.Contains ("...[truncated]"), "Dluga wartosc Field_String powinna zostac przycieta");
      Assert (Log.Contains ("exc_info=" & Long_Str), "exc_info nie powinno byc przycinane");
      Assert (Log.Contains ("big_num=123456789012345"), "Field_Integer nie powinno byc przycinane");

      Log.Set_Max_Field_Value_Length (ChronAda.Safety.Default_Max_Field_Value_Length);
   end Test_Field_Value_Limit;

   procedure Test_Toml_1_1B_And_Batch_Flush (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Path : constant String            := "obj/test_1_1b_chronada.toml";
      Dir  : constant String            := "obj/test_1_1b_logs";
      NL   : constant String            := [1 => Character'Val (10)];
      F    : Ada.Text_IO.File_Type;
      Ok   : Boolean                    := False;
      Sink : ChronAda.Sinks.File_Sink;
      Opts : ChronAda.Sinks.File_Options;
      Buf  : Unbounded_String;
   begin
      Ada.Text_IO.Create (F, Ada.Text_IO.Out_File, Path);
      Ada.Text_IO.Put
        (F,
         "[logger]" & NL
         & "mode = ""test""" & NL
         & "[console]" & NL
         & "colors = ""auto""" & NL
         & "errors_to_stderr = true" & NL
         & "[file]" & NL
         & "log_dir = """"" & NL
         & "flush_every_n = 5" & NL
         & "[security]" & NL
         & "max_field_value_length = 64" & NL
         & "[throttling]" & NL
         & "async_overflow = ""block""" & NL
         & "flush_interval_ms = 250" & NL);
      Ada.Text_IO.Close (F);

      ChronAda.Config.Load_File (Path, Ok => Ok);
      Assert (Ok, "Plik TOML 1.1-B powinien sie wczytac");
      Assert (Log.Current_Color_Mode = Log.Color_Auto, "colors = auto powinno ustawic Color_Auto");
      Assert (ChronAda.IO.Get_Errors_To_Stderr, "errors_to_stderr powinno byc True");
      Assert (ChronAda.IO.Get_File_Options.Flush_Every_N = 5, "flush_every_n powinno byc 5");
      Assert (ChronAda.Safety.Get_Max_Field_Value_Length = 64, "max_field_value_length powinno byc 64");
      Assert (ChronAda.IO.Get_Async_Overflow_Policy = Log.Overflow_Block, "async_overflow powinno byc block");
      Assert (ChronAda.IO.Get_Flush_Interval_Ms = 250, "flush_interval_ms powinno byc 250");

      if Ada.Directories.Exists (Path) then
         Ada.Directories.Delete_File (Path);
      end if;

      --  Batching flush_every_n = 5: ERROR wymusza natychmiastowy zapis na dysk.
      if Ada.Directories.Exists (Dir) then
         Ada.Directories.Delete_Tree (Dir);
      end if;
      Opts.File_Prefix   := To_Unbounded_String ("batch");
      Opts.Flush_Every_N := 5;
      Opts.Mirror_Errors := False;
      Sink.Set_Options (Opts);
      Sink.Open (Dir, Ada.Calendar.Time_Of (2026, 12, 30, 3_600.0));
      Sink.Write (ChronAda.Records.Make_Record (Ada.Calendar.Clock, Log.Level_Info, "linia_info_1"));
      Sink.Write (ChronAda.Records.Make_Record (Ada.Calendar.Clock, Log.Level_Error, "linia_error_flush"));

      declare
         Fd  : constant GNAT.OS_Lib.File_Descriptor :=
           GNAT.OS_Lib.Open_Read (Dir & "/batch.log", GNAT.OS_Lib.Binary);
         Raw : String (1 .. 1024);
         Got : Integer := 0;
      begin
         Assert (Fd /= GNAT.OS_Lib.Invalid_FD, "Nie mozna otworzyc batch.log do odczytu");
         Got := GNAT.OS_Lib.Read (Fd, Raw'Address, Raw'Length);
         GNAT.OS_Lib.Close (Fd);
         if Got > 0 then
            Append (Buf, Raw (1 .. Got));
         end if;
      end;
      Sink.Close;

      Assert (Ada.Strings.Fixed.Index (To_String (Buf), "linia_info_1") > 0, "Flush bledu powinien zrzucic info");
      Assert (Ada.Strings.Fixed.Index (To_String (Buf), "linia_error_flush") > 0, "ERROR musi byc od razu na dysku");

      if Ada.Directories.Exists (Dir) then
         Ada.Directories.Delete_Tree (Dir);
      end if;

      Log.Set_Async_Overflow_Policy (Log.Overflow_Drop_Newest);
      Log.Set_Flush_Interval_Ms (0);
      Log.Set_Errors_To_Stderr (False);
      ChronAda.Safety.Set_Max_Field_Value_Length (ChronAda.Safety.Default_Max_Field_Value_Length);
   end Test_Toml_1_1B_And_Batch_Flush;

   overriding function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("ChronAda.Console_Env_Perf_1_1B_Tests");
   end Name;

   overriding procedure Register_Tests (T : in out Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Env_Level_Spec'Access, "CHRON_LOG_LEVEL / Apply_Level_Spec (RUST_LOG-style)");
      Register_Routine (T, Test_Field_Value_Limit'Access, "Limit dlugosci wartosci pol KV (tylko Field_String)");
      Register_Routine (T, Test_Toml_1_1B_And_Batch_Flush'Access, "TOML 1.1-B (auto, stderr, overflow) i batch flush");
   end Register_Tests;

end Test_Console_Env_Perf;
