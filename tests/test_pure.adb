--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja testów jednostkowych AUnit dla ChronAda.Pure.
--  ============================================================================
--  PATH:             tests/test_pure.adb
--  CREATED:          2026-12-30
--  ============================================================================

with AUnit.Assertions;
with ChronAda.Pure;
with Log;

package body Test_Pure is

   use AUnit.Assertions;
   use type Log.Level_Type;

   procedure Test_Clamp_Level (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Should_Emit_Basic (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Safe_UTF8_Cut (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Clamp_Level (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (ChronAda.Pure.Clamp_Level (-10) = 0, "Ujemna wartosc powinna zostac ograniczona do 0");
      Assert (ChronAda.Pure.Clamp_Level (35) = 35, "Wartosc 35 powinna pozostac bez zmian");
      Assert (ChronAda.Pure.Clamp_Level (999) = 100, "Wartosc > 100 powinna zostac ograniczona do 100");
   end Test_Clamp_Level;

   procedure Test_Should_Emit_Basic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert
        (not ChronAda.Pure.Should_Emit_Basic
           (Focused => True, In_Focus_Subtree => False, Allow_Critical => False,
            Muted => False, Level => Log.Level_Critical, Min_Level => Log.Level_Trace),
         "Strict Focus powinien tlumic CRITICAL poza poddrzewem");
      Assert
        (ChronAda.Pure.Should_Emit_Basic
           (Focused => True, In_Focus_Subtree => False, Allow_Critical => True,
            Muted => False, Level => Log.Level_Critical, Min_Level => Log.Level_Info),
         "Focus z Allow_Critical powinien przepuszczac CRITICAL");
      Assert
        (not ChronAda.Pure.Should_Emit_Basic
           (Focused => False, In_Focus_Subtree => True, Allow_Critical => True,
            Muted => True, Level => Log.Level_Critical, Min_Level => Log.Level_Trace),
         "Mute powinien blokowac wpis");
   end Test_Should_Emit_Basic;

   procedure Test_Safe_UTF8_Cut (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Pol : constant String (5 .. 10) := "ab" & Character'Val (196) & Character'Val (133) & "cd";
   begin
      --  Dziala rowniez dla wycinka/tablicy z dolnym indeksem != 1.
      Assert (ChronAda.Pure.Safe_UTF8_Cut (Pol, 7) = 6,
              "Ciecie na pierwszym bajcie 'a' powinno cofnac sie przed 'a'");
      Assert (ChronAda.Pure.Safe_UTF8_Cut (Pol, 8) = 8,
              "Ciecie po pelnym znaku 'a' nie powinno sie cofac");
   end Test_Safe_UTF8_Cut;

   overriding function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("ChronAda.Pure_SPARK_Tests");
   end Name;

   overriding procedure Register_Tests (T : in out Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Clamp_Level'Access, "Clamp_Level (0..100)");
      Register_Routine (T, Test_Should_Emit_Basic'Access, "Formalna regula Should_Emit_Basic");
      Register_Routine (T, Test_Safe_UTF8_Cut'Access, "Safe_UTF8_Cut dla dowolnego Text'First");
   end Register_Tests;

end Test_Pure;
