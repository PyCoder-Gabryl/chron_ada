--  ============================================================================
--  PROJECT:          ChronAda Logger Examples
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Program demonstracyjny pokazujący użycie aliasu Log.*,
--                    pól kontekstowych KV/Secret, własnych poziomów liczbowych,
--                    hierarchii gałęzi (App.Network) oraz bufora Memory_Sink.
--  ============================================================================
--  PATH:             examples/basic_demo.adb
--  CREATED:          2026-12-27
--  ============================================================================

with Log;

procedure Basic_Demo is
   Audit_Level : constant Log.Level_Type := 35;
   Net         : constant Log.Logger_Type := Log.Get ("App.Network");
   Http        : constant Log.Logger_Type := Log.Get ("app.network.http");
   Db          : constant Log.Logger_Type := Log.Get ("App.Database");
begin
   Log.Init
     (Log_Dir     => "logs",
      Min_Level   => Log.Level_Info,
      Use_Colors  => True,
      Use_Console => True,
      Use_Memory  => True);
   Log.Set_Memory_Sink (Enabled => True, Max_Entries => 50);
   Log.Clear;

   Log.Trace ("Ten komunikat jest ponizej progu Info i nie pojawi sie");
   Log.Info ("Serwer uruchomiony", [Log.KV ("host", "localhost"), Log.KV ("port", "8080")]);
   Log.Emit (Level => Audit_Level, Message => "Audyt startowy", Fields => [Log.KV ("mode", "demo")]);

   --  Gałąź App.Network obniża próg do DEBUG; app.network.http dziedziczy go
   --  niezależnie od wielkości liter (zgodnie z konwencją Ada).
   Net.Set_Level (Log.Level_Debug);
   Http.Debug ("Nawiazano polaczenie HTTP", [Log.KV ("latency_ms", "12")]);
   Db.Debug ("Ten Debug z App.Database jest odfiltrowany (dziedziczy INFO)");
   Db.Info ("Logowanie uzytkownika", [Log.KV ("user", "adam"), Log.Secret ("token", "sekretny-token")]);

   --  Reset_Level przywraca dziedziczenie z korzenia (INFO).
   Net.Reset_Level;
   Http.Debug ("Po Reset_Level ten wpis Debug jest juz odfiltrowany");

   Log.Warn ("Wysokie zuzycie pamieci", [Log.KV ("percent", "84")]);
   Log.Error ("Nie udalo sie polaczyc z usluga", [Log.KV ("retry", "3")]);
   Log.Fatal ("Symulowany blad krytyczny");

   --  Szybka weryfikacja przez API Memory_Sink.
   Log.Info
     ("Podsumowanie Memory_Sink",
      [Log.KV ("count", Natural'Image (Log.Count)),
       Log.KV ("secret_leaked", Boolean'Image (Log.Contains ("sekretny-token")))]);

   Log.Shutdown;
end Basic_Demo;
