--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja demonstracji spanów RAII i duration_ms.
--  ============================================================================
--  PATH:             example/src/app/demo_spans.adb
--  CREATED:          2026-12-30
--  ============================================================================

with Ada.Text_IO;
with ChronAda.Spans;
with Log;

package body Demo_Spans is

   procedure Run is
      Db : constant Log.Logger_Type := Log.Get ("App.Database");
   begin
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("========== [FILE: example/src/app/demo_spans.adb] ==========");

      declare
         S : ChronAda.Spans.Span_Type :=
           ChronAda.Spans.Start_Span (Db, "query.users", Level => Log.Level_Info, Log_Start => True);
      begin
         delay 0.015;
         ChronAda.Spans.Finish (S, [Log.KV ("rows", "12")]);
      end;

      begin
         declare
            S : ChronAda.Spans.Span_Type :=
              ChronAda.Spans.Start_Span ("external.call", Level => Log.Level_Warn);
            pragma Unreferenced (S);
         begin
            delay 0.005;
            raise Constraint_Error with "timeout";
         end;
      exception
         when Constraint_Error =>
            null;
      end;
   end Run;

end Demo_Spans;
