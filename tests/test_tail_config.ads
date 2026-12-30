--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Test jednostkowy AUnit dla sekcji TOML [tail] i
--                    ChronAda.Tail_Launcher (Paczka 1.1-D).
--  ============================================================================
--  PATH:             tests/test_tail_config.ads
--  CREATED:          2026-12-30
--  ============================================================================

with AUnit;
with AUnit.Test_Cases;

package Test_Tail_Config is

   type Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Test_Case) return AUnit.Message_String;

   overriding procedure Register_Tests (T : in out Test_Case);

end Test_Tail_Config;
