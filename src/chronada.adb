--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja głównego interfejsu biblioteki ChronAda.
--                    Deleguje operacje wejścia/wyjścia i synchronizację
--                    do warstwy sterownika ChronAda.IO.
--  ============================================================================
--  PATH:             src/chronada.adb
--  CREATED:          2026-12-16
--  ============================================================================

with ChronAda.IO;

package body ChronAda is
   pragma SPARK_Mode (Off);

   --  =========================================================================
   --  IMPLEMENTACJA PRYWATNA
   --  =========================================================================

   procedure Init
     (Log_Dir    : in String     := "logs";
      Min_Level  : in Level_Type := Level_Info;
      Use_Colors : in Boolean    := True) is
   begin
      ChronAda.IO.Open_Session
        (Log_Dir    => Log_Dir,
         Min_Level  => Min_Level,
         Use_Colors => Use_Colors);
   end Init;

   procedure Shutdown is
   begin
      ChronAda.IO.Close_Session;
   end Shutdown;

   procedure Set_Level (Min_Level : in Level_Type) is
   begin
      ChronAda.IO.Set_Min_Level (Min_Level => Min_Level);
   end Set_Level;

   function Current_Level return Level_Type is
   begin
      return ChronAda.IO.Get_Min_Level;
   end Current_Level;

   procedure Log
     (Level   : in Level_Type;
      Message : in String) is
   begin
      ChronAda.IO.Write_Entry
        (Level   => Level,
         Message => Message);
   end Log;

   procedure Trace (Message : in String) is
   begin
      Log (Level => Level_Trace, Message => Message);
   end Trace;

   procedure Debug (Message : in String) is
   begin
      Log (Level => Level_Debug, Message => Message);
   end Debug;

   procedure Info (Message : in String) is
   begin
      Log (Level => Level_Info, Message => Message);
   end Info;

   procedure Warn (Message : in String) is
   begin
      Log (Level => Level_Warn, Message => Message);
   end Warn;

   procedure Error (Message : in String) is
   begin
      Log (Level => Level_Error, Message => Message);
   end Error;

   procedure Critical (Message : in String) is
   begin
      Log (Level => Level_Critical, Message => Message);
   end Critical;

end ChronAda;
