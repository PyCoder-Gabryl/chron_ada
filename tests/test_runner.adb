--  ============================================================================
--  PROJECT:          ChronAda Logger Tests
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Uprząż testowa AUnit dla projektu Chron_ada.
--                    Buduje zestaw testów, uruchamia go i ustawia kod wyjścia.
--  ============================================================================
--  PATH:             tests/test_runner.adb
--  CREATED:          2026-12-16
--  ============================================================================

with Ada.Command_Line;
with AUnit;
with AUnit.Reporter.Text;
with AUnit.Run;
with AUnit.Test_Cases;
with AUnit.Test_Suites;
with Test_Config;
with Test_Console_Env_Perf;
with Test_Diagnostics;
with Test_Ergonomics;
with Test_Extensions_V1;
with Test_Formats_And_Rotation;
with Test_Hierarchy;
with Test_Modes_And_Control;
with Test_Pure;
with Test_Safety_And_Sessions;
with Test_Sample;
with Test_Sinks;
with Test_Spans;
with Test_Tail_Config;
with Test_Throttling_And_Async;

procedure Test_Runner is

   use type AUnit.Status;

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

   function Runner is new AUnit.Run.Test_Runner_With_Status (Suite);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite :=
        new AUnit.Test_Suites.Test_Suite;
      Core_TC  : constant AUnit.Test_Cases.Test_Case_Access :=
        new Test_Sample.Test_Case;
      Sinks_TC     : constant AUnit.Test_Cases.Test_Case_Access :=
        new Test_Sinks.Test_Case;
      Hierarchy_TC : constant AUnit.Test_Cases.Test_Case_Access :=
        new Test_Hierarchy.Test_Case;
      Control_TC   : constant AUnit.Test_Cases.Test_Case_Access :=
        new Test_Modes_And_Control.Modes_And_Control_Test;
      Config_TC    : constant AUnit.Test_Cases.Test_Case_Access :=
        new Test_Config.Test_Case;
      Formats_TC   : constant AUnit.Test_Cases.Test_Case_Access :=
        new Test_Formats_And_Rotation.Test_Case;
      Safety_TC    : constant AUnit.Test_Cases.Test_Case_Access :=
        new Test_Safety_And_Sessions.Test_Case;
      Throttle_TC  : constant AUnit.Test_Cases.Test_Case_Access :=
        new Test_Throttling_And_Async.Test_Case;
      Ext_TC       : constant AUnit.Test_Cases.Test_Case_Access :=
        new Test_Extensions_V1.Test_Case;
      Spans_TC     : constant AUnit.Test_Cases.Test_Case_Access :=
        new Test_Spans.Test_Case;
      Pure_TC      : constant AUnit.Test_Cases.Test_Case_Access :=
        new Test_Pure.Test_Case;
      Ergo_TC      : constant AUnit.Test_Cases.Test_Case_Access :=
        new Test_Ergonomics.Test_Case;
      Perf_TC      : constant AUnit.Test_Cases.Test_Case_Access :=
        new Test_Console_Env_Perf.Test_Case;
      Diag_TC      : constant AUnit.Test_Cases.Test_Case_Access :=
        new Test_Diagnostics.Test_Case;
      Tail_TC      : constant AUnit.Test_Cases.Test_Case_Access :=
        new Test_Tail_Config.Test_Case;
   begin
      Ret.Add_Test (Core_TC);
      Ret.Add_Test (Sinks_TC);
      Ret.Add_Test (Hierarchy_TC);
      Ret.Add_Test (Control_TC);
      Ret.Add_Test (Config_TC);
      Ret.Add_Test (Formats_TC);
      Ret.Add_Test (Safety_TC);
      Ret.Add_Test (Throttle_TC);
      Ret.Add_Test (Ext_TC);
      Ret.Add_Test (Spans_TC);
      Ret.Add_Test (Pure_TC);
      Ret.Add_Test (Ergo_TC);
      Ret.Add_Test (Perf_TC);
      Ret.Add_Test (Diag_TC);
      Ret.Add_Test (Tail_TC);
      return Ret;
   end Suite;

   Reporter : AUnit.Reporter.Text.Text_Reporter;
   Status   : AUnit.Status;
begin
   Status := Runner (Reporter);
   if Status = AUnit.Failure then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Test_Runner;
