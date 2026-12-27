--  ============================================================================
--  PROJECT:          ChronAda Logger Tests
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Specyfikacja testów AUnit dla warstwy formatterów,
--                    sinków (Console/File/custom) oraz dyspozytora ChronAda.IO.
--  ============================================================================
--  PATH:             tests/test_sinks.ads
--  CREATED:          2026-12-27
--  ============================================================================

with AUnit;
with AUnit.Test_Cases;

package Test_Sinks is

   type Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding procedure Register_Tests (T : in out Test_Case);

   overriding function Name (T : Test_Case) return AUnit.Message_String;

end Test_Sinks;
