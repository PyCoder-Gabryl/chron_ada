--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Wewnętrzny sterownik wejścia/wyjścia dla ChronAda.
--                    Zarządza kolorowym wypisem na terminal, tworzeniem
--                    struktury katalogów logs/YYYY/MM/DD/, zapisem pliku sesji
--                    oraz bezpieczną synchronizacją wielowątkową.
--  ============================================================================
--  PATH:             src/driver/chronada-io.ads
--  CREATED:          2026-12-16
--  ============================================================================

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

   --  Zapisuje końcowy znacznik sesji i zamyka aktywny plik.
   procedure Close_Session;

   --  Ustawia minimalny poziom filtrowania komunikatów.
   procedure Set_Min_Level (Min_Level : in Level_Type);

   --  Pobiera aktualny minimalny poziom filtrowania.
   function Get_Min_Level return Level_Type;

   --  Formatuje i wysyła pojedynczy wpis na terminal oraz do pliku sesji.
   procedure Write_Entry
     (Level   : in Level_Type;
      Message : in String);

end ChronAda.IO;
