--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja demonstracji ergonomii API Paczki 1.1-A.
--  ============================================================================
--  PATH:             example/src/app/demo_ergonomics.adb
--  CREATED:          2026-12-30
--  ============================================================================

with Ada.Text_IO;
with Log;

package body Demo_Ergonomics is

   procedure Report_Request
     (Logger     : in Log.Logger_Type;
      Latency_Ms : in Long_Float;
      Has_Error  : in Boolean);

   procedure Report_Request
     (Logger     : in Log.Logger_Type;
      Latency_Ms : in Long_Float;
      Has_Error  : in Boolean) is
   begin
      if Logger.Is_Enabled (Log.Level_Info) then
         Logger.Info
           ("Zapytanie obsluzone",
            [Log.KV_Int ("status", 200),
             Log.KV_Float ("latency_ms", Latency_Ms)]);
      end if;

      Logger.Warn_If
        (Latency_Ms > 30.0,
         "Przekroczony prog czasu odpowiedzi",
         [Log.KV_Float ("ms", Latency_Ms)]);
      Logger.Error_If (Has_Error, "Ten blad nie zostanie wypisany");
   end Report_Request;

   procedure Run is
      Conn : constant Log.Logger_Type :=
        Log.Get ("App.HTTP").With_Fields
          ([Log.KV ("peer", "127.0.0.1"),
            Log.KV_Int ("conn_id", 7),
            Log.KV_Bool ("tls", True)]);
   begin
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("========== [FILE: example/src/app/demo_ergonomics.adb] ==========");

      Report_Request (Conn, Latency_Ms => 42.75, Has_Error => False);

      for Idx in 1 .. 3 loop
         Conn.Warn_Once ("Ten komunikat w petli wypisze sie tylko raz");
      end loop;
   end Run;

end Demo_Ergonomics;
