--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Testy jednostkowe AUnit dla Paczki 5: Json_Formatter,
--                    Logfmt_Formatter, wieloformatowy File_Sink, split_by_level
--                    oraz rotacja numerowana .001 po rozmiarze.
--  ============================================================================
--  PATH:             tests/test_formats_and_rotation.ads
--  CREATED:          2026-12-29
--  ============================================================================

with AUnit;
with AUnit.Test_Cases;

package Test_Formats_And_Rotation is

   type Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Test_Case) return AUnit.Message_String;

   overriding procedure Register_Tests (T : in out Test_Case);

end Test_Formats_And_Rotation;
