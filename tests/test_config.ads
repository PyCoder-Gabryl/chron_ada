--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Testy jednostkowe AUnit dla Paczki 4: parser TOML,
--                    fallback do ChronAda.Config.Defaults oraz wszystkie 4
--                    szablony konfiguracyjne (dev, test, prod, simulation_prod).
--  ============================================================================
--  PATH:             tests/test_config.ads
--  CREATED:          2026-12-29
--  ============================================================================

with AUnit;
with AUnit.Test_Cases;

package Test_Config is

   type Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Test_Case) return AUnit.Message_String;

   overriding procedure Register_Tests (T : in out Test_Case);

end Test_Config;
