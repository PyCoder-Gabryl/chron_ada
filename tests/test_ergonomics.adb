--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja testów jednostkowych AUnit dla Paczki 1.1-A.
--  ============================================================================
--  PATH:             tests/test_ergonomics.adb
--  CREATED:          2026-12-30
--  ============================================================================

with Ada.Calendar;
with Ada.Strings.Fixed;
with AUnit.Assertions;
with ChronAda.Formatters;
with ChronAda.Records;
with Log;

package body Test_Ergonomics is

   use AUnit.Assertions;
   use type Log.Field_Kind_Type;

   procedure Test_Typed_Fields_Json (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Task_Local_Request_Id (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_With_Fields_Once_And_If (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Typed_Fields_Json (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      F_Int   : constant Log.Field_Type := Log.KV_Int ("status", 200);
      F_Neg   : constant Log.Field_Type := Log.KV_Int ("delta", -5);
      F_Bool  : constant Log.Field_Type := Log.KV_Bool ("ok", True);
      F_Float : constant Log.Field_Type := Log.KV_Float ("ms", 12.5);
      Rec     : constant ChronAda.Records.Log_Record :=
        ChronAda.Records.Make_Record
          (Timestamp => Ada.Calendar.Time_Of (2026, 12, 30, 3_600.0),
           Level     => Log.Level_Info,
           Message   => "Typed",
           Fields    => [F_Int, F_Neg, F_Bool, F_Float, Log.KV ("tag", "api")]);
      Json_Fmt : ChronAda.Formatters.Json_Formatter;
      Out_Json : constant String := Json_Fmt.Format (Rec);
   begin
      Assert (Log.Kind_Of (F_Int) = Log.Field_Integer, "KV_Int powinien miec Field_Integer");
      Assert (Log.Kind_Of (F_Bool) = Log.Field_Boolean, "KV_Bool powinien miec Field_Boolean");
      Assert (Log.Kind_Of (F_Float) = Log.Field_Float, "KV_Float powinien miec Field_Float");

      Assert (Ada.Strings.Fixed.Index (Out_Json, """status"":200") > 0,
              "status w JSONL powinien byc liczba bez cudzyslowow");
      Assert (Ada.Strings.Fixed.Index (Out_Json, """delta"":-5") > 0,
              "delta w JSONL powinna byc ujemna liczba");
      Assert (Ada.Strings.Fixed.Index (Out_Json, """ok"":true") > 0,
              "ok w JSONL powinien byc booleanem true");
      Assert (Ada.Strings.Fixed.Index (Out_Json, """ms"":12.5") > 0,
              "ms w JSONL powinien byc liczba zmiennoprzecinkowa");
      Assert (Ada.Strings.Fixed.Index (Out_Json, """tag"":""api""") > 0,
              "tag w JSONL powinien pozostac stringiem");
   end Test_Typed_Fields_Json;

   procedure Test_Task_Local_Request_Id (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Worker_Saw : Boolean := False;

      task type Worker_Task is
         entry Run (Done : out Boolean);
      end Worker_Task;

      task body Worker_Task is
      begin
         accept Run (Done : out Boolean) do
            Log.Set_Request_Id ("WORKER-99");
            Log.Info ("Wpis z workera");
            Done := Log.Current_Request_Id = "WORKER-99";
            Log.Clear_Request_Id;
         end Run;
      end Worker_Task;

      W : Worker_Task;
   begin
      Log.Set_Mode (Log.Mode_Test);
      Log.Clear;
      Log.Set_Request_Id ("MAIN-01");

      W.Run (Worker_Saw);

      Assert (Worker_Saw, "Worker powinien widziec wlasny Request_ID");
      Assert (Log.Current_Request_Id = "MAIN-01",
              "Watek glowny musi zachowac swoj izolowany Request_ID");
      Assert (Log.Contains ("request_id=WORKER-99"), "Wpis workera powinien miec WORKER-99");
      Log.Info ("Wpis z main");
      Assert (Log.Contains ("request_id=MAIN-01"), "Wpis main powinien miec MAIN-01");
      Log.Clear_Request_Id;
   end Test_Task_Local_Request_Id;

   procedure Test_With_Fields_Once_And_If (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Net  : constant Log.Logger_Type := Log.Get ("App.Ergo");
      Conn : constant Log.Logger_Type :=
        Net.With_Fields ([Log.KV ("peer", "10.0.0.5"), Log.KV_Int ("conn", 7)]);
      Sub  : constant Log.Logger_Type :=
        Conn.With_Fields ([Log.KV_Bool ("tls", True)]);
   begin
      Log.Reset_All_Branch_Levels;
      Log.Reset_Once;
      Log.Set_Mode (Log.Mode_Test);
      Log.Set_Level (Log.Level_Info);
      Log.Clear;

      Assert (not Log.Is_Enabled (Log.Level_Debug), "DEBUG powinien byc wylaczony przy progu INFO");
      Assert (Conn.Is_Enabled (Log.Level_Warn), "WARN powinien byc wlaczony przy progu INFO");

      Sub.Info ("Polaczenie");
      Assert (Log.Contains ("peer=10.0.0.5"), "Brak przyklejonego pola peer");
      Assert (Log.Contains ("conn=7"), "Brak przyklejonego pola conn");
      Assert (Log.Contains ("tls=true"), "Brak przyklejonego pola z lancucha With_Fields");

      Log.Clear;
      for Idx in 1 .. 3 loop
         Log.Warn_Once ("Powtarzane ostrzezenie");
         Conn.Info_Once ("Start polaczenia");
      end loop;
      Assert (Log.Count = 2, "Info_Once i Warn_Once powinny zalogowac dokladnie po 1 razie");

      Log.Clear;
      Log.Warn_If (False, "Nie powinno sie pojawic");
      Log.Warn_If (True, "Warunkowe ostrzezenie");
      Conn.Error_If (False, "Nie powinno byc bledu");
      Conn.Error_If (True, "Warunkowy blad");
      Assert (Log.Count = 2, "Warn_If/Error_If powinny wyslac dokladnie 2 wpisy");
      Assert (Log.Contains (Log.Level_Warn, "Warunkowe ostrzezenie"), "Brak Warn_If");
      Assert (Log.Contains (Log.Level_Error, "Warunkowy blad"), "Brak Error_If");

      Log.Reset_Once;
   end Test_With_Fields_Once_And_If;

   overriding function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("ChronAda.Ergonomics_1_1A_Tests");
   end Name;

   overriding procedure Register_Tests (T : in out Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Typed_Fields_Json'Access, "Typowane pola KV_Int/Bool/Float w JSONL");
      Register_Routine (T, Test_Task_Local_Request_Id'Access, "Izolowany Request_ID per zadanie (Task_Attributes)");
      Register_Routine (T, Test_With_Fields_Once_And_If'Access, "With_Fields, Is_Enabled, *_Once oraz *_If");
   end Register_Tests;

end Test_Ergonomics;
