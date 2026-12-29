--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja testów jednostkowych AUnit dla Paczki 8.
--  ============================================================================
--  PATH:             tests/test_extensions_v1.adb
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Calendar;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Text_IO;
with AUnit.Assertions;
with ChronAda.Archive;
with ChronAda.Config;
with ChronAda.Formatters;
with ChronAda.Records;
with Log;

package body Test_Extensions_V1 is

   use AUnit.Assertions;
   use type Log.Level_Type;

   Hook_Calls : Natural := 0;

   procedure Counting_Hook
     (Level       : in Log.Level_Type;
      Logger_Name : in String;
      Message     : in String);
   procedure Test_Custom_Level_And_Stats (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Sampling_RequestId_Hook (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Archive_Tgz_Verified (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Counting_Hook
     (Level       : in Log.Level_Type;
      Logger_Name : in String;
      Message     : in String)
   is
      pragma Unreferenced (Level, Logger_Name, Message);
   begin
      Hook_Calls := Hook_Calls + 1;
   end Counting_Hook;

   procedure Test_Custom_Level_And_Stats (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Valid : Boolean        := False;
      Lv    : Log.Level_Type := Log.Level_Info;
      Fmt   : ChronAda.Formatters.Json_Formatter;
      PFmt  : ChronAda.Formatters.Plain_Formatter;
      Rec   : constant ChronAda.Records.Log_Record :=
        ChronAda.Records.Make_Record
          (Timestamp => Ada.Calendar.Time_Of (2026, 12, 29, 3_600.0),
           Level     => 35,
           Message   => "Audyt");
   begin
      Log.Reset_Custom_Levels;
      Log.Reset_Stats;
      Log.Register_Level (35, "audit");

      Lv := ChronAda.Config.Parse_Level ("AUDIT", Valid);
      Assert (Valid and then Lv = 35, "Parse_Level powinien rozpoznac wlasny poziom AUDIT");
      Assert (Ada.Strings.Fixed.Index (Fmt.Format (Rec), """level"":""AUDIT""") > 0,
              "Json_Formatter powinien wypisac nazwe AUDIT");
      Assert (Ada.Strings.Fixed.Index (PFmt.Format (Rec), "[AUDIT]") > 0,
              "Plain_Formatter powinien wypisac [AUDIT]");

      Log.Set_Mode (Log.Mode_Test);
      Log.Clear;
      Log.Info ("one");
      Log.Warn ("two");
      Assert (Log.Emitted_Count = 2, "Emitted_Count powinno wynosic 2");
      Assert (Ada.Strings.Fixed.Index (Log.Stats_Report, "emitted_total=") > 0,
              "Stats_Report powinien zawierac emitted_total=");

      Log.Reset_Custom_Levels;
   end Test_Custom_Level_And_Stats;

   procedure Test_Sampling_RequestId_Hook (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Hook_Calls := 0;
      Log.Reset_Stats;
      Log.Reset_Sampling;
      Log.Set_Mode (Log.Mode_Test);
      Log.Clear;

      Log.Set_Hook (Counting_Hook'Access);
      Log.Set_Request_Id ("REQ-42");
      Log.Set_Sampling (Every_N => 3, Up_To_Level => Log.Level_Debug);

      for Idx in 1 .. 6 loop
         Log.Debug ("Sample" & Integer'Image (Idx));
      end loop;
      Log.Info ("Zawsze przechodzi");

      Assert (Log.Dropped_Sampling_Count = 4, "Sampling 1/3 z 6 powinien odrzucic 4 wpisy");
      Assert (Log.Count = 3, "Powinny przejsc 2 Debug + 1 Info");
      Assert (Hook_Calls = 3, "Hook powinien zostac wywolany 3 razy");
      Assert (Log.Contains ("request_id=REQ-42"), "Wpis powinien dziedziczyc request_id");

      Log.Clear_Hook;
      Log.Clear_Request_Id;
      Log.Reset_Sampling;
   end Test_Sampling_RequestId_Hook;

   procedure Test_Archive_Tgz_Verified (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Dir      : constant String            := "obj/test_chronada_archive_tgz";
      Old_Day  : constant String            := Dir & "/archive/2026/12/28";
      Curr_Day : constant String            := Dir & "/archive/2026/12/29";
      Today    : constant Ada.Calendar.Time := Ada.Calendar.Time_Of (2026, 12, 29, 3_600.0);
      F        : Ada.Text_IO.File_Type;
      Count    : Natural := 0;
      Ok       : Boolean := False;
   begin
      if Ada.Directories.Exists (Dir) then
         Ada.Directories.Delete_Tree (Dir);
      end if;

      Ada.Directories.Create_Path (Old_Day);
      Ada.Directories.Create_Path (Curr_Day);

      Ada.Text_IO.Create (F, Ada.Text_IO.Out_File, Old_Day & "/app.log");
      Ada.Text_IO.Put_Line (F, "old log entry");
      Ada.Text_IO.Close (F);

      Ada.Text_IO.Create (F, Ada.Text_IO.Out_File, Curr_Day & "/app.log");
      Ada.Text_IO.Put_Line (F, "today log entry");
      Ada.Text_IO.Close (F);

      ChronAda.Archive.Compress_Archive
        (Log_Dir         => Dir,
         Older_Than_Days => 0,
         Archived_Count  => Count,
         Ok              => Ok,
         Today           => Today);

      Assert (Ok and then Count = 1, "Powinien skompresowac dokladnie 1 stary dzien");
      Assert (Ada.Directories.Exists (Dir & "/backup/2026-12-28.tgz"),
              "Powinno powstac archiwum backup/2026-12-28.tgz");
      Assert (not Ada.Directories.Exists (Old_Day),
              "Zweryfikowany stary katalog powinien zostac usuniety");
      Assert (Ada.Directories.Exists (Curr_Day),
              "Dzisiejszy katalog nie moze zostac usuniety");

      if Ada.Directories.Exists (Dir) then
         Ada.Directories.Delete_Tree (Dir);
      end if;
   end Test_Archive_Tgz_Verified;

   overriding function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("ChronAda.Extensions_V1_Tests");
   end Name;

   overriding procedure Register_Tests (T : in out Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Custom_Level_And_Stats'Access, "Nazwane wlasne poziomy i statystyki");
      Register_Routine (T, Test_Sampling_RequestId_Hook'Access, "Sampling, Request_ID i Hook");
      Register_Routine (T, Test_Archive_Tgz_Verified'Access, "Weryfikowana kompresja .tgz z pominieciem dzisiaj");
   end Register_Tests;

end Test_Extensions_V1;
