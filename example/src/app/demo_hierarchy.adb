--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja demonstracji hierarchii gałęzi i Memory_Sink.
--  ============================================================================
--  PATH:             example/src/app/demo_hierarchy.adb
--  CREATED:          2026-12-28
--  ============================================================================

with Ada.Text_IO;
with Log;

package body Demo_Hierarchy is

   procedure Run is
      Net  : constant Log.Logger_Type := Log.Get ("App.Network");
      Http : constant Log.Logger_Type := Log.Get ("app.network.http");
      Db   : constant Log.Logger_Type := Log.Get ("App.Database");
   begin
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("========== [FILE: example/src/app/demo_hierarchy.adb] ==========");
      Log.Clear;

      Net.Set_Level (Log.Level_Debug);
      Http.Debug ("Nawiazano polaczenie HTTP", [Log.KV ("latency_ms", "12")]);
      Db.Debug ("Ten Debug z App.Database jest odfiltrowany (dziedziczy INFO)");
      Db.Info ("Logowanie uzytkownika", [Log.KV ("user", "adam"), Log.Secret ("token", "sekretny-token")]);

      Net.Reset_Level;
      Http.Debug ("Po Reset_Level ten wpis Debug jest juz odfiltrowany");

      Log.Info
        ("Podsumowanie Memory_Sink",
         [Log.KV ("count", Natural'Image (Log.Count)),
          Log.KV ("is_exposed", Boolean'Image (Log.Contains ("sekretny-token")))]);
   end Run;

end Demo_Hierarchy;
