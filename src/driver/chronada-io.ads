--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Wewnętrzny dyspozytor I/O dla ChronAda.
--                    Łączy hierarchiczne filtrowanie (Focus, Mute, poziomy),
--                    tryby pracy, metadane Verbose, synchronizację wątkową,
--                    domyślne sinki (Console, File, Memory) oraz sinki własne.
--  ============================================================================
--  PATH:             src/driver/chronada-io.ads
--  CREATED:          2026-12-16
--  ============================================================================

with ChronAda.Sinks;

package ChronAda.IO is
   pragma SPARK_Mode (Off);

   --  =========================================================================
   --  SESJA, TRYBY I POZIOMY
   --  =========================================================================

   procedure Open_Session
     (Log_Dir     : in String;
      Min_Level   : in Level_Type;
      Use_Colors  : in Boolean;
      Use_Console : in Boolean := True;
      Use_Memory  : in Boolean := False);

   procedure Close_Session;

   procedure Flush;

   procedure Crash_Shutdown (Reason : in String := "");

   function Current_Run_Id return String;

   function Had_Previous_Crash return Boolean;

   function Previous_Crash_Details return String;

   function Current_Log_Path return String;

   procedure Set_Async_Mode (Enabled : in Boolean);

   function Is_Async_Mode return Boolean;

   function Async_Queue_Depth return Natural;

   procedure Set_Async_Overflow_Policy (Policy : in Async_Overflow_Policy);

   function Get_Async_Overflow_Policy return Async_Overflow_Policy;

   procedure Set_Flush_Interval_Ms (Interval_Ms : in Natural);

   function Get_Flush_Interval_Ms return Natural;

   function Async_Dropped_Overflow return Natural;

   procedure Set_Mode (Mode : in Mode_Type);

   function Get_Mode return Mode_Type;

   procedure Set_Min_Level (Min_Level : in Level_Type);

   function Get_Min_Level return Level_Type;

   procedure Set_Console_Enabled (Enabled : in Boolean);

   procedure Set_Color_Mode (Mode : in Color_Mode_Type);

   function Get_Color_Mode return Color_Mode_Type;

   procedure Set_Errors_To_Stderr (Enabled : in Boolean);

   function Get_Errors_To_Stderr return Boolean;

   procedure Set_Time_Fraction (Enabled : in Boolean);

   procedure Set_File_Options (Options : in ChronAda.Sinks.File_Options);

   function Get_File_Options return ChronAda.Sinks.File_Options;

   --  =========================================================================
   --  VERBOSE, MUTE / UNMUTE ORAZ FOCUS
   --  =========================================================================

   procedure Set_Root_Verbose (Enabled : in Boolean);

   function Get_Root_Verbose return Boolean;

   procedure Set_Branch_Verbose
     (Name    : in String;
      Enabled : in Boolean);

   procedure Reset_Branch_Verbose (Name : in String);

   function Effective_Verbose
     (Name         : in String;
      Call_Verbose : in Boolean := False) return Boolean;

   procedure Mute_Branch (Name : in String);

   procedure Unmute_Branch (Name : in String);

   function Is_Muted (Name : in String) return Boolean;

   procedure Set_Focus
     (Name           : in String;
      Allow_Critical : in Boolean := True);

   procedure Clear_Focus;

   function Is_Focused return Boolean;

   function Focus_Target return String;

   --  =========================================================================
   --  WBUDOWANY MEMORY_SINK (API TESTOWE)
   --  =========================================================================

   procedure Set_Memory_Sink
     (Enabled     : in Boolean;
      Max_Entries : in Memory_Capacity := Default_Memory_Capacity);

   procedure Clear_Memory;

   function Memory_Count return Natural;

   function Memory_Count (Level : in Level_Type) return Natural;

   function Memory_Dropped_Count return Natural;

   function Memory_Contains (Substring : in String) return Boolean;

   function Memory_Contains
     (Level       : in Level_Type;
      Substring   : in String;
      Exact_Level : in Boolean := True) return Boolean;

   --  =========================================================================
   --  DODATKOWE SINKI I ZAPIS
   --  =========================================================================

   procedure Register_Sink (Sink : in ChronAda.Sinks.Sink_Access);

   procedure Clear_Extra_Sinks;

   procedure Write_Entry
     (Level       : in Level_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Logger_Name : in String      := "";
      Verbose     : in Boolean     := False;
      Source      : in String      := "");

end ChronAda.IO;
