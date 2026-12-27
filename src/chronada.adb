--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja głównego interfejsu biblioteki ChronAda.
--                    Łączy konstruktory pól, hierarchiczne loggery,
--                    dyspozytor ChronAda.IO oraz wbudowane API Memory_Sink.
--  ============================================================================
--  PATH:             src/chronada.adb
--  CREATED:          2026-12-16
--  ============================================================================

with ChronAda.Hierarchy;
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
   --  ZARZĄDZANIE SESJĄ I KONFIGURACJĄ GLOBALNĄ
   --  =========================================================================

   procedure Init
     (Log_Dir     : in String     := "logs";
      Min_Level   : in Level_Type := Level_Info;
      Use_Colors  : in Boolean    := True;
      Use_Console : in Boolean    := True;
      Use_Memory  : in Boolean    := False) is
   begin
      ChronAda.IO.Open_Session
        (Log_Dir     => Log_Dir,
         Min_Level   => Min_Level,
         Use_Colors  => Use_Colors,
         Use_Console => Use_Console,
         Use_Memory  => Use_Memory);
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

   procedure Set_Console_Enabled (Enabled : in Boolean) is
   begin
      ChronAda.IO.Set_Console_Enabled (Enabled => Enabled);
   end Set_Console_Enabled;

   --  =========================================================================
   --  HIERARCHIA LOGGERÓW (GAŁĘZIE)
   --  =========================================================================

   function Get (Name : in String) return Logger_Type is
   begin
      return (Name => To_Unbounded_String (ChronAda.Hierarchy.Normalize_Name (Name)));
   end Get;

   function Name_Of (Self : in Logger_Type) return String is
   begin
      return To_String (Self.Name);
   end Name_Of;

   procedure Set_Level
     (Self      : in Logger_Type;
      Min_Level : in Level_Type) is
   begin
      ChronAda.Hierarchy.Set_Branch_Level (To_String (Self.Name), Min_Level);
   end Set_Level;

   procedure Reset_Level (Self : in Logger_Type) is
   begin
      ChronAda.Hierarchy.Reset_Branch_Level (To_String (Self.Name));
   end Reset_Level;

   function Effective_Level (Self : in Logger_Type) return Level_Type is
   begin
      return ChronAda.Hierarchy.Effective_Level (To_String (Self.Name));
   end Effective_Level;

   procedure Reset_All_Branch_Levels is
   begin
      ChronAda.Hierarchy.Clear_Branches;
   end Reset_All_Branch_Levels;

   procedure Emit
     (Self    : in Logger_Type;
      Level   : in Level_Type;
      Message : in String;
      Fields  : in Field_Array := No_Fields) is
   begin
      ChronAda.IO.Write_Entry
        (Level       => Level,
         Message     => Message,
         Fields      => Fields,
         Logger_Name => To_String (Self.Name));
   end Emit;

   procedure Trace
     (Self    : in Logger_Type;
      Message : in String;
      Fields  : in Field_Array := No_Fields) is
   begin
      Self.Emit (Level => Level_Trace, Message => Message, Fields => Fields);
   end Trace;

   procedure Debug
     (Self    : in Logger_Type;
      Message : in String;
      Fields  : in Field_Array := No_Fields) is
   begin
      Self.Emit (Level => Level_Debug, Message => Message, Fields => Fields);
   end Debug;

   procedure Info
     (Self    : in Logger_Type;
      Message : in String;
      Fields  : in Field_Array := No_Fields) is
   begin
      Self.Emit (Level => Level_Info, Message => Message, Fields => Fields);
   end Info;

   procedure Warn
     (Self    : in Logger_Type;
      Message : in String;
      Fields  : in Field_Array := No_Fields) is
   begin
      Self.Emit (Level => Level_Warn, Message => Message, Fields => Fields);
   end Warn;

   procedure Error
     (Self    : in Logger_Type;
      Message : in String;
      Fields  : in Field_Array := No_Fields) is
   begin
      Self.Emit (Level => Level_Error, Message => Message, Fields => Fields);
   end Error;

   procedure Critical
     (Self    : in Logger_Type;
      Message : in String;
      Fields  : in Field_Array := No_Fields) is
   begin
      Self.Emit (Level => Level_Critical, Message => Message, Fields => Fields);
   end Critical;

   procedure Fatal
     (Self    : in Logger_Type;
      Message : in String;
      Fields  : in Field_Array := No_Fields) is
   begin
      Self.Critical (Message => Message, Fields => Fields);
   end Fatal;

   --  =========================================================================
   --  GLOBALNE WYWOŁANIA LOGOWANIA (ROOT)
   --  =========================================================================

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

   --  =========================================================================
   --  API TESTOWE (WBUDOWANY MEMORY_SINK)
   --  =========================================================================

   procedure Set_Memory_Sink
     (Enabled     : in Boolean;
      Max_Entries : in Memory_Capacity := Default_Memory_Capacity) is
   begin
      ChronAda.IO.Set_Memory_Sink (Enabled => Enabled, Max_Entries => Max_Entries);
   end Set_Memory_Sink;

   procedure Clear is
   begin
      ChronAda.IO.Clear_Memory;
   end Clear;

   function Count return Natural is
   begin
      return ChronAda.IO.Memory_Count;
   end Count;

   function Count (Level : in Level_Type) return Natural is
   begin
      return ChronAda.IO.Memory_Count (Level => Level);
   end Count;

   function Memory_Dropped_Count return Natural is
   begin
      return ChronAda.IO.Memory_Dropped_Count;
   end Memory_Dropped_Count;

   function Contains (Substring : in String) return Boolean is
   begin
      return ChronAda.IO.Memory_Contains (Substring => Substring);
   end Contains;

   function Contains
     (Level       : in Level_Type;
      Substring   : in String;
      Exact_Level : in Boolean := True) return Boolean is
   begin
      return ChronAda.IO.Memory_Contains
        (Level       => Level,
         Substring   => Substring,
         Exact_Level => Exact_Level);
   end Contains;

end ChronAda;
