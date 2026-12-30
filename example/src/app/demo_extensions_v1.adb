--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja demonstracji rozszerzeń Paczki 8.
--  ============================================================================
--  PATH:             example/src/app/demo_extensions_v1.adb
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Text_IO;
with Log;

package body Demo_Extensions_V1 is

   procedure Run is
   begin
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("========== [FILE: example/src/app/demo_extensions_v1.adb] ==========");

      Log.Register_Level (35, "AUDIT");
      Log.Set_Request_Id ("REQ-DEMO-100");
      Log.Set_Sampling (Every_N => 2, Up_To_Level => Log.Level_Debug);

      Log.Emit (Level => 35, Message => "Zdarzenie audytowe z wlasna nazwa poziomu");
      Log.Debug ("Sampled debug 1");
      Log.Debug ("Sampled debug 2");
      Log.Clear_Request_Id;
      Log.Reset_Sampling;

      Ada.Text_IO.Put_Line (Log.Stats_Report);
   end Run;

end Demo_Extensions_V1;
