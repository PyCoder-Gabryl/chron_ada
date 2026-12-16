--  ============================================================================
--  PROJECT:          ChronAda Logger Tests
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja testów jednostkowych AUnit dla ChronAda.
--                    Weryfikuje hierarchię poziomów, etykiety tekstowe
--                    oraz podstawową sesję konsolową loggera.
--  ============================================================================
--  PATH:             tests/test_sample.adb
--  CREATED:          2026-12-16
--  ============================================================================

with AUnit.Assertions;
with ChronAda;
with ChronAda.Levels;

package body Test_Sample is

   use type ChronAda.Level_Type;

   procedure Test_Levels_Ordering (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      AUnit.Assertions.Assert
        (ChronAda.Levels.Should_Log (ChronAda.Level_Error, ChronAda.Level_Info),
         "Poziom Error powinien przejsc przy progu Info");
      AUnit.Assertions.Assert
        (not ChronAda.Levels.Should_Log (ChronAda.Level_Debug, ChronAda.Level_Info),
         "Poziom Debug nie powinien przejsc przy progu Info");
      AUnit.Assertions.Assert
        (ChronAda.Levels.Should_Log (ChronAda.Level_Fatal, ChronAda.Level_Critical),
         "Alias Level_Fatal musi spelniac prog Level_Critical");
   end Test_Levels_Ordering;

   procedure Test_Level_Labels (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      AUnit.Assertions.Assert
        (ChronAda.Levels.To_Label (ChronAda.Level_Trace) = "[TRACE]",
         "Niepoprawna etykieta Trace");
      AUnit.Assertions.Assert
        (ChronAda.Levels.To_Label (ChronAda.Level_Info) = "[INFO ]",
         "Niepoprawna etykieta Info");
      AUnit.Assertions.Assert
        (ChronAda.Levels.To_Label (ChronAda.Level_Critical) = "[CRIT ]",
         "Niepoprawna etykieta Critical");
   end Test_Level_Labels;

   procedure Test_Console_Session (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      ChronAda.Init
        (Log_Dir    => "",
         Min_Level  => ChronAda.Level_Warn,
         Use_Colors => False);

      AUnit.Assertions.Assert
        (ChronAda.Current_Level = ChronAda.Level_Warn,
         "Niepoprawny prog poczatkowy po Init");

      ChronAda.Set_Level (ChronAda.Level_Fatal);
      AUnit.Assertions.Assert
        (ChronAda.Current_Level = ChronAda.Level_Critical,
         "Alias Level_Fatal powinien ustawiac prog Level_Critical");

      --  Komunikat ponizej progu Critical powinien zostac cicho odfiltrowany.
      ChronAda.Info ("Ten komunikat nie powinien sie pojawic");
      ChronAda.Shutdown;
   end Test_Console_Session;

   procedure Register_Tests (T : in out Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Levels_Ordering'Access, "Filtrowanie i hierarchia poziomow");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Level_Labels'Access, "Formatowanie etykiet poziomow");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Console_Session'Access, "Inicjalizacja sesji i zmiana progu");
   end Register_Tests;

   function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("ChronAda.Core_Tests");
   end Name;

end Test_Sample;
