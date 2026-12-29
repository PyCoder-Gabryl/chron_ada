--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja testów jednostkowych AUnit dla ChronAda.Spans.
--  ============================================================================
--  PATH:             tests/test_spans.adb
--  CREATED:          2026-12-30
--  ============================================================================

with AUnit.Assertions;
with ChronAda.Spans;
with Log;

package body Test_Spans is

   use AUnit.Assertions;

   procedure Test_Auto_Finish_And_Start (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Manual_Finish_No_Duplicate (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Finish_On_Exception (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Auto_Finish_And_Start (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Log.Set_Mode (Log.Mode_Test);
      Log.Clear;

      declare
         S : ChronAda.Spans.Span_Type := ChronAda.Spans.Start_Span ("db.query");
         pragma Unreferenced (S);
      begin
         delay 0.005;
      end;

      Assert (Log.Count = 1, "Domyslnie powinna byc 1 linia (tylko koniec spana)");
      Assert (Log.Contains (Log.Level_Debug, "span=db.query"), "Domyslny poziom spana to DEBUG");
      Assert (Log.Contains ("duration_ms="), "Brak pola duration_ms");

      Log.Clear;
      declare
         Db : constant Log.Logger_Type := Log.Get ("App.Db");
         S  : ChronAda.Spans.Span_Type :=
           ChronAda.Spans.Start_Span (Db, "connect", Level => Log.Level_Info, Log_Start => True);
         pragma Unreferenced (S);
      begin
         null;
      end;

      Assert (Log.Count = 2, "Z Log_Start => True powinny byc 2 linie");
      Assert (Log.Contains (Log.Level_Info, "Span started: connect"), "Brak wpisu startu");
      Assert (Log.Contains (Log.Level_Info, "Span finished: connect"), "Brak wpisu konca");
   end Test_Auto_Finish_And_Start;

   procedure Test_Manual_Finish_No_Duplicate (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Log.Set_Mode (Log.Mode_Test);
      Log.Clear;

      declare
         S : ChronAda.Spans.Span_Type := ChronAda.Spans.Start_Span ("fetch");
      begin
         ChronAda.Spans.Finish (S, [Log.KV ("rows", "42")]);
      end;

      Assert (Log.Count = 1, "Reczne Finish nie moze powodowac duplikatu przy Finalize");
      Assert (Log.Contains ("rows=42"), "Brak dodatkowego pola rows=42");
   end Test_Manual_Finish_No_Duplicate;

   procedure Test_Finish_On_Exception (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Log.Set_Mode (Log.Mode_Test);
      Log.Clear;

      begin
         declare
            S : ChronAda.Spans.Span_Type :=
              ChronAda.Spans.Start_Span ("failing.op", Level => Log.Level_Warn);
            pragma Unreferenced (S);
         begin
            raise Constraint_Error with "boom";
         end;
      exception
         when Constraint_Error =>
            null;
      end;

      Assert (Log.Count = 1, "Wyjatek w bloku nie moze zgubic zamkniecia spana");
      Assert (Log.Contains (Log.Level_Warn, "span=failing.op"), "Brak wpisu WARN dla spana");
      Assert (Log.Contains ("duration_ms="), "Brak duration_ms po wyjatku");
   end Test_Finish_On_Exception;

   overriding function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("ChronAda.Spans_Tests");
   end Name;

   overriding procedure Register_Tests (T : in out Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Auto_Finish_And_Start'Access, "Automatyczne zamkniecie, poziom i Log_Start");
      Register_Routine (T, Test_Manual_Finish_No_Duplicate'Access, "Reczne Finish bez duplikatu w Finalize");
      Register_Routine (T, Test_Finish_On_Exception'Access, "Domkniecie spana przy wyjatku");
   end Register_Tests;

end Test_Spans;
