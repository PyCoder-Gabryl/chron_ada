--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Wewnętrzny dyspozytor I/O dla ChronAda.
--                    Zarządza szybkim progiem filtrowania, synchronizacją
--                    wielowątkową, domyślnymi sinkami (Console_Sink, File_Sink)
--                    oraz rejestrem dodatkowych sinków (Sink_Access).
--  ============================================================================
--  PATH:             src/driver/chronada-io.ads
--  CREATED:          2026-12-16
--  ============================================================================

with ChronAda.Sinks;

package ChronAda.IO is
   pragma SPARK_Mode (Off);

   --  =========================================================================
   --  PUBLICZNY INTERFEJS
   --  =========================================================================

   --  Otwiera nową sesję loggera (zamykając ewentualną poprzednią).
   procedure Open_Session
     (Log_Dir    : in String;
      Min_Level  : in Level_Type;
      Use_Colors : in Boolean);

   --  Zapisuje końcowy znacznik sesji i bezpiecznie zamyka aktywny plik.
   procedure Close_Session;

   --  Ustawia minimalny poziom filtrowania komunikatów.
   procedure Set_Min_Level (Min_Level : in Level_Type);

   --  Pobiera aktualny minimalny poziom filtrowania.
   function Get_Min_Level return Level_Type;

   --  Rejestruje dodatkowy sink (np. Memory_Sink w testach).
   --  Obiekt wskazywany przez Sink musi istnieć dłużej niż rejestracja.
   --  Wewnątrz Sink.Write nie wolno wywoływać procedur ChronAda.*.
   procedure Register_Sink (Sink : in ChronAda.Sinks.Sink_Access);

   --  Usuwa wszystkie dodatkowo zarejestrowane sinki (bez zamykania domyślnych).
   procedure Clear_Extra_Sinks;

   --  Buduje Log_Record i wysyła go do domyślnych oraz zarejestrowanych sinków.
   procedure Write_Entry
     (Level       : in Level_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Logger_Name : in String      := "");

end ChronAda.IO;
