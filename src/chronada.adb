--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja głównego interfejsu biblioteki ChronAda.
--                    Udostępnia konstruktory pól kontekstowych i deleguje
--                    operacje wejścia/wyjścia do warstwy ChronAda.IO.
--  ============================================================================
--  PATH:             src/chronada.adb
--  CREATED:          2026-12-16
--  ============================================================================

with ChronAda.IO;

package body ChronAda is
   pragma SPARK_Mode (Off);

   use Ada.Strings.Unbounded;

   --  =========================================================================
   --  KONSTRUKTORY I AKCESORY PÓL KONTEKSTOWYCH
   --  =========================================================================

   function KV (Key : in String; Value : in String) return Field_Type is
   begin
      return
        (Key       => To_Unbounded_String (Key),
         Value     => To_Unbounded_String (Value),
         Sensitive => False);
   end KV;

   function Secret (Key : in String; Value : in String) return Field_Type is
   begin
      return
        (Key       => To_Unbounded_String (Key),
         Value     => To_Unbounded_String (Value),
         Sensitive => True);
   end Secret;

   function Key_Of (Field : in Field_Type) return String is
   begin
      return To_String (Field.Key);
   end Key_Of;

   function Value_Of (Field : in Field_Type) return String is
   begin
      return To_String (Field.Value);
   end Value_Of;

   function Is_Sensitive (Field : in Field_Type) return Boolean is
   begin
      return Field.Sensitive;
   end Is_Sensitive;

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

   procedure Emit
     (Level   : in Level_Type;
      Message : in String;
      Fields  : in Field_Array := No_Fields) is
   begin
      ChronAda.IO.Write_Entry
        (Level   => Level,
         Message => Message,
         Fields  => Fields);
   end Emit;

   procedure Trace (Message : in String; Fields : in Field_Array := No_Fields) is
   begin
      Emit (Level => Level_Trace, Message => Message, Fields => Fields);
   end Trace;

   procedure Debug (Message : in String; Fields : in Field_Array := No_Fields) is
   begin
      Emit (Level => Level_Debug, Message => Message, Fields => Fields);
   end Debug;

   procedure Info (Message : in String; Fields : in Field_Array := No_Fields) is
   begin
      Emit (Level => Level_Info, Message => Message, Fields => Fields);
   end Info;

   procedure Warn (Message : in String; Fields : in Field_Array := No_Fields) is
   begin
      Emit (Level => Level_Warn, Message => Message, Fields => Fields);
   end Warn;

   procedure Error (Message : in String; Fields : in Field_Array := No_Fields) is
   begin
      Emit (Level => Level_Error, Message => Message, Fields => Fields);
   end Error;

   procedure Critical (Message : in String; Fields : in Field_Array := No_Fields) is
   begin
      Emit (Level => Level_Critical, Message => Message, Fields => Fields);
   end Critical;

end ChronAda;
