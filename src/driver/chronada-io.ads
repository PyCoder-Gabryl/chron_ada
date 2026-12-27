--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Wewnętrzny dyspozytor I/O dla ChronAda.
--                    Łączy hierarchiczne filtrowanie progów (ChronAda.Hierarchy),
--                    synchronizację wielowątkową, domyślne sinki (Console_Sink,
--                    File_Sink, wbudowany Memory_Sink) oraz rejestr dodatkowych
--                    sinków zewnętrznych (Sink_Access).
--  ============================================================================
--  PATH:             src/driver/chronada-io.ads
--  CREATED:          2026-12-16
--  ============================================================================

with ChronAda.Sinks;

package ChronAda.IO is
   pragma SPARK_Mode (Off);

   --  =========================================================================
   --  SESJA I POZIOMY
   --  =========================================================================

   --  Otwiera nową sesję loggera (zamykając ewentualną poprzednią).
   procedure Open_Session
     (Log_Dir     : in String;
      Min_Level   : in Level_Type;
      Use_Colors  : in Boolean;
      Use_Console : in Boolean := True;
      Use_Memory  : in Boolean := False);

   --  Zapisuje końcowy znacznik sesji i bezpiecznie zamyka aktywny plik.
   procedure Close_Session;

   --  Ustawia globalny minimalny poziom filtrowania (root).
   procedure Set_Min_Level (Min_Level : in Level_Type);

   --  Pobiera globalny minimalny poziom filtrowania (root).
   function Get_Min_Level return Level_Type;

   --  Włącza lub wyłącza domyślne wyjście na terminal.
   procedure Set_Console_Enabled (Enabled : in Boolean);

   --  =========================================================================
   --  WBUDOWANY MEMORY_SINK (API TESTOWE)
   --  =========================================================================

   procedure Set_Memory_Sink
     (Enabled     : in Boolean;
      Max_Entries : in Memory_Capacity := Default_Memory_Capacity);

   procedure Clear_Memory;

   function Memory_Count return Natural;

   function Memory_Count (Level : in Level_Type) return Natural;

   function Memory_Dropped_Count return Natural;

   function Memory_Contains (Substring : in String) return Boolean;

   function Memory_Contains
     (Level       : in Level_Type;
      Substring   : in String;
      Exact_Level : in Boolean := True) return Boolean;

   --  =========================================================================
   --  DODATKOWE SINKI I ZAPIS
   --  =========================================================================

   --  Rejestruje dodatkowy sink. Obiekt wskazywany przez Sink musi istnieć
   --  dłużej niż rejestracja. Wewnątrz Sink.Write nie wolno wołać ChronAda.*.
   procedure Register_Sink (Sink : in ChronAda.Sinks.Sink_Access);

   --  Usuwa wszystkie dodatkowo zarejestrowane sinki (bez zamykania domyślnych).
   procedure Clear_Extra_Sinks;

   --  Buduje Log_Record i wysyła go do aktywnych sinków po sprawdzeniu
   --  efektywnego progu gałęzi w ChronAda.Hierarchy.
   procedure Write_Entry
     (Level       : in Level_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Logger_Name : in String      := "");

end ChronAda.IO;
