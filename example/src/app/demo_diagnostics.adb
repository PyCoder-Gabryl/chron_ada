--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja demonstracji Paczki 1.1-C.
--  ============================================================================
--  PATH:             example/src/app/demo_diagnostics.adb
--  CREATED:          2026-12-30
--  ============================================================================

with Ada.Text_IO;
with Log;

package body Demo_Diagnostics is

   procedure Alert_Callback
     (Count     : in Natural;
      Window_Ms : in Positive;
      Min_Level : in Log.Level_Type);

   procedure Alert_Callback
     (Count     : in Natural;
      Window_Ms : in Positive;
      Min_Level : in Log.Level_Type)
   is
      pragma Unreferenced (Window_Ms, Min_Level);
   begin
      Ada.Text_IO.Put_Line ("[ALERT CALLBACK] Wykryto serie bledow! count=" & Natural'Image (Count));
   end Alert_Callback;

   procedure Run is
   begin
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("========== [FILE: example/src/app/demo_diagnostics.adb] ==========");

      Log.Set_Level (Log.Level_Info);
      Log.Set_Flight_Recorder (Capacity => 3, Trigger_Level => Log.Level_Error);
      Log.Set_Hash_Chaining (True);
      Log.Configure_Alert
        (Threshold => 2, Window_Ms => 5_000, Min_Level => Log.Level_Error, Hook => Alert_Callback'Access);

      Log.Debug ("Ukryty DEBUG 1 przed awaria");
      Log.Debug ("Ukryty DEBUG 2 przed awaria");
      Log.Error ("Pierwszy blad (zrzuca Flight Recorder)");
      Log.Error ("Drugi blad (wyzwala Alert_Callback)");

      Log.Set_Flight_Recorder (0);
      Log.Set_Hash_Chaining (False);
      Log.Clear_Alert_Hook;
   end Run;

end Demo_Diagnostics;
