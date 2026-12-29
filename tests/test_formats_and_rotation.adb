--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja testów jednostkowych AUnit dla Paczki 5.
--  ============================================================================
--  PATH:             tests/test_formats_and_rotation.adb
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Calendar;
with Ada.Characters.Latin_1;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with AUnit.Assertions;
with ChronAda.Config;
with ChronAda.Formatters;
with ChronAda.IO;
with ChronAda.Records;
with ChronAda.Sinks;
with Log;

package body Test_Formats_And_Rotation is

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;
   use type ChronAda.Sinks.Start_Mode_Type;

   package Latin_1 renames Ada.Characters.Latin_1;

   function Read_All (Path : in String) return String;
   function Count_Matching_Files (Dir : in String; Pattern : in String) return Natural;
   procedure Test_Json_And_Logfmt_Formatters (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multi_Format_And_Rotation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Toml_File_Options (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Read_All (Path : in String) return String is
      F   : Ada.Text_IO.File_Type;
      Buf : Unbounded_String;
   begin
      Ada.Text_IO.Open (File => F, Mode => Ada.Text_IO.In_File, Name => Path);
      while not Ada.Text_IO.End_Of_File (F) loop
         Append (Buf, Ada.Text_IO.Get_Line (F));
         Append (Buf, Latin_1.LF);
      end loop;
      Ada.Text_IO.Close (F);
      return To_String (Buf);
   end Read_All;

   function Count_Matching_Files (Dir : in String; Pattern : in String) return Natural is
      Search : Ada.Directories.Search_Type;
      Item   : Ada.Directories.Directory_Entry_Type;
      Total  : Natural := 0;
   begin
      if not Ada.Directories.Exists (Dir) then
         return 0;
      end if;

      Ada.Directories.Start_Search (Search, Dir, Pattern);
      while Ada.Directories.More_Entries (Search) loop
         Ada.Directories.Get_Next_Entry (Search, Item);
         Total := Total + 1;
      end loop;
      Ada.Directories.End_Search (Search);
      return Total;
   end Count_Matching_Files;

   procedure Test_Json_And_Logfmt_Formatters (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Stamp : constant Ada.Calendar.Time := Ada.Calendar.Time_Of (2026, 12, 29, 43_200.0);
      Rec   : constant ChronAda.Records.Log_Record :=
        ChronAda.Records.Make_Record
          (Timestamp   => Stamp,
           Level       => Log.Level_Error,
           Logger_Name => "App.Net",
           Message     => "Blad ""polaczenia""" & Latin_1.LF & "linia2",
           Fields      => [Log.KV ("path", "a\b c"), Log.Secret ("token", "tajny")],
           Verbose     => True,
           Task_Name   => "worker",
           Source      => "net.adb:10");
      Json_Fmt   : ChronAda.Formatters.Json_Formatter;
      Logfmt_Fmt : ChronAda.Formatters.Logfmt_Formatter;
      Json_Out   : constant String := Json_Fmt.Format (Rec);
      Logfmt_Out : constant String := Logfmt_Fmt.Format (Rec);
   begin
      Assert (Ada.Strings.Fixed.Index (Json_Out, [1 => Latin_1.LF]) = 0,
              "JSONL nie moze zawierac surowego znaku nowej linii");
      Assert (Ada.Strings.Fixed.Index (Json_Out, "\n") > 0,
              "JSONL powinien escapowac nowa linie jako \n");
      Assert (Ada.Strings.Fixed.Index (Json_Out, "\""polaczenia\""") > 0,
              "JSONL powinien escapowac cudzyslowy");
      Assert (Ada.Strings.Fixed.Index (Json_Out, "a\\b c") > 0,
              "JSONL powinien escapowac backslash");
      Assert (Ada.Strings.Fixed.Index (Json_Out, """token"":""***""") > 0,
              "JSONL powinien maskowac Secret");
      Assert (Ada.Strings.Fixed.Index (Json_Out, "tajny") = 0,
              "Secret nie moze wyciec w JSONL");

      Assert (Ada.Strings.Fixed.Index (Logfmt_Out, "level=ERROR") > 0,
              "logfmt powinien zawierac level=ERROR");
      Assert (Ada.Strings.Fixed.Index (Logfmt_Out, "logger=App.Net") > 0,
              "logfmt powinien zawierac logger=App.Net");
      Assert (Ada.Strings.Fixed.Index (Logfmt_Out, "token=***") > 0,
              "logfmt powinien maskowac Secret");
      Assert (Ada.Strings.Fixed.Index (Logfmt_Out, "tajny") = 0,
              "Secret nie moze wyciec w logfmt");
      Assert (Ada.Strings.Fixed.Index (Logfmt_Out, "path=""a\\b c""") > 0,
              "logfmt powinien cytowac wartosc ze spacja i backslashem");
   end Test_Json_And_Logfmt_Formatters;

   procedure Test_Multi_Format_And_Rotation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Dir   : constant String            := "obj/test_chronada_formats";
      Stamp : constant Ada.Calendar.Time := Ada.Calendar.Time_Of (2026, 12, 29, 3_600.0);
      Day   : constant String            := Dir & "/2026/12/29";
      Sink  : ChronAda.Sinks.File_Sink;
      Opts  : constant ChronAda.Sinks.File_Options :=
        (Formats             => [others => True],
         On_Start            => ChronAda.Sinks.On_Start_Append_Daily,
         Split_By_Level      => False,
         Max_File_Size_Bytes => 120,
         Rotate_Daily        => True,
         Retention_Days      => 0);
      Rec   : constant ChronAda.Records.Log_Record :=
        ChronAda.Records.Make_Record
          (Timestamp   => Stamp,
           Level       => Log.Level_Info,
           Logger_Name => "App.Test",
           Message     => "Wiadomosc testowa wystarczajaco dluga aby wywolac rotacje");
   begin
      if Ada.Directories.Exists (Dir) then
         Ada.Directories.Delete_Tree (Dir);
      end if;

      Sink.Set_Options (Opts);
      Sink.Open (Log_Dir => Dir, Stamp => Stamp);

      for Idx in 1 .. 5 loop
         Sink.Write (Rec);
      end loop;
      Sink.Close;

      Assert (Count_Matching_Files (Day, "*.log") >= 2,
              "Rotacja numerowana powinna utworzyc co najmniej .log i .001.log");
      Assert (Count_Matching_Files (Day, "*.jsonl") >= 2,
              "Wieloformat powinien utworzyc rowniez pliki .jsonl");
      Assert (Count_Matching_Files (Day, "*.logfmt") >= 2,
              "Wieloformat powinien utworzyc rowniez pliki .logfmt");

      declare
         Json_Text : constant String := Read_All (Day & "/chron-2026-12-29.jsonl");
      begin
         Assert (Ada.Strings.Fixed.Index (Json_Text, """event"":""session_start""") > 0,
                 "Plik JSONL powinien miec poprawny rekord JSON session_start");
         Assert (Ada.Strings.Fixed.Index (Json_Text, """event"":""session_end""") > 0,
                 "Plik JSONL powinien miec poprawny rekord JSON session_end");
      end;

      if Ada.Directories.Exists (Dir) then
         Ada.Directories.Delete_Tree (Dir);
      end if;
   end Test_Multi_Format_And_Rotation;

   procedure Test_Toml_File_Options (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Ok   : Boolean := False;
      Opts : ChronAda.Sinks.File_Options;
   begin
      ChronAda.Config.Load_File ("data/configs/templates/prod.toml", Ok => Ok);
      Assert (Ok, "prod.toml powinien sie poprawnie wczytac");
      Opts := ChronAda.IO.Get_File_Options;
      Assert (Opts.Formats (ChronAda.Sinks.Format_Json), "prod.toml powinien wlaczyc json");
      Assert (Opts.On_Start = ChronAda.Sinks.On_Start_Append_Daily,
              "prod.toml powinien ustawic append_daily");
      Assert (Opts.Retention_Days = 30, "prod.toml powinien ustawic retention_days = 30");

      ChronAda.Config.Load_File ("data/configs/templates/simulation_prod.toml", Ok => Ok);
      Assert (Ok, "simulation_prod.toml powinien sie poprawnie wczytac");
      Opts := ChronAda.IO.Get_File_Options;
      Assert (Opts.Formats (ChronAda.Sinks.Format_Json)
              and then Opts.Formats (ChronAda.Sinks.Format_Logfmt),
              "simulation_prod.toml powinien wlaczyc json i logfmt");

      Log.Set_Mode (Log.Mode_Test);
   end Test_Toml_File_Options;

   overriding function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("ChronAda.Formats_And_Rotation_Tests");
   end Name;

   overriding procedure Register_Tests (T : in out Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Json_And_Logfmt_Formatters'Access, "Formatowanie JSONL i logfmt + maskowanie Secret");
      Register_Routine (T, Test_Multi_Format_And_Rotation'Access, "Wieloformat plain/json/logfmt i rotacja .001");
      Register_Routine (T, Test_Toml_File_Options'Access, "Parsowanie sekcji [file] z szablonow TOML");
   end Register_Tests;

end Test_Formats_And_Rotation;
