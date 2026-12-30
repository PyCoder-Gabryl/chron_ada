--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Testy jednostkowe AUnit dla Paczki 1.1-A:
--                    KV_Int/KV_Bool/KV_Float w JSONL, izolowany Request_ID
--                    (Ada.Task_Attributes), With_Fields, Is_Enabled,
--                    Info_Once/Warn_Once oraz Warn_If/Error_If.
--  ============================================================================
--  PATH:             tests/test_ergonomics.ads
--  CREATED:          2026-12-30
--  ============================================================================

with AUnit;
with AUnit.Test_Cases;

package Test_Ergonomics is

   type Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Test_Case) return AUnit.Message_String;

   overriding procedure Register_Tests (T : in out Test_Case);

end Test_Ergonomics;
