--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Testy jednostkowe AUnit dla Paczki 6: UTF-8 safe truncation,
--                    automatyczne maskowanie kluczy wrażliwych (+ własne z TOML),
--                    run_id, wykrywanie nieczystego zamknięcia oraz Crash_Shutdown.
--  ============================================================================
--  PATH:             tests/test_safety_and_sessions.ads
--  CREATED:          2026-12-29
--  ============================================================================

with AUnit;
with AUnit.Test_Cases;

package Test_Safety_And_Sessions is

   type Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Test_Case) return AUnit.Message_String;

   overriding procedure Register_Tests (T : in out Test_Case);

end Test_Safety_And_Sessions;
