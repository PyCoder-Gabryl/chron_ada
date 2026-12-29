--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja demonstracji formatów JSON Lines i logfmt.
--  ============================================================================
--  PATH:             examples/app/demo_formats_and_files.adb
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Text_IO;
with ChronAda.Formatters;
with ChronAda.Records;
with Ada.Calendar;
with Log;

package body Demo_Formats_And_Files is

   procedure Run is
      Json_Fmt   : ChronAda.Formatters.Json_Formatter;
      Logfmt_Fmt : ChronAda.Formatters.Logfmt_Formatter;
      Rec        : constant ChronAda.Records.Log_Record :=
        ChronAda.Records.Make_Record
          (Timestamp   => Ada.Calendar.Clock,
           Level       => Log.Level_Info,
           Logger_Name => "App.API",
           Message     => "Obsluzono zadanie HTTP",
           Fields      => [Log.KV ("status", "200"),
                           Log.KV ("duration_ms", "18"),
                           Log.Secret ("token", "tajny-klucz")],
           Verbose     => True,
           Task_Name   => "http_worker",
           Source      => "demo_formats_and_files.adb:28");
   begin
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("========== [FILE: examples/app/demo_formats_and_files.adb] ==========");
      Ada.Text_IO.Put_Line ("JSONL : " & Json_Fmt.Format (Rec));
      Ada.Text_IO.Put_Line ("LOGFMT: " & Logfmt_Fmt.Format (Rec));
   end Run;

end Demo_Formats_And_Files;
