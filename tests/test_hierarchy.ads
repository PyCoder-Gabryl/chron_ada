--  ============================================================================
--  PROJECT:          ChronAda Logger Tests
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Specyfikacja testów AUnit dla hierarchii loggerów
--                    (dziedziczenie, nadpisywanie, case-insensitivity),
--                    Null_Sink oraz ograniczonego bufora FIFO Memory_Sink.
--  ============================================================================
--  PATH:             tests/test_hierarchy.ads
--  CREATED:          2026-12-27
--  ============================================================================

with AUnit;
with AUnit.Test_Cases;

package Test_Hierarchy is

   type Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding procedure Register_Tests (T : in out Test_Case);

   overriding function Name (T : Test_Case) return AUnit.Message_String;

end Test_Hierarchy;
