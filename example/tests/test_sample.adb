--  ============================================================================
--  PROJECT:          Chron_ada_Example Tests
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Test integracyjny podprojektu example/ weryfikujący
--                    uruchomienie modułów demonstracyjnych w Mode_Test.
--  ============================================================================
--  PATH:             example/tests/test_sample.adb
--  CREATED:          2026-12-30
--  ============================================================================

with AUnit.Assertions;
with Demo_Basics;
with Demo_Spans;
with Log;

package body Test_Sample is

   procedure Test_Demo_Integration (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Demo_Integration (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Log.Set_Mode (Log.Mode_Test);
      Log.Clear;

      Demo_Basics.Run;
      AUnit.Assertions.Assert (Log.Count >= 5, "Demo_Basics powinno zapisac co najmniej 5 wpisow");
      AUnit.Assertions.Assert (Log.Contains ("Serwer uruchomiony"), "Brak wpisu z Demo_Basics");

      Log.Clear;
      Demo_Spans.Run;
      AUnit.Assertions.Assert (Log.Contains ("duration_ms="), "Demo_Spans powinno zapisac duration_ms");
   end Test_Demo_Integration;

   overriding procedure Register_Tests (T : in out Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Demo_Integration'Access, "Integracja Demo_Basics i Demo_Spans w example/");
   end Register_Tests;

   overriding function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("ChronAda_Example.Integration");
   end Name;

end Test_Sample;
