--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja testów jednostkowych AUnit dla Paczki 1.1-C.
--  ============================================================================
--  PATH:             tests/test_diagnostics.adb
--  CREATED:          2026-12-30
--  ============================================================================

with Ada.Calendar;
with Ada.Directories;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with AUnit.Assertions;
with ChronAda.Archive;
with ChronAda.Config;
with ChronAda.Diagnostics;
with ChronAda.Records;
with ChronAda.Sinks;
with Log;

package body Test_Diagnostics is

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;
   use type Log.Archive_Format_Type;

   Alert_Calls : Natural := 0;

   procedure On_Test_Alert
     (Count     : in Natural;
      Window_Ms : in Positive;
      Min_Level : in Log.Level_Type);
   procedure Test_Flight_Recorder (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Hash_Chaining_And_Alerts (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Mirror_Levels_And_Quota (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure On_Test_Alert
     (Count     : in Natural;
      Window_Ms : in Positive;
      Min_Level : in Log.Level_Type)
   is
      pragma Unreferenced (Count, Window_Ms, Min_Level);
   begin
      Alert_Calls := Alert_Calls + 1;
   end On_Test_Alert;

   procedure Test_Flight_Recorder (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      ChronAda.Diagnostics.Reset_Flight_Recorder;
      Log.Set_Mode (Log.Mode_Test);
      Log.Set_Level (Log.Level_Info);
      Log.Clear;

      Log.Set_Flight_Recorder (Capacity => 3, Trigger_Level => Log.Level_Error);
      Log.Debug ("fr_dbg_1");
      Log.Debug ("fr_dbg_2");
      Log.Debug ("fr_dbg_3");
      Log.Debug ("fr_dbg_4");

      Assert (Log.Count = 0, "DEBUG nie powinien trafic od razu do Memory_Sink");
      Assert (Log.Flight_Recorder_Count = 3, "Ring buffer powinien trzymac ostatnie 3 wpisy");

      Log.Error ("boom_trigger");
      Assert (not Log.Contains ("fr_dbg_1"), "Najstarszy fr_dbg_1 powinien wypasc z ring buffera");
      Assert (Log.Contains ("fr_dbg_2") and then Log.Contains ("fr_dbg_4"),
              "Ostatnie 3 wpisy DEBUG powinny zostac zrzucone przy ERROR");
      Assert (Log.Contains ("flight_recorder=true"), "Zrzucone wpisy powinny miec flage flight_recorder=true");
      Assert (Log.Flight_Recorder_Count = 0, "Po zrzucie ring buffer powinien byc pusty");

      Log.Set_Flight_Recorder (0);
   end Test_Flight_Recorder;

   procedure Test_Hash_Chaining_And_Alerts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      P1, H1, P2, H2 : ChronAda.Diagnostics.Hash_String;
      T0             : constant Ada.Calendar.Time := Ada.Calendar.Time_Of (2026, 12, 30, 5_000.0);
      Fired          : Boolean := False;
      Hits           : Natural := 0;
   begin
      Log.Reset_Hash_Chain;
      ChronAda.Diagnostics.Compute_Chain_Hashes (Log.Level_Info, "App", "msg1", P1, H1);
      ChronAda.Diagnostics.Compute_Chain_Hashes (Log.Level_Warn, "App", "msg2", P2, H2);

      Assert (P1 = ChronAda.Diagnostics.Genesis_Hash, "Pierwszy prev_hash to Genesis_Hash");
      Assert (P2 = H1, "Drugi prev_hash musi byc rowny pierwszemu entry_hash");
      Assert (ChronAda.Diagnostics.Verify_Hash_Step (P1, Log.Level_Info, "App", "msg1", H1),
              "Niezmodyfikowany wpis musi przejsc weryfikacje SHA-256");
      Assert (not ChronAda.Diagnostics.Verify_Hash_Step (P1, Log.Level_Info, "App", "tampered", H1),
              "Zmodyfikowany wpis musi oblac weryfikacje SHA-256");

      Log.Set_Mode (Log.Mode_Test);
      Log.Clear;
      Log.Set_Hash_Chaining (True);
      Log.Info ("hashed entry");
      Assert (Log.Contains ("prev_hash=") and then Log.Contains ("entry_hash="),
              "Wpis z hash_chaining powinien zawierac prev_hash i entry_hash");
      Log.Set_Hash_Chaining (False);

      Alert_Calls := 0;
      ChronAda.Diagnostics.Reset_Alerts;
      Log.Configure_Alert
        (Threshold => 3, Window_Ms => 1_000, Min_Level => Log.Level_Error, Hook => On_Test_Alert'Access);

      Log.Error ("err1");
      Log.Error ("err2");
      Assert (Alert_Calls = 0, "Alert nie powinien wystapic przed osiagnieciem progu 3");
      Log.Error ("err3");
      Assert (Alert_Calls = 1, "Alert powinien wystapic po 3. bledzie w oknie");

      ChronAda.Diagnostics.Reset_Alerts;
      ChronAda.Diagnostics.Configure_Alert (Threshold => 2, Window_Ms => 500, Min_Level => Log.Level_Error);
      ChronAda.Diagnostics.Evaluate_Alert (Log.Level_Error, T0, Fired, Hits);
      Assert (not Fired, "Pierwszy blad nie wyzwala progu 2");
      ChronAda.Diagnostics.Evaluate_Alert (Log.Level_Error, Ada.Calendar."+" (T0, 1.0), Fired, Hits);
      Assert (not Fired, "Blad po uplywie okna nie powinien laczyc sie ze starym");
      ChronAda.Diagnostics.Reset_Alerts;
   end Test_Hash_Chaining_And_Alerts;

   procedure Test_Mirror_Levels_And_Quota (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Dir      : constant String := "obj/test_1_1c_logs";
      Cfg_Path : constant String := "obj/test_1_1c.toml";
      NL       : constant String := [1 => Character'Val (10)];
      F        : Ada.Text_IO.File_Type;
      Sink     : ChronAda.Sinks.File_Sink;
      Opts     : ChronAda.Sinks.File_Options;
      Deleted  : Natural := 0;
      Ok       : Boolean := False;
   begin
      if Ada.Directories.Exists (Dir) then
         Ada.Directories.Delete_Tree (Dir);
      end if;

      Opts.File_Prefix       := To_Unbounded_String ("app");
      Opts.Formats           := [ChronAda.Sinks.Format_Json => True, others => False];
      Opts.Mirror_Errors     := False;
      Opts.Mirror_Levels (1) := (Active => True, Level => 35, Suffix => To_Unbounded_String ("audit"));
      Sink.Set_Options (Opts);
      Sink.Open (Dir, Ada.Calendar.Time_Of (2026, 12, 30, 3_600.0));
      Sink.Write (ChronAda.Records.Make_Record (Ada.Calendar.Clock, Log.Level_Info, "zwykly"));
      Sink.Write (ChronAda.Records.Make_Record (Ada.Calendar.Clock, 35, "zdarzenie_audyt"));
      Sink.Close;

      Assert (Ada.Directories.Exists (Dir & "/app-audit.jsonl"),
              "mirror_levels powinien utworzyc app-audit.jsonl");

      --  Test Disk Quota (archive/ + backup/, aktywne pliki w Dir nie sa ruszane).
      Ada.Directories.Create_Path (Dir & "/archive");
      Ada.Text_IO.Create (F, Ada.Text_IO.Out_File, Dir & "/archive/old1.log");
      Ada.Text_IO.Put_Line (F, "123456789012345678901234567890");
      Ada.Text_IO.Close (F);
      Ada.Text_IO.Create (F, Ada.Text_IO.Out_File, Dir & "/archive/old2.log");
      Ada.Text_IO.Put_Line (F, "123456789012345678901234567890");
      Ada.Text_IO.Close (F);

      Log.Enforce_Disk_Quota (Dir, Max_Bytes => 35, Deleted_Count => Deleted);
      Assert (Deleted >= 1, "Enforce_Disk_Quota powinien usunac co najmniej 1 plik");
      Assert (Ada.Directories.Exists (Dir & "/app.jsonl"),
              "Enforce_Disk_Quota nie moze ruszac aktywnych plikow w katalogu glownym");

      Ada.Text_IO.Create (F, Ada.Text_IO.Out_File, Cfg_Path);
      Ada.Text_IO.Put
        (F,
         "[logger]" & NL
         & "mode = ""test""" & NL
         & "[file]" & NL
         & "log_dir = """"" & NL
         & "archive_format = ""zst""" & NL
         & "max_total_disk_mb = 250" & NL
         & "[file.mirror_levels]" & NL
         & "audit = 35" & NL
         & "[security]" & NL
         & "hash_chaining = true" & NL
         & "[diagnostics]" & NL
         & "flight_recorder_size = 40" & NL
         & "alert_threshold = 5" & NL
         & "alert_window_ms = 5000" & NL);
      Ada.Text_IO.Close (F);

      ChronAda.Config.Load_File (Cfg_Path, Ok => Ok);
      Assert (Ok, "TOML 1.1-C powinien sie poprawnie wczytac");
      Assert (Log.Current_Archive_Format = Log.Archive_Zst, "archive_format powinien byc zst");
      Assert (ChronAda.Archive.Get_Max_Disk_Mb = 250, "max_total_disk_mb powinno byc 250");
      Assert (Log.Is_Hash_Chaining_Enabled, "hash_chaining powinno byc True");
      Assert (ChronAda.Diagnostics.Flight_Recorder_Capacity = 40, "flight_recorder_size powinno byc 40");

      if Ada.Directories.Exists (Cfg_Path) then
         Ada.Directories.Delete_File (Cfg_Path);
      end if;
      if Ada.Directories.Exists (Dir) then
         Ada.Directories.Delete_Tree (Dir);
      end if;

      Log.Set_Archive_Format (Log.Archive_Tgz);
      Log.Set_Hash_Chaining (False);
      Log.Set_Flight_Recorder (0);
      ChronAda.Diagnostics.Reset_Alerts;
   end Test_Mirror_Levels_And_Quota;

   overriding function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("ChronAda.Diagnostics_1_1C_Tests");
   end Name;

   overriding procedure Register_Tests (T : in out Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Flight_Recorder'Access, "Flight Recorder (ring buffer -> zrzut przy ERROR)");
      Register_Routine (T, Test_Hash_Chaining_And_Alerts'Access, "Hash chaining SHA-256 i progi alertowania");
      Register_Routine (T, Test_Mirror_Levels_And_Quota'Access, "mirror_levels, Disk Quota i TOML 1.1-C");
   end Register_Tests;

end Test_Diagnostics;
