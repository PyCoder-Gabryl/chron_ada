--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Główny, publiczny interfejs biblioteki ChronAda.
--                    Udostępnia typy poziomów logowania oraz procedury
--                    zarządzania sesją i zapisu komunikatów do terminala
--                    oraz pliku w strukturze katalogów logs/YYYY/MM/DD/.
--  ============================================================================
--  PATH:             src/chronada.ads
--  CREATED:          2026-12-16
--  ============================================================================

package ChronAda is
   pragma SPARK_Mode (On);

   --  =========================================================================
   --  SEKCJA DEFINICJI
   --  =========================================================================

   --  Poziomy ważności komunikatów w kolejności rosnącej.
   --  Prefiks Level_ zapobiega kolizji nazw z procedurami logującymi
   --  (np. Level_Info vs procedura Info) w tym samym pakiecie.
   type Level_Type is
     (Level_Trace,
      Level_Debug,
      Level_Info,
      Level_Warn,
      Level_Error,
      Level_Critical);

   --  Alias dla poziomu krytycznego zgodny z konwencją Fatal.
   Level_Fatal : constant Level_Type := Level_Critical;

   --  =========================================================================
   --  PUBLICZNY INTERFEJS
   --  =========================================================================

   --  Inicjalizuje sesję loggera, ustawia minimalny poziom oraz kolory ANSI.
   --  Jeśli Log_Dir jest pusty (""), logi trafiają wyłącznie na terminal.
   procedure Init
     (Log_Dir    : in String     := "logs";
      Min_Level  : in Level_Type := Level_Info;
      Use_Colors : in Boolean    := True);

   --  Zapisuje znacznik końca sesji i bezpiecznie zamyka plik logu.
   procedure Shutdown;

   --  Zmienia minimalny próg logowania w trakcie działania programu.
   procedure Set_Level (Min_Level : in Level_Type);

   --  Zwraca aktualnie aktywny minimalny poziom logowania.
   function Current_Level return Level_Type;

   --  Zapisuje komunikat o zadanym poziomie ważności.
   procedure Log
     (Level   : in Level_Type;
      Message : in String);

   --  Skróty wywołań dla poszczególnych poziomów logowania.
   procedure Trace (Message : in String);
   procedure Debug (Message : in String);
   procedure Info (Message : in String);
   procedure Warn (Message : in String);
   procedure Error (Message : in String);
   procedure Critical (Message : in String);

   --  Alias proceduralny dla Critical — w Adzie bez narzutu wywołania.
   procedure Fatal (Message : in String) renames Critical;

end ChronAda;
