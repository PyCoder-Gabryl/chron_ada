--  ============================================================================
--  PROJECT:          ChronAda Logger Examples
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Minimalny program demonstracyjny pokazujący użycie aliasu
--                    Log.*, pól kontekstowych KV/Secret oraz własnych poziomów
--                    liczbowych (0 .. 100).
--  ============================================================================
--  PATH:             examples/basic_demo.adb
--  CREATED:          2026-12-27
--  ============================================================================

with Log;

procedure Basic_Demo is
   Audit_Level : constant Log.Level_Type := 35;
begin
   Log.Init
     (Log_Dir    => "logs",
      Min_Level  => Log.Level_Debug,
      Use_Colors => True);

   Log.Trace ("Ten komunikat jest ponizej progu Debug i nie pojawi sie");
   Log.Debug ("Inicjalizacja konfiguracji zakonczona");
   Log.Info ("Serwer uruchomiony", [Log.KV ("host", "localhost"), Log.KV ("port", "8080")]);
   Log.Emit (Level => Audit_Level, Message => "Audyt startowy", Fields => [Log.KV ("mode", "demo")]);
   Log.Info ("Logowanie uzytkownika", [Log.KV ("user", "adam"), Log.Secret ("token", "sekretny-token")]);
   Log.Warn ("Wysokie zuzycie pamieci", [Log.KV ("percent", "84")]);
   Log.Error ("Nie udalo sie polaczyc z usluga", [Log.KV ("retry", "3")]);
   Log.Fatal ("Symulowany blad krytyczny");

   Log.Shutdown;
end Basic_Demo;
