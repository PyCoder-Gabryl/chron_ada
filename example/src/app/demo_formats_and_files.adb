--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja demonstracji formatów plain/JSONL/logfmt
--                    oraz rzeczywistego zapisu do logs/ (wraz z *-error.*).
--  ============================================================================
--  PATH:             example/src/app/demo_formats_and_files.adb
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Text_IO;
with ChronAda.IO;
with ChronAda.Sinks;
with Log;

package body Demo_Formats_And_Files is

   procedure Run is
      Opts : ChronAda.Sinks.File_Options;
   begin
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("========== [FILE: example/src/app/demo_formats_and_files.adb] ==========");

      Opts.Formats       := [others => True];
      Opts.Mirror_Errors := True;
      ChronAda.IO.Set_File_Options (Opts);
      Log.Init
        (Log_Dir     => "logs",
         Min_Level   => Log.Level_Info,
         Use_Colors  => True,
         Use_Console => True,
         Use_Memory  => True);

      Log.Info ("Wpis zapisany jednoczesnie do .log, .jsonl i .logfmt",
                [Log.KV ("status", "200"),
                 Log.KV ("duration_ms", "18"),
                 Log.Secret ("token", "tajny-klucz")]);
      Log.Error ("Blad zapisany do glownego dziennika ORAZ do *-error.*",
                 [Log.KV ("code", "E500")]);
   end Run;

end Demo_Formats_And_Files;
