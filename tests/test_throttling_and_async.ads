--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Testy jednostkowe AUnit dla Paczki 7: twardy rate limiter,
--                    adaptacyjny throttling powtórzeń (deduplikacja),
--                    podsumowania pominięć, tryb asynchroniczny i TOML.
--  ============================================================================
--  PATH:             tests/test_throttling_and_async.ads
--  CREATED:          2026-12-29
--  ============================================================================

with AUnit;
with AUnit.Test_Cases;

package Test_Throttling_And_Async is

   type Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Test_Case) return AUnit.Message_String;

   overriding procedure Register_Tests (T : in out Test_Case);

end Test_Throttling_And_Async;
