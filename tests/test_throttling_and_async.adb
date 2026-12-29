--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja testów jednostkowych AUnit dla Paczki 7.
--  ============================================================================
--  PATH:             tests/test_throttling_and_async.adb
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Calendar;
with Ada.Directories;
with Ada.Text_IO;
with AUnit.Assertions;
with ChronAda.Config;
with ChronAda.Limiter;
with Log;

package body Test_Throttling_And_Async is

   use AUnit.Assertions;
   use type Ada.Calendar.Time;

   procedure Test_Rate_Limiter (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Dedup_Throttling (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Async_Queue_And_Toml (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Rate_Limiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      T0  : constant Ada.Calendar.Time := Ada.Calendar.Time_Of (2026, 12, 29, 10_000.0);
      Dec : ChronAda.Limiter.Allow_Decision;
   begin
      ChronAda.Limiter.Reset;
      ChronAda.Limiter.Configure
        ((Max_Per_Window    => 2,
          Window_Ms         => 1_000,
          Dedup_Window_Ms   => 0,
          Max_Dedup_Keys    => 64,
          Bypass_From_Level => Log.Level_Critical));

      Dec := ChronAda.Limiter.Allow ("App", Log.Level_Info, "m1", T0);
      Assert (Dec.Allowed, "1. wpis w oknie powinien przejsc");
      Dec := ChronAda.Limiter.Allow ("App", Log.Level_Info, "m2", T0 + 0.1);
      Assert (Dec.Allowed, "2. wpis w oknie powinien przejsc");
      Dec := ChronAda.Limiter.Allow ("App", Log.Level_Info, "m3", T0 + 0.2);
      Assert (not Dec.Allowed, "3. wpis w oknie powinien zostac odrzucony");

      Dec := ChronAda.Limiter.Allow ("App", Log.Level_Critical, "boom", T0 + 0.3);
      Assert (Dec.Allowed, "CRITICAL powinien ominac rate limiter");

      Dec := ChronAda.Limiter.Allow ("App", Log.Level_Info, "m4", T0 + 1.2);
      Assert (Dec.Allowed and then Dec.Summary_Count = 1,
              "Nowe okno powinno zwrocic podsumowanie 1 pominietego wpisu");

      ChronAda.Limiter.Reset;
   end Test_Rate_Limiter;

   procedure Test_Dedup_Throttling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      T0  : constant Ada.Calendar.Time := Ada.Calendar.Time_Of (2026, 12, 29, 11_000.0);
      Dec : ChronAda.Limiter.Allow_Decision;
   begin
      ChronAda.Limiter.Reset;
      ChronAda.Limiter.Configure
        ((Max_Per_Window    => 0,
          Window_Ms         => 1_000,
          Dedup_Window_Ms   => 500,
          Max_Dedup_Keys    => 64,
          Bypass_From_Level => Log.Level_Critical));

      Dec := ChronAda.Limiter.Allow ("App.Net", Log.Level_Warn, "timeout", T0);
      Assert (Dec.Allowed, "Pierwsze wystapienie powinno przejsc");
      Dec := ChronAda.Limiter.Allow ("App.Net", Log.Level_Warn, "timeout", T0 + 0.1);
      Assert (not Dec.Allowed, "Identyczny wpis w oknie dedup powinien byc stlumiony");
      Dec := ChronAda.Limiter.Allow ("App.Net", Log.Level_Warn, "other", T0 + 0.2);
      Assert (Dec.Allowed, "Inny komunikat powinien przejsc");
      Dec := ChronAda.Limiter.Allow ("App.Net", Log.Level_Warn, "timeout", T0 + 0.6);
      Assert (Dec.Allowed, "Po uplywie okna dedup wpis powinien znow przejsc");

      Assert (ChronAda.Limiter.Total_Dropped = 1, "Powinien byc 1 stlumiony duplikat");
      ChronAda.Limiter.Reset;
   end Test_Dedup_Throttling;

   procedure Test_Async_Queue_And_Toml (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Path : constant String := "obj/test_throttling_chronada.toml";
      NL   : constant String := [1 => Character'Val (10)];
      F    : Ada.Text_IO.File_Type;
      Ok   : Boolean := False;
   begin
      Log.Reset_Limiter;
      Log.Set_Mode (Log.Mode_Test);
      Log.Set_Memory_Sink (Enabled => True, Max_Entries => 200);
      Log.Clear;

      Log.Set_Async_Mode (True);
      Assert (Log.Is_Async_Mode, "Tryb async powinien byc aktywny");

      for Idx in 1 .. 50 loop
         Log.Info ("Async msg" & Integer'Image (Idx));
      end loop;

      Log.Flush;
      Assert (Log.Count = 50, "Po Flush wszystkie 50 wpisow async powinno trafic do Memory_Sink");

      Log.Set_Async_Mode (False);
      Assert (not Log.Is_Async_Mode, "Tryb async powinien byc wylaczony");

      Ada.Text_IO.Create (File => F, Mode => Ada.Text_IO.Out_File, Name => Path);
      Ada.Text_IO.Put
        (File => F,
         Item => "[logger]" & NL
                 & "mode = ""test""" & NL
                 & "[throttling]" & NL
                 & "max_per_window = 5" & NL
                 & "window_ms = 250" & NL
                 & "dedup_window_ms = 100" & NL
                 & "async_mode = false" & NL);
      Ada.Text_IO.Close (F);

      ChronAda.Config.Load_File (Path, Ok => Ok);
      Assert (Ok, "Plik TOML z [throttling] powinien sie wczytac");
      Assert (ChronAda.Limiter.Get_Options.Max_Per_Window = 5, "max_per_window powinno byc 5");
      Assert (ChronAda.Limiter.Get_Options.Dedup_Window_Ms = 100, "dedup_window_ms powinno byc 100");

      if Ada.Directories.Exists (Path) then
         Ada.Directories.Delete_File (Path);
      end if;

      Log.Reset_Limiter;
   end Test_Async_Queue_And_Toml;

   overriding function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("ChronAda.Throttling_And_Async_Tests");
   end Name;

   overriding procedure Register_Tests (T : in out Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Rate_Limiter'Access, "Twardy rate limiter, bypass CRITICAL i podsumowanie");
      Register_Routine (T, Test_Dedup_Throttling'Access, "Adaptacyjna deduplikacja powtorzen");
      Register_Routine (T, Test_Async_Queue_And_Toml'Access, "Kolejka asynchroniczna i sekcja TOML [throttling]");
   end Register_Tests;

end Test_Throttling_And_Async;
