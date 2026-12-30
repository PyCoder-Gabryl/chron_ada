--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja demonstracji limitera, deduplikacji i async.
--  ============================================================================
--  PATH:             example/src/app/demo_throttling_and_async.adb
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Text_IO;
with Log;

package body Demo_Throttling_And_Async is

   procedure Run is
   begin
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("========== [FILE: example/src/app/demo_throttling_and_async.adb] ==========");

      Log.Set_Rate_Limit (Max_Per_Window => 3, Window_Ms => 1_000);
      Log.Set_Dedup_Window (Window_Ms => 500);

      Log.Info ("Powtarzalny komunikat");
      Log.Info ("Powtarzalny komunikat");
      Log.Info ("Inny wpis 2");
      Log.Info ("Inny wpis 3");
      Log.Info ("Inny wpis 4 (odrzucony przez rate limit)");
      Log.Critical ("CRITICAL zawsze omija limiter");

      Log.Flush;
      Log.Reset_Limiter;

      Log.Set_Async_Mode (True);
      Log.Info ("Wpis wyslany asynchronicznie przez kolejke i worker");
      Log.Flush;
      Log.Set_Async_Mode (False);
   end Run;

end Demo_Throttling_And_Async;
