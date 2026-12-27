--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja czystych funkcji poziomów logowania w SPARK.
--  ============================================================================
--  PATH:             src/core/chronada-levels.adb
--  CREATED:          2026-12-16
--  ============================================================================

package body ChronAda.Levels is
   pragma SPARK_Mode (On);

   --  =========================================================================
   --  POMOCNICZE FUNKCJE WEWNĘTRZNE
   --  =========================================================================

   subtype Digit_Value is Natural range 0 .. 9;

   function To_Digit (Value : in Digit_Value) return Character;

   function To_Digit (Value : in Digit_Value) return Character is
   begin
      return Character'Val (Character'Pos ('0') + Value);
   end To_Digit;

   --  =========================================================================
   --  IMPLEMENTACJA PRYWATNA
   --  =========================================================================

   function To_Label (Level : in Level_Type) return Label_String is
   begin
      case Level is
         when Level_Trace =>
            return "[TRACE]";
         when Level_Debug =>
            return "[DEBUG]";
         when Level_Info =>
            return "[INFO ]";
         when Level_Warn =>
            return "[WARN ]";
         when Level_Error =>
            return "[ERROR]";
         when Level_Critical =>
            return "[CRIT ]";
         when others =>
            declare
               Num      : constant Natural     := Natural (Level);
               Hundreds : constant Digit_Value := Num / 100;
               Tens     : constant Digit_Value := (Num / 10) mod 10;
               Ones     : constant Digit_Value := Num mod 10;
            begin
               return
                 "[L"
                 & To_Digit (Hundreds)
                 & To_Digit (Tens)
                 & To_Digit (Ones)
                 & " ]";
            end;
      end case;
   end To_Label;

   function Should_Log
     (Message_Level : in Level_Type;
      Min_Level     : in Level_Type) return Boolean is
   begin
      return Message_Level >= Min_Level;
   end Should_Log;

end ChronAda.Levels;
