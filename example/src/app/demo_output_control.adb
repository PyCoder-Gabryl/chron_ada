--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja demonstracji kontroli wyjścia, trybów
--                    oraz wygodnego logowania wyjątków.
--  ============================================================================
--  PATH:             example/src/app/demo_output_control.adb
--  CREATED:          2026-12-28
--  ============================================================================

with Ada.Text_IO;
with Log;

package body Demo_Output_Control is

   procedure Run is
      Db : constant Log.Logger_Type := Log.Get ("App.Database");
      Ui : constant Log.Logger_Type := Log.Get ("App.UI");
   begin
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("========== [FILE: example/src/app/demo_output_control.adb] ==========");

      --  1. Verbose per wywołanie oraz per gałąź (src=plik:linia, task=..., .fff).
      Log.Info ("Wpis z jednorazowym Verbose", [Log.KV ("step", "1")], Verbose => True);
      Db.Set_Verbose (True);
      Db.Info ("Verbose wlaczony na galezi App.Database");
      Db.Reset_Verbose;

      --  2. Mute / Unmute z jednorazowym powiadomieniem systemowym.
      Ui.Mute;
      Ui.Mute;
      Ui.Info ("Ten wpis z App.UI jest wyciszony");
      Ui.Unmute;
      Ui.Info ("App.UI znow wypisuje logi");

      --  3. Focus na jednej gałęzi (CRITICAL z innych dalej przechodzi).
      Db.Focus (Allow_Critical => True);
      Ui.Info ("Odfiltrowany przez Focus na App.Database");
      Db.Info ("Przepuszczony przez Focus na App.Database");
      Ui.Critical ("Awaria krytyczna przechodzi mimo Focus");
      Log.Clear_Focus;

      --  4. Logowanie wyjątków.
      begin
         raise Constraint_Error with "Nieprawidlowa wartosc portu";
      exception
         when E : others =>
            Db.Log_Exception
              (E            => E,
               Message      => "Nie udalo sie skonfigurowac polaczenia",
               Fields       => [Log.KV ("component", "pool")],
               Include_Info => False,
               Verbose      => True);
      end;

      --  5. Zmiana trybu na simulation_prod i test.
      Log.Set_Mode (Log.Mode_Simulation_Prod);
      Log.Info ("Aktywny tryb: " & Log.Mode_Type'Image (Log.Current_Mode));

      Log.Set_Mode (Log.Mode_Test);
      Log.Clear;
      Log.Trace ("W Mode_Test ten Trace trafia tylko do Memory_Sink");

      --  Powrót do dev na koniec dema.
      Log.Set_Mode (Log.Mode_Dev);
      Log.Set_Memory_Sink (Enabled => True, Max_Entries => 50);
   end Run;

end Demo_Output_Control;
