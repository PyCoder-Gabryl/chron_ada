--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Interfejs sinków docelowych (Sink_Interface) oraz gotowe
--                    implementacje Console_Sink (ANSI), File_Sink (bieżąca
--                    sesja w logs/, archiwum w logs/archive/YYYY/MM/DD/,
--                    mirror_errors, file_prefix = nazwa programu, wieloformat
--                    plain/json/logfmt, rotacja .001, retencja), Null_Sink
--                    oraz Memory_Sink (bufor FIFO thread-safe).
--  ============================================================================
--  PATH:             src/driver/chronada-sinks.ads
--  CREATED:          2026-12-27
--  ============================================================================

with Ada.Calendar;
with Ada.Containers.Doubly_Linked_Lists;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with ChronAda.Formatters;
with ChronAda.Records;

package ChronAda.Sinks is
   pragma SPARK_Mode (Off);

   --  =========================================================================
   --  INTERFEJS BAZOWY
   --  =========================================================================

   type Sink_Interface is limited interface;

   procedure Write
     (Self : in out Sink_Interface;
      Rec  : in     ChronAda.Records.Log_Record) is abstract;

   procedure Flush (Self : in out Sink_Interface) is abstract;

   procedure Close (Self : in out Sink_Interface) is abstract;

   type Sink_Access is access all Sink_Interface'Class;

   --  =========================================================================
   --  KONFIGURACJA PLIKÓW (UKŁAD logs/ + archive/, MIRROR BŁĘDÓW, ROTACJA)
   --  =========================================================================

   type File_Format_Type is (Format_Plain, Format_Json, Format_Logfmt);

   type Format_Flags is array (File_Format_Type) of Boolean;

   Default_Formats : constant Format_Flags := [Format_Plain => True, others => False];

   type Start_Mode_Type is (On_Start_New_File, On_Start_Append_Daily);

   type Level_Bucket_Type is
     (Bucket_All,
      Bucket_Trace,
      Bucket_Debug,
      Bucket_Info,
      Bucket_Warn,
      Bucket_Error,
      Bucket_Critical,
      Bucket_Custom);

   Max_Mirror_Rules : constant Positive := 8;

   type Mirror_Rule is record
      Active : Boolean                              := False;
      Level  : Level_Type                           := Level_Info;
      Suffix : Ada.Strings.Unbounded.Unbounded_String :=
        Ada.Strings.Unbounded.Null_Unbounded_String;
   end record;

   type Mirror_Rule_Array is array (1 .. Max_Mirror_Rules) of Mirror_Rule;

   No_Mirror_Rules : constant Mirror_Rule_Array := [others => <>];

   type File_Options is record
      Formats             : Format_Flags := Default_Formats;
      On_Start            : Start_Mode_Type := On_Start_New_File;
      Split_By_Level      : Boolean := False;
      Mirror_Errors       : Boolean := True;
      Use_Program_Prefix  : Boolean := True;
      File_Prefix         : Ada.Strings.Unbounded.Unbounded_String :=
        Ada.Strings.Unbounded.Null_Unbounded_String;
      Max_File_Size_Bytes : Natural := 0;  --  0 = rotacja po rozmiarze wyłączona
      Rotate_Daily        : Boolean := True;
      Retention_Days      : Natural := 0;  --  0 = retencja wyłączona
      Flush_Every_N       : Positive          := 1; --  1 = natychmiastowy Flush
      Mirror_Levels       : Mirror_Rule_Array := No_Mirror_Rules;
   end record;

   --  =========================================================================
   --  CONSOLE_SINK (kolorowy wypis ANSI na stdout)
   --  =========================================================================

   type Console_Sink is limited new Sink_Interface with private;

   procedure Set_Colors
     (Self       : in out Console_Sink;
      Use_Colors : in     Boolean);

   procedure Set_Color_Mode
     (Self : in out Console_Sink;
      Mode : in     Color_Mode_Type);

   function Get_Color_Mode (Self : in Console_Sink) return Color_Mode_Type;

   procedure Set_Errors_To_Stderr
     (Self    : in out Console_Sink;
      Enabled : in     Boolean);

   function Get_Errors_To_Stderr (Self : in Console_Sink) return Boolean;

   procedure Set_Time_Fraction
     (Self    : in out Console_Sink;
      Enabled : in     Boolean);

   overriding procedure Write
     (Self : in out Console_Sink;
      Rec  : in     ChronAda.Records.Log_Record);

   overriding procedure Flush (Self : in out Console_Sink);

   overriding procedure Close (Self : in out Console_Sink);

   --  =========================================================================
   --  FILE_SINK (aktywne w logs/, stare w logs/archive/YYYY/MM/DD/)
   --  =========================================================================

   type File_Sink is limited new Sink_Interface with private;

   procedure Set_Options
     (Self    : in out File_Sink;
      Options : in     File_Options);

   function Get_Options (Self : in File_Sink) return File_Options;

   procedure Set_Run_Id
     (Self   : in out File_Sink;
      Run_Id : in     String);

   function Get_Run_Id (Self : in File_Sink) return String;

   procedure Close_Crashed
     (Self   : in out File_Sink;
      Reason : in     String := "");

   procedure Open
     (Self    : in out File_Sink;
      Log_Dir : in     String;
      Stamp   : in     Ada.Calendar.Time := Ada.Calendar.Clock);

   function Is_Open (Self : in File_Sink) return Boolean;

   function Current_Path (Self : in File_Sink) return String;

   procedure Set_Time_Fraction
     (Self    : in out File_Sink;
      Enabled : in     Boolean);

   overriding procedure Write
     (Self : in out File_Sink;
      Rec  : in     ChronAda.Records.Log_Record);

   overriding procedure Flush (Self : in out File_Sink);

   overriding procedure Close (Self : in out File_Sink);

   --  =========================================================================
   --  NULL_SINK (całkowite wyciszenie, zero I/O i alokacji)
   --  =========================================================================

   type Null_Sink is limited new Sink_Interface with null record;

   overriding procedure Write
     (Self : in out Null_Sink;
      Rec  : in     ChronAda.Records.Log_Record);

   overriding procedure Flush (Self : in out Null_Sink);

   overriding procedure Close (Self : in out Null_Sink);

   --  =========================================================================
   --  MEMORY_SINK (chroniony bufor FIFO o ograniczonym rozmiarze)
   --  =========================================================================

   type Memory_Sink is limited new Sink_Interface with private;

   procedure Set_Capacity
     (Self        : in out Memory_Sink;
      Max_Entries : in     Memory_Capacity);

   procedure Set_Time_Fraction
     (Self    : in out Memory_Sink;
      Enabled : in     Boolean);

   procedure Clear (Self : in out Memory_Sink);

   function Count (Self : in Memory_Sink) return Natural;

   function Count
     (Self  : in Memory_Sink;
      Level : in Level_Type) return Natural;

   function Dropped_Count (Self : in Memory_Sink) return Natural;

   function Contains
     (Self      : in Memory_Sink;
      Substring : in String) return Boolean;

   function Contains
     (Self        : in Memory_Sink;
      Level       : in Level_Type;
      Substring   : in String;
      Exact_Level : in Boolean := True) return Boolean;

   overriding procedure Write
     (Self : in out Memory_Sink;
      Rec  : in     ChronAda.Records.Log_Record);

   overriding procedure Flush (Self : in out Memory_Sink);

   overriding procedure Close (Self : in out Memory_Sink);

private

   type Stored_Entry is record
      Level : Level_Type := Level_Info;
      Line  : Ada.Strings.Unbounded.Unbounded_String;
   end record;

   package Entry_Lists is new Ada.Containers.Doubly_Linked_Lists
     (Element_Type => Stored_Entry);

   protected type Memory_Buffer is
      procedure Configure (Max_Entries : in Memory_Capacity);
      procedure Push (Level : in Level_Type; Line : in String);
      procedure Reset;
      function Total return Natural;
      function Count_Level (Level : in Level_Type) return Natural;
      function Dropped return Natural;
      function Has_Text (Substring : in String) return Boolean;
      function Has_Level_Text
        (Level       : in Level_Type;
         Substring   : in String;
         Exact_Level : in Boolean) return Boolean;
   private
      Capacity : Memory_Capacity := Default_Memory_Capacity;
      Evicted  : Natural         := 0;
      Items    : Entry_Lists.List;
   end Memory_Buffer;

   type File_Slot is limited record
      File          : Ada.Text_IO.File_Type;
      Opened        : Boolean := False;
      File_Path     : Ada.Strings.Unbounded.Unbounded_String;
      Bytes_Written : Natural := 0;
      Pending_Flush : Natural := 0;
   end record;

   type Slot_Matrix is array (File_Format_Type, Level_Bucket_Type) of File_Slot;
   type Mirror_Slot_Matrix is array (File_Format_Type, 1 .. Max_Mirror_Rules) of File_Slot;

   type Console_Sink is limited new Sink_Interface with record
      Color_Mode       : Color_Mode_Type := Color_Auto;
      Errors_To_Stderr : Boolean         := False;
      Formatter        : ChronAda.Formatters.Plain_Formatter;
   end record;

   type File_Sink is limited new Sink_Interface with record
      Options        : File_Options;
      Log_Dir        : Ada.Strings.Unbounded.Unbounded_String;
      Session_Active : Boolean := False;
      Active_Date    : String (1 .. 10) := "0000-00-00";
      Primary_Path   : Ada.Strings.Unbounded.Unbounded_String;
      Run_Id         : Ada.Strings.Unbounded.Unbounded_String;
      Plain_Fmt      : ChronAda.Formatters.Plain_Formatter;
      Json_Fmt       : ChronAda.Formatters.Json_Formatter;
      Logfmt_Fmt     : ChronAda.Formatters.Logfmt_Formatter;
      Slots          : Slot_Matrix;
      Mirror_Slots   : Mirror_Slot_Matrix;
   end record;

   type Memory_Sink is limited new Sink_Interface with record
      Buffer    : Memory_Buffer;
      Formatter : ChronAda.Formatters.Plain_Formatter;
   end record;

end ChronAda.Sinks;
