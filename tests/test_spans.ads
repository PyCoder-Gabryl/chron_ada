--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Testy jednostkowe AUnit dla spanów RAII (ChronAda.Spans).
--  ============================================================================
--  PATH:             tests/test_spans.ads
--  CREATED:          2026-12-30
--  ============================================================================

with AUnit;
with AUnit.Test_Cases;

package Test_Spans is

   type Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Test_Case) return AUnit.Message_String;

   overriding procedure Register_Tests (T : in out Test_Case);

end Test_Spans;
