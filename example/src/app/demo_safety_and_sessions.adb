--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja demonstracji bezpieczeństwa danych i sesji.
--  ============================================================================
--  PATH:             example/src/app/demo_safety_and_sessions.adb
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Text_IO;
with Log;

package body Demo_Safety_And_Sessions is

   procedure Run is
   begin
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("========== [FILE: example/src/app/demo_safety_and_sessions.adb] ==========");
      Log.Info
        ("Aktywna sesja",
         [Log.KV ("run_id", Log.Current_Run_Id),
          Log.KV ("prev_crash", Boolean'Image (Log.Had_Previous_Crash))]);

      Log.Add_Sensitive_Key ("pesel");
      Log.Info
        ("Automatyczne maskowanie kluczy",
         [Log.KV ("password", "nie-pokazuj"),
          Log.KV ("pesel", "90010112345"),
          Log.KV ("user", "adam")]);
      Log.Flush;
   end Run;

end Demo_Safety_And_Sessions;
