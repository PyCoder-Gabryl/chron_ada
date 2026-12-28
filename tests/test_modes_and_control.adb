--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja testów jednostkowych AUnit dla Paczki 3.
--  ============================================================================
--  PATH:             tests/test_modes_and_control.adb
--  CREATED:          2026-12-28
--  ============================================================================

with AUnit.Assertions;
with Log;

package body Test_Modes_And_Control is

   use AUnit.Assertions;
   use type Log.Level_Type;
   use type Log.Mode_Type;

   procedure Reset_Logger_State;
   procedure Test_Verbose_And_Source (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Mute_Unmute_Notice (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Focus_And_Critical (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Modes_And_Exception (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Reset_Logger_State is
   begin
      Log.Reset_All_Branch_Levels;
      Log.Clear_Focus;
      Log.Set_Mode (Log.Mode_Test);
      Log.Set_Memory_Sink (Enabled => True, Max_Entries => 200);
      Log.Clear;
   end Reset_Logger_State;

   procedure Test_Verbose_And_Source (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Parent : constant Log.Logger_Type := Log.Get ("App.Verb");
      Child  : constant Log.Logger_Type := Log.Get ("App.Verb.Child");
   begin
      Reset_Logger_State;

      Log.Info ("Bez verbose");
      Assert (not Log.Contains ("src="), "Bez Verbose nie powinno byc pola src=");
      Assert (not Log.Contains ("task="), "Bez Verbose nie powinno byc pola task=");

      Log.Info ("Z verbose", Verbose => True);
      Assert (Log.Contains ("src=test_modes_and_control.adb:"), "Powinien byc plik i linia wywolania");
      Assert (Log.Contains ("task="), "Powinna byc nazwa zadania");

      Log.Clear;
      Parent.Set_Verbose (True);
      Assert (Child.Effective_Verbose, "Dziecko powinno dziedziczyc Verbose od rodzica");
      Child.Info ("Dziedziczony verbose");
      Assert (Log.Contains ("src=test_modes_and_control.adb:"), "Dziedziczony Verbose powinien dodac src=");

      Parent.Reset_Verbose;
      Assert (not Child.Effective_Verbose, "Po Reset_Verbose dziecko wraca do False");

      Log.Set_Verbose (True);
      Assert (Log.Current_Verbose, "Current_Verbose powinno zwrocic True");
      Log.Set_Verbose (False);
   end Test_Verbose_And_Source;

   procedure Test_Mute_Unmute_Notice (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Ui    : constant Log.Logger_Type := Log.Get ("App.UI");
      Panel : constant Log.Logger_Type := Log.Get ("App.UI.Panel");
   begin
      Reset_Logger_State;

      Ui.Mute;
      Ui.Mute;
      Assert (Ui.Is_Muted, "Galaz App.UI powinna byc wyciszona");
      Assert (Panel.Is_Muted, "Potomek App.UI.Panel powinien dziedziczyc wyciszenie");
      Assert (Log.Count = 1, "Powiadomienie o wyciszeniu powinno pojawic sie dokladnie raz");
      Assert (Log.Contains ("Branch muted: App.UI"), "Brak powiadomienia Branch muted");

      Ui.Info ("Ukryty komunikat");
      Panel.Info ("Ukryty potomek");
      Assert (not Log.Contains ("Ukryty komunikat"), "Wyciszona galaz nie powinna logowac");
      Assert (not Log.Contains ("Ukryty potomek"), "Wyciszony potomek nie powinien logowac");
      Assert (Log.Count = 1, "Wyciszone wpisy nie powinny zwiekszac licznika");

      Ui.Unmute;
      Assert (not Ui.Is_Muted, "Po Unmute galaz powinna byc aktywna");
      Assert (Log.Contains ("Branch unmuted: App.UI"), "Brak powiadomienia Branch unmuted");

      Ui.Info ("Widoczny po unmute");
      Assert (Log.Contains ("Widoczny po unmute"), "Po Unmute wpis powinien sie pojawic");
   end Test_Mute_Unmute_Notice;

   procedure Test_Focus_And_Critical (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Db   : constant Log.Logger_Type := Log.Get ("App.Database");
      Pool : constant Log.Logger_Type := Log.Get ("App.Database.Pool");
      Ui   : constant Log.Logger_Type := Log.Get ("App.UI");
   begin
      Reset_Logger_State;

      Db.Focus (Allow_Critical => True);
      Assert (Log.Is_Focused, "Focus powinien byc aktywny");
      Assert (Log.Focus_Target = "App.Database", "Nieprawidlowy cel Focus");
      Assert (Log.Contains ("Focus enabled: App.Database"), "Brak powiadomienia Focus enabled");

      Ui.Info ("Zablokowany UI");
      Db.Info ("Dozwolony DB");
      Pool.Info ("Dozwolony Pool");
      Ui.Critical ("Krytyczny UI");

      Assert (not Log.Contains ("Zablokowany UI"), "Inna galaz powinna byc tlumiona w Focus");
      Assert (Log.Contains ("Dozwolony DB"), "Galaz w Focus powinna logowac");
      Assert (Log.Contains ("Dozwolony Pool"), "Potomek Focus powinien logowac");
      Assert (Log.Contains ("Krytyczny UI"), "CRITICAL powinien przechodzic przy Allow_Critical => True");

      Db.Focus (Allow_Critical => False);
      Ui.Critical ("Krytyczny strict");
      Assert (not Log.Contains ("Krytyczny strict"), "CRITICAL powinien byc tlumiony w trybie strict");

      Log.Clear_Focus;
      Assert (not Log.Is_Focused, "Focus powinien byc wylaczony");
      Assert (Log.Contains ("Focus cleared"), "Brak powiadomienia Focus cleared");
   end Test_Focus_And_Critical;

   procedure Test_Modes_And_Exception (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Db : constant Log.Logger_Type := Log.Get ("App.Database");
   begin
      Reset_Logger_State;

      Log.Set_Mode (Log.Mode_Dev);
      Assert (Log.Current_Mode = Log.Mode_Dev, "Tryb powinien byc Mode_Dev");
      Assert (Log.Current_Level = Log.Level_Debug, "Mode_Dev powinien ustawiac Level_Debug");

      Log.Set_Mode (Log.Mode_Prod);
      Assert (Log.Current_Mode = Log.Mode_Prod, "Tryb powinien byc Mode_Prod");
      Assert (Log.Current_Level = Log.Level_Info, "Mode_Prod powinien ustawiac Level_Info");

      Log.Set_Mode (Log.Mode_Simulation_Prod);
      Assert (Log.Current_Mode = Log.Mode_Simulation_Prod, "Tryb powinien byc Mode_Simulation_Prod");
      Assert (Log.Current_Level = Log.Level_Info, "Mode_Simulation_Prod powinien ustawiac Level_Info");

      Log.Set_Mode (Log.Mode_Test);
      Assert (Log.Current_Mode = Log.Mode_Test, "Tryb powinien byc Mode_Test");
      Assert (Log.Current_Level = Log.Level_Trace, "Mode_Test powinien ustawiac Level_Trace");
      Log.Clear;

      begin
         raise Constraint_Error with "boom";
      exception
         when E : others =>
            Db.Log_Exception
              (E            => E,
               Message      => "Awaria testowa",
               Fields       => [Log.KV ("op", "connect")],
               Include_Info => True);
      end;

      Assert (Log.Contains (Log.Level_Error, "Awaria testowa"), "Brak komunikatu bledu wyjatku");
      Assert (Log.Contains ("exception=CONSTRAINT_ERROR"), "Brak nazwy wyjatku");
      Assert (Log.Contains ("exc_msg=boom"), "Brak tresci wyjatku");
      Assert (Log.Contains ("exc_info="), "Brak pola exc_info");
      Assert (Log.Contains ("op=connect"), "Brak dodatkowego pola kontekstu");
   end Test_Modes_And_Exception;

   overriding function Name (T : Modes_And_Control_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("ChronAda.Modes_And_Control_Tests");
   end Name;

   overriding procedure Register_Tests (T : in out Modes_And_Control_Test) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Verbose_And_Source'Access, "Verbose, src=plik:linia i task=");
      Register_Routine (T, Test_Mute_Unmute_Notice'Access, "Mute/Unmute i jednorazowe powiadomienie");
      Register_Routine (T, Test_Focus_And_Critical'Access, "Focus (Allow_Critical oraz strict)");
      Register_Routine (T, Test_Modes_And_Exception'Access, "Tryby pracy i Log_Exception");
   end Register_Tests;

end Test_Modes_And_Control;
