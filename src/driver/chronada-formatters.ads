--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Interfejs formatterów i domyślny Plain_Formatter
--                    zamieniający Log_Record na czytelny tekst z bezpiecznym
--                    maskowaniem pól oznaczonych jako Sensitive.
--  ============================================================================
--  PATH:             src/driver/chronada-formatters.ads
--  CREATED:          2026-12-27
--  ============================================================================

with Ada.Calendar;
with ChronAda.Records;

package ChronAda.Formatters is
   pragma SPARK_Mode (Off);

   --  =========================================================================
   --  SEKCJA DEFINICJI
   --  =========================================================================

   --  Bazowy interfejs zamieniający rekord logu na reprezentację tekstową.
   type Formatter_Interface is limited interface;

   function Format
     (Self : in Formatter_Interface;
      Rec  : in ChronAda.Records.Log_Record) return String is abstract;

   --  Domyślny formatter tekstowy (czytelny dla człowieka).
   type Plain_Formatter is new Formatter_Interface with record
      Include_Time_Fraction : Boolean := False;
   end record;

   overriding function Format
     (Self : in Plain_Formatter;
      Rec  : in ChronAda.Records.Log_Record) return String;

   --  =========================================================================
   --  NARZĘDZIA POMOCNICZE
   --  =========================================================================

   --  Formatuje lokalny znacznik czasu jako "YYYY-MM-DD HH:MM:SS"
   --  (lub z częścią ułamkową sekundy, gdy Include_Fraction = True).
   function Format_Timestamp
     (Stamp            : in Ada.Calendar.Time;
      Include_Fraction : in Boolean := False) return String;

end ChronAda.Formatters;
