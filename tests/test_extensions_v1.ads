--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Testy jednostkowe AUnit dla Paczki 8: nazwane własne
--                    poziomy, statystyki, sampling, Request_ID, hook oraz
--                    weryfikowana kompresja .tgz z pomijaniem dzisiejszego dnia.
--  ============================================================================
--  PATH:             tests/test_extensions_v1.ads
--  CREATED:          2026-12-29
--  ============================================================================

with AUnit;
with AUnit.Test_Cases;

package Test_Extensions_V1 is

   type Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Test_Case) return AUnit.Message_String;

   overriding procedure Register_Tests (T : in out Test_Case);

end Test_Extensions_V1;
