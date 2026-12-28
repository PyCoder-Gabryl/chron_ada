--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Testy jednostkowe AUnit dla Paczki 3: Verbose (src/task),
--                    Mute/Unmute z jednorazowym powiadomieniem, Focus
--                    (Allow_Critical / strict), tryby pracy oraz Log_Exception.
--  ============================================================================
--  PATH:             tests/test_modes_and_control.ads
--  CREATED:          2026-12-28
--  ============================================================================

with AUnit;
with AUnit.Test_Cases;

package Test_Modes_And_Control is

   type Modes_And_Control_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Modes_And_Control_Test) return AUnit.Message_String;

   overriding procedure Register_Tests (T : in out Modes_And_Control_Test);

end Test_Modes_And_Control;
