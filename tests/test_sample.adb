--  ============================================================================
--  PROJECT:          ChronAda Logger Tests
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja testów jednostkowych AUnit dla ChronAda.
--                    Weryfikuje liczbową hierarchię poziomów (0 .. 100),
--                    etykiety tekstowe, alias Log.* oraz pola kontekstowe.
--  ============================================================================
--  PATH:             tests/test_sample.adb
--  CREATED:          2026-12-16
--  ============================================================================

with AUnit.Assertions;
with ChronAda;
with ChronAda.Levels;
with Log;

package body Test_Sample is

   use type ChronAda.Level_Type;

   procedure Test_Levels_Ordering (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Custom_Audit : constant ChronAda.Level_Type := 35;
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
      AUnit.Assertions.Assert
        (ChronAda.Levels.Should_Log (Custom_Audit, ChronAda.Level_Info)
           and then not ChronAda.Levels.Should_Log (Custom_Audit, ChronAda.Level_Warn),
         "Wlasny poziom 35 powinien lezec miedzy Info (30) i Warn (40)");
      AUnit.Assertions.Assert
        (ChronAda.Levels.Should_Log (100, ChronAda.Level_Critical),
         "Poziom 100 powinien przewyzszac Critical (60)");
   end Test_Levels_Ordering;

   procedure Test_Level_Labels (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      AUnit.Assertions.Assert
        (ChronAda.Levels.To_Label (ChronAda.Level_Trace) = "[TRACE]",
         "Niepoprawna etykieta Trace");
      AUnit.Assertions.Assert
        (ChronAda.Levels.To_Label (ChronAda.Level_Debug) = "[DEBUG]",
         "Niepoprawna etykieta Debug");
      AUnit.Assertions.Assert
        (ChronAda.Levels.To_Label (ChronAda.Level_Info) = "[INFO ]",
         "Niepoprawna etykieta Info");
      AUnit.Assertions.Assert
        (ChronAda.Levels.To_Label (ChronAda.Level_Warn) = "[WARN ]",
         "Niepoprawna etykieta Warn");
      AUnit.Assertions.Assert
        (ChronAda.Levels.To_Label (ChronAda.Level_Error) = "[ERROR]",
         "Niepoprawna etykieta Error");
      AUnit.Assertions.Assert
        (ChronAda.Levels.To_Label (ChronAda.Level_Critical) = "[CRIT ]",
         "Niepoprawna etykieta Critical");
      AUnit.Assertions.Assert
        (ChronAda.Levels.To_Label (0) = "[L000 ]",
         "Niepoprawna etykieta dla poziomu 0");
      AUnit.Assertions.Assert
        (ChronAda.Levels.To_Label (25) = "[L025 ]",
         "Niepoprawna etykieta dla wlasnego poziomu 25");
      AUnit.Assertions.Assert
        (ChronAda.Levels.To_Label (100) = "[L100 ]",
         "Niepoprawna etykieta dla poziomu 100");
   end Test_Level_Labels;

   procedure Test_Log_Alias_And_Session (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      F1 : constant Log.Field_Type := Log.KV ("status", "200");
      F2 : constant Log.Field_Type := Log.Secret ("token", "abc123");
   begin
      AUnit.Assertions.Assert
        (Log.Key_Of (F1) = "status"
           and then Log.Value_Of (F1) = "200"
           and then not Log.Is_Sensitive (F1),
         "Niepoprawne wlasciwosci zwyklego pola KV");
      AUnit.Assertions.Assert
        (Log.Key_Of (F2) = "token"
           and then Log.Value_Of (F2) = "abc123"
           and then Log.Is_Sensitive (F2),
         "Niepoprawne wlasciwosci pola Secret");

      Log.Init
        (Log_Dir    => "",
         Min_Level  => Log.Level_Warn,
         Use_Colors => False);

      AUnit.Assertions.Assert
        (Log.Current_Level = Log.Level_Warn,
         "Niepoprawny prog poczatkowy po Init");

      Log.Set_Level (Log.Level_Fatal);
      AUnit.Assertions.Assert
        (Log.Current_Level = Log.Level_Critical,
         "Alias Level_Fatal powinien ustawiac prog Level_Critical");

      --  Komunikat ponizej progu Critical powinien zostac cicho odfiltrowany.
      Log.Info ("Ten komunikat nie powinien sie pojawic", [F1, F2]);
      Log.Emit (Level => 25, Message => "Wlasny poziom tez odfiltrowany");
      Log.Shutdown;
   end Test_Log_Alias_And_Session;

   procedure Register_Tests (T : in out Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Levels_Ordering'Access, "Filtrowanie i hierarchia poziomow 0..100");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Level_Labels'Access, "Formatowanie etykiet standardowych i wlasnych");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Log_Alias_And_Session'Access, "Alias Log.*, pola KV/Secret i sesja");
   end Register_Tests;

   function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("ChronAda.Core_Tests");
   end Name;

end Test_Sample;
