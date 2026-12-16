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
      end case;
   end To_Label;

   function Should_Log
     (Message_Level : in Level_Type;
      Min_Level     : in Level_Type) return Boolean is
   begin
      return Message_Level >= Min_Level;
   end Should_Log;

end ChronAda.Levels;
