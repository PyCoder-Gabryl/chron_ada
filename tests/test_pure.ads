--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Testy jednostkowe AUnit dla ChronAda.Pure (SPARK L2).
--  ============================================================================
--  PATH:             tests/test_pure.ads
--  CREATED:          2026-12-30
--  ============================================================================

with AUnit;
with AUnit.Test_Cases;

package Test_Pure is

   type Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Test_Case) return AUnit.Message_String;

   overriding procedure Register_Tests (T : in out Test_Case);

end Test_Pure;
