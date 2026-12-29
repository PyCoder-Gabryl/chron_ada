--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Interfejs formatterów oraz implementacje:
--                    - Plain_Formatter  (czytelny tekst),
--                    - Json_Formatter   (ścisły JSON Lines / .jsonl),
--                    - Logfmt_Formatter (styl structlog key=value / .logfmt).
--                    Wszystkie formattery bezpiecznie maskują pola Secret.
--  ============================================================================
--  PATH:             src/driver/chronada-formatters.ads
--  CREATED:          2026-12-27
--  ============================================================================

with Ada.Calendar;
with ChronAda.Records;

package ChronAda.Formatters is
   pragma SPARK_Mode (Off);

   --  =========================================================================
   --  INTERFEJS BAZOWY
   --  =========================================================================

   type Formatter_Interface is limited interface;

   function Format
     (Self : in Formatter_Interface;
      Rec  : in ChronAda.Records.Log_Record) return String is abstract;

   --  =========================================================================
   --  PLAIN_FORMATTER (czytelny tekst)
   --  =========================================================================

   type Plain_Formatter is new Formatter_Interface with record
      Include_Time_Fraction : Boolean := False;
   end record;

   overriding function Format
     (Self : in Plain_Formatter;
      Rec  : in ChronAda.Records.Log_Record) return String;

   --  =========================================================================
   --  JSON_FORMATTER (JSON Lines — dokładnie jeden obiekt JSON na linię)
   --  =========================================================================

   type Json_Formatter is new Formatter_Interface with record
      Include_Time_Fraction : Boolean := False;
   end record;

   overriding function Format
     (Self : in Json_Formatter;
      Rec  : in ChronAda.Records.Log_Record) return String;

   --  =========================================================================
   --  LOGFMT_FORMATTER (styl structlog: key=value z bezpiecznym cytowaniem)
   --  =========================================================================

   type Logfmt_Formatter is new Formatter_Interface with record
      Include_Time_Fraction : Boolean := False;
   end record;

   overriding function Format
     (Self : in Logfmt_Formatter;
      Rec  : in ChronAda.Records.Log_Record) return String;

   --  =========================================================================
   --  NARZĘDZIA POMOCNICZE
   --  =========================================================================

   --  Formatuje lokalny znacznik czasu jako "YYYY-MM-DD HH:MM:SS"
   --  (lub z częścią ułamkową sekundy, gdy Include_Fraction = True).
   function Format_Timestamp
     (Stamp            : in Ada.Calendar.Time;
      Include_Fraction : in Boolean := False) return String;

   --  Formatuje znacznik czasu jako ISO-8601 "YYYY-MM-DDTHH:MM:SS[.fff]".
   function Format_ISO_Timestamp
     (Stamp            : in Ada.Calendar.Time;
      Include_Fraction : in Boolean := False) return String;

   --  Escapuje ciąg znaków zgodnie ze specyfikacją JSON (RFC 8259).
   function Escape_Json (Text : in String) return String;

   --  Formatuje wartość dla logfmt (cytuje spacje, '=', '"' oraz znaki kontrolne).
   function Format_Logfmt_Value (Text : in String) return String;

   --  Zwraca krótką nazwę poziomu bez nawiasów (np. "INFO", "CRITICAL", "L035").
   function Level_Token (Level : in Level_Type) return String;

end ChronAda.Formatters;
