--  ============================================================================
--  PROJECT:          ChronAda Logger Tests
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Testy AUnit dla Plain_Formatter, maskowania pól wrażliwych,
--                    rejestracji własnego sinka w ChronAda.IO oraz cyklu życia
--                    File_Sink (tworzenie katalogów, sesja, zapis, sprzątanie).
--  ============================================================================
--  PATH:             tests/test_sinks.adb
--  CREATED:          2026-12-27
--  ============================================================================

with Ada.Calendar;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with AUnit.Assertions;
with ChronAda;
with ChronAda.Formatters;
with ChronAda.IO;
with ChronAda.Records;
with ChronAda.Sinks;
with Log;

package body Test_Sinks is

   use Ada.Strings.Unbounded;

   --  Prosty sink testowy zbierający sformatowane linie w pamięci.
   type Capture_Sink is limited new ChronAda.Sinks.Sink_Interface with record
      Count     : Natural := 0;
      Last_Line : Unbounded_String;
      Formatter : ChronAda.Formatters.Plain_Formatter;
   end record;

   overriding procedure Write
     (Self : in out Capture_Sink;
      Rec  : in     ChronAda.Records.Log_Record);

   overriding procedure Flush (Self : in out Capture_Sink);

   overriding procedure Close (Self : in out Capture_Sink);

   overriding procedure Write
     (Self : in out Capture_Sink;
      Rec  : in     ChronAda.Records.Log_Record) is
   begin
      Self.Count     := Self.Count + 1;
      Self.Last_Line := To_Unbounded_String (Self.Formatter.Format (Rec));
   end Write;

   overriding procedure Flush (Self : in out Capture_Sink) is
      pragma Unreferenced (Self);
   begin
      null;
   end Flush;

   overriding procedure Close (Self : in out Capture_Sink) is
      pragma Unreferenced (Self);
   begin
      null;
   end Close;

   function Contains (Text : in String; Pattern : in String) return Boolean;

   function Contains (Text : in String; Pattern : in String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (Text, Pattern) > 0;
   end Contains;

   procedure Test_Plain_Formatter_And_Masking
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Fmt : ChronAda.Formatters.Plain_Formatter;
      Rec : constant ChronAda.Records.Log_Record :=
        ChronAda.Records.Make_Record
          (Timestamp   => Ada.Calendar.Time_Of (2026, 12, 27, 45000.0),
           Level       => 35,
           Message     => "Login",
           Fields      => [ChronAda.KV ("user", "adam"),
                           ChronAda.Secret ("password", "top-secret")],
           Logger_Name => "App.Auth");
      Line : constant String := Fmt.Format (Rec);
   begin
      AUnit.Assertions.Assert
        (Contains (Line, "[L035 ]"),
         "Formatter powinien wypisac etykiete wlasnego poziomu [L035 ]");
      AUnit.Assertions.Assert
        (Contains (Line, "[App.Auth]"),
         "Formatter powinien dolaczyc nazwe galezi");
      AUnit.Assertions.Assert
        (Contains (Line, "user=adam"),
         "Formatter powinien wypisac zwykle pole KV");
      AUnit.Assertions.Assert
        (Contains (Line, "password=***"),
         "Formatter powinien zamaskowac pole Secret");
      AUnit.Assertions.Assert
        (not Contains (Line, "top-secret"),
         "Wartosc pola Secret nie moze wyciec do tekstu logu");
   end Test_Plain_Formatter_And_Masking;

   procedure Test_Custom_Sink_Dispatch
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Sink : aliased Capture_Sink;
   begin
      Log.Init
        (Log_Dir     => "",
         Min_Level   => Log.Level_Info,
         Use_Colors  => False,
         Use_Console => False);
      ChronAda.IO.Clear_Extra_Sinks;
      ChronAda.IO.Register_Sink (Sink'Unchecked_Access);

      Log.Debug ("Odfiltrowany komunikat");
      AUnit.Assertions.Assert
        (Sink.Count = 0,
         "Sink nie powinien otrzymac wpisu ponizej progu Min_Level");

      Log.Info
        ("Request finished",
         [Log.KV ("status", "200"),
          Log.Secret ("token", "xyz-999")]);

      AUnit.Assertions.Assert
        (Sink.Count = 1,
         "Sink powinien otrzymac dokladnie jeden wpis Info");

      declare
         Line : constant String := To_String (Sink.Last_Line);
      begin
         AUnit.Assertions.Assert
           (Contains (Line, "[INFO ] Request finished | status=200 token=***"),
            "Niepoprawny format linii dostarczonej do sinka: " & Line);
         AUnit.Assertions.Assert
           (not Contains (Line, "xyz-999"),
            "Wartosc tokenu nie moze wyciec przez sink");
      end;

      ChronAda.IO.Clear_Extra_Sinks;
      Log.Shutdown;
   end Test_Custom_Sink_Dispatch;

   procedure Test_File_Sink_Roundtrip
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Tmp_Dir   : constant String := "tests/tmp_chronada_logs";
      Sink      : ChronAda.Sinks.File_Sink;
      Test_Time : constant Ada.Calendar.Time := Ada.Calendar.Time_Of (2026, 12, 27, 43200.0);
      Rec       : constant ChronAda.Records.Log_Record :=
        ChronAda.Records.Make_Record
          (Timestamp => Test_Time,
           Level     => ChronAda.Level_Warn,
           Message   => "Disk space low",
           Fields    => [ChronAda.KV ("free_mb", "128"),
                         ChronAda.Secret ("api_key", "never-log-me")]);
      Content   : Unbounded_String;
      File      : Ada.Text_IO.File_Type;
      Path_Str  : Unbounded_String;
   begin
      if Ada.Directories.Exists (Tmp_Dir) then
         Ada.Directories.Delete_Tree (Tmp_Dir);
      end if;

      Sink.Open (Log_Dir => Tmp_Dir, Stamp => Test_Time);
      AUnit.Assertions.Assert (Sink.Is_Open, "File_Sink powinien byc otwarty");
      Path_Str := To_Unbounded_String (Sink.Current_Path);

      Sink.Write (Rec);
      Sink.Flush;
      Sink.Close;
      AUnit.Assertions.Assert (not Sink.Is_Open, "File_Sink powinien byc zamkniety po Close");

      Ada.Text_IO.Open (File => File, Mode => Ada.Text_IO.In_File, Name => To_String (Path_Str));
      while not Ada.Text_IO.End_Of_File (File) loop
         Append (Content, Ada.Text_IO.Get_Line (File));
         Append (Content, Character'Val (10));
      end loop;
      Ada.Text_IO.Close (File);

      declare
         Text : constant String := To_String (Content);
      begin
         AUnit.Assertions.Assert
           (Contains (Text, "=== SESSION START "),
            "Plik powinien zawierac znacznik SESSION START");
         AUnit.Assertions.Assert
           (Contains (Text, "[WARN ] Disk space low | free_mb=128 api_key=***"),
            "Plik powinien zawierac wpis z zamaskowanym sekretem");
         AUnit.Assertions.Assert
           (not Contains (Text, "never-log-me"),
            "Sekret nie moze trafic do pliku logu");
         AUnit.Assertions.Assert
           (Contains (Text, "=== SESSION END ") and then Contains (Text, "(clean)"),
            "Plik powinien zawierac znacznik SESSION END (clean)");
      end;

      if Ada.Directories.Exists (Tmp_Dir) then
         Ada.Directories.Delete_Tree (Tmp_Dir);
      end if;
   end Test_File_Sink_Roundtrip;

   overriding procedure Register_Tests (T : in out Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Plain_Formatter_And_Masking'Access, "Plain_Formatter i maskowanie Secret");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Custom_Sink_Dispatch'Access, "Rejestracja i wysylka do wlasnego sinka");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_File_Sink_Roundtrip'Access, "Cykl zycia File_Sink i plik sesyjny");
   end Register_Tests;

   overriding function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("ChronAda.Sink_And_Formatter_Tests");
   end Name;

end Test_Sinks;
