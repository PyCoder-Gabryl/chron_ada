--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Testy jednostkowe AUnit dla Paczki 1.1-B:
--                    CHRON_LOG_LEVEL / Apply_Level_Spec, limit wartosci pol KV,
--                    parsowanie colors=auto, errors_to_stderr, flush_every_n,
--                    async_overflow oraz batching zapisu do pliku.
--  ============================================================================
--  PATH:             tests/test_console_env_perf.ads
--  CREATED:          2026-12-30
--  ============================================================================

with AUnit;
with AUnit.Test_Cases;

package Test_Console_Env_Perf is

   type Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Test_Case) return AUnit.Message_String;

   overriding procedure Register_Tests (T : in out Test_Case);

end Test_Console_Env_Perf;
