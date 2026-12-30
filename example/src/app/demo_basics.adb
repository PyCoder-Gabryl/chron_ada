--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja demonstracji podstawowego API ChronAda.
--  ============================================================================
--  PATH:             example/src/app/demo_basics.adb
--  CREATED:          2026-12-28
--  ============================================================================

with Ada.Text_IO;
with Log;

package body Demo_Basics is

   procedure Run is
      Audit_Level : constant Log.Level_Type := 35;
   begin
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("========== [FILE: example/src/app/demo_basics.adb] ==========");
      Log.Trace ("Ten komunikat jest ponizej progu Info i nie pojawi sie");
      Log.Info ("Serwer uruchomiony", [Log.KV ("host", "localhost"), Log.KV ("port", "8080")]);
      Log.Emit (Level => Audit_Level, Message => "Audyt startowy", Fields => [Log.KV ("mode", "demo")]);
      Log.Warn ("Wysokie zuzycie pamieci", [Log.KV ("percent", "84")]);
      Log.Error ("Nie udalo sie polaczyc z usluga", [Log.KV ("retry", "3")]);
      Log.Fatal ("Symulowany blad krytyczny");
   end Run;

end Demo_Basics;
