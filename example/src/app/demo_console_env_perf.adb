--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja demonstracji Paczki 1.1-B.
--  ============================================================================
--  PATH:             example/src/app/demo_console_env_perf.adb
--  CREATED:          2026-12-30
--  ============================================================================

with Ada.Text_IO;
with Log;

package body Demo_Console_Env_Perf is

   procedure Run is
   begin
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("========== [FILE: example/src/app/demo_console_env_perf.adb] ==========");

      Log.Set_Color_Mode (Log.Color_Auto);
      Log.Set_Errors_To_Stderr (True);
      Log.Set_Async_Overflow_Policy (Log.Overflow_Drop_Newest);
      Log.Apply_Level_Spec ("info,App.Quiet=error");

      Log.Info ("Kolory auto (isatty) oraz bledy kierowane na stderr");
      Log.Get ("App.Quiet").Warn ("Odfiltrowany przez Apply_Level_Spec");
      Log.Error ("Ten ERROR trafil na stderr (gdy errors_to_stderr=true)");

      Log.Set_Errors_To_Stderr (False);
      Log.Reset_All_Branch_Levels;
   end Run;

end Demo_Console_Env_Perf;
