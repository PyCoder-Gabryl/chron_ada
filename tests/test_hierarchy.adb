--  ============================================================================
--  PROJECT:          ChronAda Logger Tests
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Testy AUnit dla hierarchii loggerów, Null_Sink oraz
--                    API testowego Memory_Sink (Count, Contains, Clear, FIFO).
--  ============================================================================
--  PATH:             tests/test_hierarchy.adb
--  CREATED:          2026-12-27
--  ============================================================================

with Ada.Calendar;
with AUnit.Assertions;
with ChronAda;
with ChronAda.Hierarchy;
with ChronAda.Records;
with ChronAda.Sinks;
with Log;

package body Test_Hierarchy is

   use type ChronAda.Level_Type;

   procedure Test_Name_Normalization (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      AUnit.Assertions.Assert
        (ChronAda.Hierarchy.Normalize_Name ("  .App..Network.  ") = "App.Network",
         "Normalize_Name powinien oczyscic spacje i nadmiarowe kropki");
      AUnit.Assertions.Assert
        (ChronAda.Hierarchy.Normalize_Name ("ROOT") = "",
         "ROOT niezaleznie od wielkosci liter powinien mapowac sie na korzen");
      AUnit.Assertions.Assert
        (ChronAda.Hierarchy.Parent_Name ("App.Network.HTTP") = "App.Network",
         "Parent_Name powinien zwrocic bezposredniego rodzica");
      AUnit.Assertions.Assert
        (ChronAda.Hierarchy.Parent_Name ("App") = "",
         "Parent_Name dla galezi pierwszego poziomu powinien zwrocic pusty ciag");
   end Test_Name_Normalization;

   procedure Test_Branch_Inheritance_And_Case
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Net  : constant Log.Logger_Type := Log.Get ("App.Network");
      Http : constant Log.Logger_Type := Log.Get ("app.network.http");
      Db   : constant Log.Logger_Type := Log.Get ("App.Database");
   begin
      Log.Reset_All_Branch_Levels;
      Log.Init
        (Log_Dir     => "",
         Min_Level   => Log.Level_Info,
         Use_Colors  => False,
         Use_Console => False,
         Use_Memory  => True);
      Log.Set_Memory_Sink (Enabled => True, Max_Entries => 50);
      Log.Clear;

      --  Nadpisujemy App.Network na DEBUG; Http (pisane malymi literami!) dziedziczy DEBUG.
      Net.Set_Level (Log.Level_Debug);
      AUnit.Assertions.Assert
        (Net.Effective_Level = Log.Level_Debug,
         "App.Network powinien miec nadpisany prog DEBUG");
      AUnit.Assertions.Assert
        (Http.Effective_Level = Log.Level_Debug,
         "app.network.http powinien dziedziczyc DEBUG niezaleznie od wielkosci liter");
      AUnit.Assertions.Assert
        (Db.Effective_Level = Log.Level_Info,
         "App.Database powinien dziedziczyc INFO z korzenia");

      Http.Debug ("HTTP trace detail");
      Db.Debug ("DB debug powinien byc odfiltrowany");
      Db.Warn ("DB slow query", [Log.KV ("ms", "250"), Log.Secret ("pwd", "secret123")]);

      AUnit.Assertions.Assert
        (Log.Count = 2,
         "Powinny zostac zapisane dokladnie 2 wpisy (HTTP Debug + DB Warn)");
      AUnit.Assertions.Assert
        (Log.Contains (Log.Level_Debug, "[app.network.http] HTTP trace detail"),
         "Brak wpisu Debug z galezi potomnej");
      AUnit.Assertions.Assert
        (Log.Contains (Log.Level_Warn, "pwd=***"),
         "Pole Secret powinno byc zamaskowane w Memory_Sink");
      AUnit.Assertions.Assert
        (not Log.Contains ("secret123"),
         "Surowy sekret nie moze pojawic sie w Memory_Sink");

      --  Sprawdzenie Exact_Level => True vs False.
      AUnit.Assertions.Assert
        (not Log.Contains (Log.Level_Info, "slow query", Exact_Level => True),
         "Exact_Level => True nie powinien dopasowac Warn przy zapytaniu o Info");
      AUnit.Assertions.Assert
        (Log.Contains (Log.Level_Info, "slow query", Exact_Level => False),
         "Exact_Level => False powinien dopasowac Warn przy progu Info");

      --  Reset_Level przywraca dziedziczenie z korzenia (INFO).
      Log.Get ("APP.NETWORK").Reset_Level;
      AUnit.Assertions.Assert
        (Http.Effective_Level = Log.Level_Info,
         "Po Reset_Level dziecko powinno znow dziedziczyc INFO z korzenia");

      Http.Debug ("Po resecie ten wpis nie powinien przejsc");
      AUnit.Assertions.Assert
        (Log.Count = 2,
         "Po resecie wpis Debug z potomka powinien zostac odfiltrowany");

      Log.Reset_All_Branch_Levels;
      Log.Clear;
      Log.Shutdown;
   end Test_Branch_Inheritance_And_Case;

   procedure Test_Memory_Fifo_And_Null_Sink
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Null_S : ChronAda.Sinks.Null_Sink;
      Rec    : constant ChronAda.Records.Log_Record :=
        ChronAda.Records.Make_Record
          (Timestamp => Ada.Calendar.Time_Of (2026, 12, 27, 43200.0),
           Level     => ChronAda.Level_Info,
           Message   => "Null sink message");
   begin
      --  Null_Sink nie powinien rzucic zadnego wyjatku.
      Null_S.Write (Rec);
      Null_S.Flush;
      Null_S.Close;

      Log.Reset_All_Branch_Levels;
      Log.Init
        (Log_Dir     => "",
         Min_Level   => Log.Level_Info,
         Use_Colors  => False,
         Use_Console => False,
         Use_Memory  => True);
      Log.Set_Memory_Sink (Enabled => True, Max_Entries => 3);
      Log.Clear;

      Log.Info ("Wpis 1");
      Log.Info ("Wpis 2");
      Log.Warn ("Wpis 3");
      Log.Error ("Wpis 4");

      AUnit.Assertions.Assert
        (Log.Count = 3,
         "Bufor FIFO o pojemnosci 3 nie moze przekroczyc 3 wpisow");
      AUnit.Assertions.Assert
        (Log.Memory_Dropped_Count = 1,
         "Najstarszy wpis powinien zostac policzony jako usuniety (Dropped=1)");
      AUnit.Assertions.Assert
        (not Log.Contains ("Wpis 1"),
         "Najstarszy wpis (Wpis 1) powinien zostac wypchniety z bufora");
      AUnit.Assertions.Assert
        (Log.Contains ("Wpis 2") and then Log.Contains ("Wpis 4"),
         "Nowsze wpisy powinny pozostac w buforze");
      AUnit.Assertions.Assert
        (Log.Count (Log.Level_Error) = 1 and then Log.Count (Log.Level_Warn) = 1,
         "Liczniki per poziom powinny odpowiadac zawartosci bufora");

      Log.Clear;
      AUnit.Assertions.Assert
        (Log.Count = 0 and then Log.Memory_Dropped_Count = 0,
         "Clear powinien wyzerowac wpisy i licznik usunietych");

      Log.Shutdown;
   end Test_Memory_Fifo_And_Null_Sink;

   overriding procedure Register_Tests (T : in out Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Name_Normalization'Access, "Normalizacja nazw i rodzicow galezi");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Branch_Inheritance_And_Case'Access, "Dziedziczenie, case-insensitivity i Contains");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Memory_Fifo_And_Null_Sink'Access, "Bufor FIFO Memory_Sink i Null_Sink");
   end Register_Tests;

   overriding function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("ChronAda.Hierarchy_And_Memory_Tests");
   end Name;

end Test_Hierarchy;
