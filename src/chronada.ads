--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Główny, publiczny interfejs biblioteki ChronAda.
--                    Udostępnia liczbowe poziomy logowania (0 .. 100),
--                    pola kontekstowe (w tym wrażliwe), hierarchiczne loggery,
--                    kontrolę wyjścia (Verbose, Mute/Unmute, Focus), tryby
--                    pracy (dev/test/prod/simulation_prod), logowanie wyjątków
--                    oraz wbudowany bufor testowy Memory_Sink.
--  ============================================================================
--  PATH:             src/chronada.ads
--  CREATED:          2026-12-16
--  ============================================================================

with Ada.Exceptions;
with GNAT.Source_Info;
private with Ada.Containers.Vectors;
private with Ada.Strings.Unbounded;

package ChronAda is
   pragma SPARK_Mode (On);

   --  =========================================================================
   --  SEKCJA DEFINICJI
   --  =========================================================================

   type Level_Type is range 0 .. 100;

   Level_Trace    : constant Level_Type := 10;
   Level_Debug    : constant Level_Type := 20;
   Level_Info     : constant Level_Type := 30;
   Level_Warn     : constant Level_Type := 40;
   Level_Error    : constant Level_Type := 50;
   Level_Critical : constant Level_Type := 60;
   Level_Fatal    : constant Level_Type := Level_Critical;

   --  Gotowe profile pracy aplikacji.
   type Mode_Type is (Mode_Dev, Mode_Test, Mode_Prod, Mode_Simulation_Prod);

   type Color_Mode_Type is (Color_Auto, Color_Always, Color_Never);

   type Async_Overflow_Policy is (Overflow_Drop_Newest, Overflow_Block);

   subtype Memory_Capacity is Positive range 1 .. 100_000;
   Default_Memory_Capacity : constant Memory_Capacity := 1_000;

   type Field_Kind_Type is (Field_String, Field_Integer, Field_Boolean, Field_Float);

   type Field_Type is private;
   type Field_Array is array (Positive range <>) of Field_Type;
   No_Fields : constant Field_Array;

   type Logger_Type is tagged private;

   --  =========================================================================
   --  KONSTRUKTORY I AKCESORY PÓL KONTEKSTOWYCH
   --  =========================================================================

   function KV (Key : in String; Value : in String) return Field_Type;

   function KV_Int (Key : in String; Value : in Long_Long_Integer) return Field_Type;

   function KV_Bool (Key : in String; Value : in Boolean) return Field_Type;

   function KV_Float (Key : in String; Value : in Long_Float) return Field_Type;

   function Kind_Of (Field : in Field_Type) return Field_Kind_Type;

   function Secret (Key : in String; Value : in String) return Field_Type;

   function Key_Of (Field : in Field_Type) return String;

   function Value_Of (Field : in Field_Type) return String;

   function Is_Sensitive (Field : in Field_Type) return Boolean;

   --  =========================================================================
   --  ZARZĄDZANIE SESJĄ, TRYBAMI I KONFIGURACJĄ GLOBALNĄ
   --  =========================================================================

   procedure Init
     (Log_Dir     : in String     := "logs";
      Min_Level   : in Level_Type := Level_Info;
      Use_Colors  : in Boolean    := True;
      Use_Console : in Boolean    := True;
      Use_Memory  : in Boolean    := False);

   procedure Shutdown;

   procedure Flush;

   --  Awaryjne zamknięcie sesji ze znacznikiem (crashed) bez ryzyka deadlocka.
   procedure Crash_Shutdown (Reason : in String := "");

   function Current_Run_Id return String
     with Volatile_Function, SPARK_Mode => Off;

   function Had_Previous_Crash return Boolean
     with Volatile_Function;

   procedure Set_Max_Message_Length (Max_Length : in Natural);

   procedure Set_Max_Field_Value_Length (Max_Length : in Natural);

   procedure Set_Auto_Mask_Keys (Enabled : in Boolean);

   procedure Add_Sensitive_Key (Key : in String);

   procedure Set_Rate_Limit
     (Max_Per_Window    : in Natural;
      Window_Ms         : in Positive   := 1_000;
      Bypass_From_Level : in Level_Type := Level_Critical);

   procedure Set_Dedup_Window (Window_Ms : in Natural);

   procedure Reset_Limiter;

   function Dropped_By_Limiter return Natural
     with Volatile_Function;

   procedure Set_Async_Mode (Enabled : in Boolean);

   function Is_Async_Mode return Boolean
     with Volatile_Function;

   function Async_Queue_Depth return Natural
     with Volatile_Function;

   procedure Set_Async_Overflow_Policy (Policy : in Async_Overflow_Policy);

   procedure Set_Flush_Interval_Ms (Interval_Ms : in Natural);

   function Async_Dropped_Overflow return Natural
     with Volatile_Function;

   type Log_Hook_Access is access procedure
     (Level       : in Level_Type;
      Logger_Name : in String;
      Message     : in String);

   procedure Register_Level
     (Level : in Level_Type;
      Name  : in String);

   procedure Reset_Custom_Levels;

   function Stats_Report return String
     with Volatile_Function, SPARK_Mode => Off;

   function Emitted_Count return Natural
     with Volatile_Function;

   function Dropped_Sampling_Count return Natural
     with Volatile_Function;

   function Sink_Error_Count return Natural
     with Volatile_Function;

   procedure Reset_Stats;

   procedure Set_Sampling
     (Every_N     : in Positive   := 1;
      Up_To_Level : in Level_Type := Level_Debug);

   procedure Reset_Sampling;

   procedure Set_Request_Id (Id : in String);

   procedure Clear_Request_Id;

   function Current_Request_Id return String
     with Volatile_Function, SPARK_Mode => Off;

   procedure Set_Hook (Hook : in Log_Hook_Access)
     with SPARK_Mode => Off;

   procedure Clear_Hook
     with SPARK_Mode => Off;

   procedure Compress_Archive
     (Log_Dir         : in  String;
      Older_Than_Days : in  Natural := 0;
      Archived_Count  : out Natural;
      Ok              : out Boolean);

   procedure Compress_Archive_Async
     (Log_Dir         : in String;
      Older_Than_Days : in Natural := 0);

   type Alert_Hook_Access is access procedure
     (Count     : in Natural;
      Window_Ms : in Positive;
      Min_Level : in Level_Type);

   type Archive_Format_Type is (Archive_Tgz, Archive_Zst);

   procedure Set_Flight_Recorder
     (Capacity      : in Natural;
      Trigger_Level : in Level_Type := Level_Error);

   function Flight_Recorder_Count return Natural
     with Volatile_Function;

   procedure Set_Hash_Chaining (Enabled : in Boolean);

   function Is_Hash_Chaining_Enabled return Boolean
     with Volatile_Function;

   procedure Reset_Hash_Chain;

   procedure Configure_Alert
     (Threshold : in Natural;
      Window_Ms : in Positive          := 10_000;
      Min_Level : in Level_Type        := Level_Error;
      Hook      : in Alert_Hook_Access := null)
     with SPARK_Mode => Off;

   procedure Clear_Alert_Hook
     with SPARK_Mode => Off;

   function Alerts_Fired_Count return Natural
     with Volatile_Function;

   procedure Set_Archive_Format (Format : in Archive_Format_Type);

   function Current_Archive_Format return Archive_Format_Type
     with Volatile_Function;

   procedure Enforce_Disk_Quota
     (Log_Dir       : in  String;
      Max_Bytes     : in  Long_Long_Integer;
      Deleted_Count : out Natural);

   --  Ładuje konfigurację TOML (w razie błędu stosuje bezpieczny fallback).
   procedure Load_Config (Path : in String)
     with SPARK_Mode => Off;

   procedure Load_Config
     (Path : in  String;
      Ok   : out Boolean)
     with SPARK_Mode => Off;

   procedure Reload_Config_If_Changed
     (Reloaded : out Boolean;
      Ok       : out Boolean)
     with SPARK_Mode => Off;

   procedure Set_Mode (Mode : in Mode_Type);

   function Current_Mode return Mode_Type
     with Volatile_Function;

   procedure Set_Level (Min_Level : in Level_Type);

   function Current_Level return Level_Type
     with Volatile_Function;

   procedure Set_Console_Enabled (Enabled : in Boolean);

   procedure Set_Color_Mode (Mode : in Color_Mode_Type);

   function Current_Color_Mode return Color_Mode_Type
     with Volatile_Function;

   procedure Set_Errors_To_Stderr (Enabled : in Boolean);

   procedure Apply_Env_Level
     with SPARK_Mode => Off;

   procedure Apply_Level_Spec (Spec : in String)
     with SPARK_Mode => Off;

   procedure Set_Time_Fraction (Enabled : in Boolean);

   --  =========================================================================
   --  KONTROLA WYJŚCIA: VERBOSE, MUTE / UNMUTE, FOCUS
   --  =========================================================================

   procedure Set_Verbose (Enabled : in Boolean);

   function Current_Verbose return Boolean
     with Volatile_Function;

   procedure Mute (Name : in String);

   procedure Unmute (Name : in String);

   function Is_Muted (Name : in String) return Boolean
     with Volatile_Function, SPARK_Mode => Off;

   procedure Focus
     (Name           : in String;
      Allow_Critical : in Boolean := True);

   procedure Clear_Focus;

   function Is_Focused return Boolean
     with Volatile_Function;

   function Focus_Target return String
     with Volatile_Function;

   --  =========================================================================
   --  HIERARCHIA LOGGERÓW (GAŁĘZIE)
   --  =========================================================================

   function Get (Name : in String) return Logger_Type;

   function Name_Of (Self : in Logger_Type) return String;

   --  Tworzy logger potomny z przyklejonymi polami kontekstowymi.
   function With_Fields
     (Self   : in Logger_Type;
      Fields : in Field_Array) return Logger_Type
     with SPARK_Mode => Off;

   --  Sprawdza, czy wpis na poziomie Level przeszedlby filtr (Focus/Mute/Level).
   function Is_Enabled
     (Self  : in Logger_Type;
      Level : in Level_Type) return Boolean
     with Volatile_Function, SPARK_Mode => Off;

   procedure Set_Level
     (Self      : in Logger_Type;
      Min_Level : in Level_Type);

   procedure Reset_Level (Self : in Logger_Type);

   function Effective_Level (Self : in Logger_Type) return Level_Type
     with Volatile_Function, SPARK_Mode => Off;

   procedure Reset_All_Branch_Levels;

   procedure Set_Verbose
     (Self    : in Logger_Type;
      Enabled : in Boolean);

   procedure Reset_Verbose (Self : in Logger_Type);

   function Effective_Verbose (Self : in Logger_Type) return Boolean
     with Volatile_Function, SPARK_Mode => Off;

   procedure Mute (Self : in Logger_Type);

   procedure Unmute (Self : in Logger_Type);

   function Is_Muted (Self : in Logger_Type) return Boolean
     with Volatile_Function, SPARK_Mode => Off;

   procedure Focus
     (Self           : in Logger_Type;
      Allow_Critical : in Boolean := True);

   procedure Emit
     (Self        : in Logger_Type;
      Level       : in Level_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Trace
     (Self        : in Logger_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Debug
     (Self        : in Logger_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Info
     (Self        : in Logger_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Info_Once
     (Self        : in Logger_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Warn_Once
     (Self        : in Logger_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Warn_If
     (Self        : in Logger_Type;
      Condition   : in Boolean;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Error_If
     (Self        : in Logger_Type;
      Condition   : in Boolean;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Warn
     (Self        : in Logger_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Error
     (Self        : in Logger_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Critical
     (Self        : in Logger_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Fatal
     (Self        : in Logger_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Log_Exception
     (Self         : in Logger_Type;
      E            : in Ada.Exceptions.Exception_Occurrence;
      Message      : in String      := "";
      Level        : in Level_Type  := Level_Error;
      Fields       : in Field_Array := No_Fields;
      Include_Info : in Boolean     := False;
      Verbose      : in Boolean     := False;
      Source_File  : in String      := GNAT.Source_Info.File;
      Source_Line  : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   --  =========================================================================
   --  GLOBALNE WYWOŁANIA LOGOWANIA (ROOT)
   --  =========================================================================

   procedure Emit
     (Level       : in Level_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   function Is_Enabled (Level : in Level_Type) return Boolean
     with Volatile_Function, SPARK_Mode => Off;

   procedure Reset_Once;

   procedure Info_Once
     (Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Warn_Once
     (Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Warn_If
     (Condition   : in Boolean;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Error_If
     (Condition   : in Boolean;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Trace
     (Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Debug
     (Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Info
     (Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Warn
     (Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Error
     (Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Critical
     (Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   procedure Fatal
     (Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) renames Critical;

   procedure Log_Exception
     (E            : in Ada.Exceptions.Exception_Occurrence;
      Message      : in String      := "";
      Level        : in Level_Type  := Level_Error;
      Fields       : in Field_Array := No_Fields;
      Include_Info : in Boolean     := False;
      Verbose      : in Boolean     := False;
      Source_File  : in String      := GNAT.Source_Info.File;
      Source_Line  : in Positive    := GNAT.Source_Info.Line)
     with SPARK_Mode => Off;

   --  =========================================================================
   --  API TESTOWE (WBUDOWANY MEMORY_SINK)
   --  =========================================================================

   procedure Set_Memory_Sink
     (Enabled     : in Boolean;
      Max_Entries : in Memory_Capacity := Default_Memory_Capacity);

   procedure Clear;

   function Count return Natural
     with Volatile_Function;

   function Count (Level : in Level_Type) return Natural
     with Volatile_Function;

   function Memory_Dropped_Count return Natural
     with Volatile_Function;

   function Contains (Substring : in String) return Boolean
     with Volatile_Function;

   function Contains
     (Level       : in Level_Type;
      Substring   : in String;
      Exact_Level : in Boolean := True) return Boolean
     with Volatile_Function;

private
   pragma SPARK_Mode (Off);

   type Field_Type is record
      Key       : Ada.Strings.Unbounded.Unbounded_String;
      Value     : Ada.Strings.Unbounded.Unbounded_String;
      Kind      : Field_Kind_Type := Field_String;
      Sensitive : Boolean         := False;
   end record;

   package Bound_Field_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Field_Type);

   No_Fields : constant Field_Array (1 .. 0) := [others => <>];

   type Logger_Type is tagged record
      Name   : Ada.Strings.Unbounded.Unbounded_String;
      Bounds : Bound_Field_Vectors.Vector;
   end record;

end ChronAda;
