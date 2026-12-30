--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja głównego interfejsu biblioteki ChronAda.
--                    Łączy konstruktory pól, hierarchiczne loggery,
--                    kontrolę wyjścia (Verbose, Mute/Unmute, Focus),
--                    tryby pracy, logowanie wyjątków oraz API Memory_Sink.
--  ============================================================================
--  PATH:             src/chronada.adb
--  CREATED:          2026-12-16
--  ============================================================================

with Ada.Long_Float_Text_IO;
with Ada.Unchecked_Conversion;
with ChronAda.Archive;
with ChronAda.Config;
with ChronAda.Diagnostics;
with ChronAda.Extensions;
with ChronAda.Hierarchy;
with ChronAda.Limiter;
with ChronAda.Safety;
with ChronAda.IO;

package body ChronAda is
   pragma SPARK_Mode (Off);

   use Ada.Strings.Unbounded;

   --  Deklaracje zapowiadające procedur pomocniczych wymagane przez -gnatys.
   function Format_Source (File : in String; Line : in Positive) return String;
   function Format_Float_Json (Value : in Long_Float) return String;
   function Merge_Fields
     (Self        : in Logger_Type;
      Call_Fields : in Field_Array) return Field_Array;
   procedure Emit_Exception_Internal
     (Logger_Name  : in String;
      E            : in Ada.Exceptions.Exception_Occurrence;
      Message      : in String;
      Level        : in Level_Type;
      Fields       : in Field_Array;
      Include_Info : in Boolean;
      Verbose      : in Boolean;
      Source_File  : in String;
      Source_Line  : in Positive);

   --  =========================================================================
   --  POMOCNICZE FUNKCJE WEWNĘTRZNE
   --  =========================================================================

   function Format_Float_Json (Value : in Long_Float) return String is
      Buf   : String (1 .. 64) := [others => ' '];
      First : Positive := Buf'First;
      Last  : Natural  := Buf'Last;
   begin
      if not Value'Valid or else abs Value > 1.0e15 then
         return "0.0";
      end if;

      Ada.Long_Float_Text_IO.Put (To => Buf, Item => Value, Aft => 4, Exp => 0);
      while First <= Buf'Last and then Buf (First) = ' ' loop
         First := First + 1;
      end loop;
      while Last > First and then Buf (Last) = '0' and then Buf (Last - 1) /= '.' loop
         Last := Last - 1;
      end loop;
      return Buf (First .. Last);
   exception
      when others =>
         return "0.0";
   end Format_Float_Json;

   function Merge_Fields
     (Self        : in Logger_Type;
      Call_Fields : in Field_Array) return Field_Array
   is
      Bound_Len : constant Natural := Natural (Self.Bounds.Length);
   begin
      if Bound_Len = 0 then
         return Call_Fields;
      end if;

      declare
         Merged : Field_Array (1 .. Bound_Len + Call_Fields'Length);
         Idx    : Positive := 1;
      begin
         for Field of Self.Bounds loop
            Merged (Idx) := Field;
            Idx := Idx + 1;
         end loop;
         if Call_Fields'Length > 0 then
            Merged (Bound_Len + 1 .. Merged'Last) := Call_Fields;
         end if;
         return Merged;
      end;
   end Merge_Fields;

   function Format_Source (File : in String; Line : in Positive) return String is
      Img : constant String := Positive'Image (Line);
   begin
      if File'Length = 0 then
         return "";
      end if;
      return File & ":" & Img (Img'First + 1 .. Img'Last);
   end Format_Source;

   procedure Emit_Exception_Internal
     (Logger_Name  : in String;
      E            : in Ada.Exceptions.Exception_Occurrence;
      Message      : in String;
      Level        : in Level_Type;
      Fields       : in Field_Array;
      Include_Info : in Boolean;
      Verbose      : in Boolean;
      Source_File  : in String;
      Source_Line  : in Positive)
   is
      Use_Info   : constant Boolean := Include_Info or else Verbose;
      Extra_Size : constant Natural := (if Use_Info then 3 else 2);
      All_Fields : Field_Array (1 .. Extra_Size + Fields'Length);
      Final_Msg  : constant String  :=
        (if Message'Length > 0 then Message
         else Ada.Exceptions.Exception_Name (E) & ": " & Ada.Exceptions.Exception_Message (E));
   begin
      All_Fields (1) := KV ("exception", Ada.Exceptions.Exception_Name (E));
      All_Fields (2) := KV ("exc_msg", Ada.Exceptions.Exception_Message (E));

      if Use_Info then
         All_Fields (3) := KV ("exc_info", Ada.Exceptions.Exception_Information (E));
      end if;

      if Fields'Length > 0 then
         All_Fields (Extra_Size + 1 .. All_Fields'Last) := Fields;
      end if;

      ChronAda.IO.Write_Entry
        (Level       => Level,
         Message     => Final_Msg,
         Fields      => All_Fields,
         Logger_Name => Logger_Name,
         Verbose     => Verbose,
         Source      => Format_Source (Source_File, Source_Line));
   end Emit_Exception_Internal;

   --  =========================================================================
   --  KONSTRUKTORY I AKCESORY PÓL KONTEKSTOWYCH
   --  =========================================================================

   function KV (Key : in String; Value : in String) return Field_Type is
   begin
      return
        (Key       => To_Unbounded_String (Key),
         Value     => To_Unbounded_String (Value),
         Kind      => Field_String,
         Sensitive => False);
   end KV;

   function KV_Int (Key : in String; Value : in Long_Long_Integer) return Field_Type is
      Img   : constant String   := Long_Long_Integer'Image (Value);
      First : constant Positive := (if Img (Img'First) = ' ' then Img'First + 1 else Img'First);
   begin
      return
        (Key       => To_Unbounded_String (Key),
         Value     => To_Unbounded_String (Img (First .. Img'Last)),
         Kind      => Field_Integer,
         Sensitive => False);
   end KV_Int;

   function KV_Bool (Key : in String; Value : in Boolean) return Field_Type is
   begin
      return
        (Key       => To_Unbounded_String (Key),
         Value     => To_Unbounded_String (if Value then "true" else "false"),
         Kind      => Field_Boolean,
         Sensitive => False);
   end KV_Bool;

   function KV_Float (Key : in String; Value : in Long_Float) return Field_Type is
   begin
      return
        (Key       => To_Unbounded_String (Key),
         Value     => To_Unbounded_String (Format_Float_Json (Value)),
         Kind      => Field_Float,
         Sensitive => False);
   end KV_Float;

   function Kind_Of (Field : in Field_Type) return Field_Kind_Type is
   begin
      return Field.Kind;
   end Kind_Of;

   function Secret (Key : in String; Value : in String) return Field_Type is
   begin
      return
        (Key       => To_Unbounded_String (Key),
         Value     => To_Unbounded_String (Value),
         Kind      => Field_String,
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
   --  ZARZĄDZANIE SESJĄ, TRYBAMI I KONFIGURACJĄ GLOBALNĄ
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
      ChronAda.Config.Apply_Env_Level;
   end Init;

   procedure Shutdown is
   begin
      ChronAda.IO.Close_Session;
   end Shutdown;

   procedure Flush is
   begin
      ChronAda.IO.Flush;
   end Flush;

   procedure Crash_Shutdown (Reason : in String := "") is
   begin
      ChronAda.IO.Crash_Shutdown (Reason => Reason);
   end Crash_Shutdown;

   function Current_Run_Id return String is
   begin
      return ChronAda.IO.Current_Run_Id;
   end Current_Run_Id;

   function Had_Previous_Crash return Boolean is
   begin
      return ChronAda.IO.Had_Previous_Crash;
   end Had_Previous_Crash;

   procedure Set_Max_Message_Length (Max_Length : in Natural) is
   begin
      ChronAda.Safety.Set_Max_Message_Length (Max_Length);
   end Set_Max_Message_Length;

   procedure Set_Max_Field_Value_Length (Max_Length : in Natural) is
   begin
      ChronAda.Safety.Set_Max_Field_Value_Length (Max_Length);
   end Set_Max_Field_Value_Length;

   procedure Set_Auto_Mask_Keys (Enabled : in Boolean) is
   begin
      ChronAda.Safety.Set_Auto_Mask (Enabled);
   end Set_Auto_Mask_Keys;

   procedure Add_Sensitive_Key (Key : in String) is
   begin
      ChronAda.Safety.Add_Sensitive_Key (Key);
   end Add_Sensitive_Key;

   procedure Set_Rate_Limit
     (Max_Per_Window    : in Natural;
      Window_Ms         : in Positive   := 1_000;
      Bypass_From_Level : in Level_Type := Level_Critical)
   is
      Opts : ChronAda.Limiter.Limiter_Options := ChronAda.Limiter.Get_Options;
   begin
      Opts.Max_Per_Window    := Max_Per_Window;
      Opts.Window_Ms         := Window_Ms;
      Opts.Bypass_From_Level := Bypass_From_Level;
      ChronAda.Limiter.Configure (Opts);
   end Set_Rate_Limit;

   procedure Set_Dedup_Window (Window_Ms : in Natural) is
      Opts : ChronAda.Limiter.Limiter_Options := ChronAda.Limiter.Get_Options;
   begin
      Opts.Dedup_Window_Ms := Window_Ms;
      ChronAda.Limiter.Configure (Opts);
   end Set_Dedup_Window;

   procedure Reset_Limiter is
   begin
      ChronAda.Limiter.Reset;
   end Reset_Limiter;

   function Dropped_By_Limiter return Natural is
   begin
      return ChronAda.Limiter.Total_Dropped;
   end Dropped_By_Limiter;

   procedure Set_Async_Mode (Enabled : in Boolean) is
   begin
      ChronAda.IO.Set_Async_Mode (Enabled);
   end Set_Async_Mode;

   function Is_Async_Mode return Boolean is
   begin
      return ChronAda.IO.Is_Async_Mode;
   end Is_Async_Mode;

   function Async_Queue_Depth return Natural is
   begin
      return ChronAda.IO.Async_Queue_Depth;
   end Async_Queue_Depth;

   procedure Set_Async_Overflow_Policy (Policy : in Async_Overflow_Policy) is
   begin
      ChronAda.IO.Set_Async_Overflow_Policy (Policy);
   end Set_Async_Overflow_Policy;

   procedure Set_Flush_Interval_Ms (Interval_Ms : in Natural) is
   begin
      ChronAda.IO.Set_Flush_Interval_Ms (Interval_Ms);
   end Set_Flush_Interval_Ms;

   function Async_Dropped_Overflow return Natural is
   begin
      return ChronAda.IO.Async_Dropped_Overflow;
   end Async_Dropped_Overflow;

   procedure Register_Level
     (Level : in Level_Type;
      Name  : in String) is
   begin
      ChronAda.Extensions.Register_Level (Level, Name);
   end Register_Level;

   procedure Reset_Custom_Levels is
   begin
      ChronAda.Extensions.Reset_Custom_Levels;
   end Reset_Custom_Levels;

   function Stats_Report return String is
   begin
      return ChronAda.Extensions.Stats_Report;
   end Stats_Report;

   function Emitted_Count return Natural is
   begin
      return ChronAda.Extensions.Emitted_Count;
   end Emitted_Count;

   function Dropped_Sampling_Count return Natural is
   begin
      return ChronAda.Extensions.Dropped_Sampling_Count;
   end Dropped_Sampling_Count;

   function Sink_Error_Count return Natural is
   begin
      return ChronAda.Extensions.Sink_Error_Count;
   end Sink_Error_Count;

   procedure Reset_Stats is
   begin
      ChronAda.Extensions.Reset_Stats;
   end Reset_Stats;

   procedure Set_Sampling
     (Every_N     : in Positive   := 1;
      Up_To_Level : in Level_Type := Level_Debug) is
   begin
      ChronAda.Extensions.Set_Sampling (Every_N, Up_To_Level);
   end Set_Sampling;

   procedure Reset_Sampling is
   begin
      ChronAda.Extensions.Reset_Sampling;
   end Reset_Sampling;

   procedure Set_Request_Id (Id : in String) is
   begin
      ChronAda.Extensions.Set_Request_Id (Id);
   end Set_Request_Id;

   procedure Clear_Request_Id is
   begin
      ChronAda.Extensions.Clear_Request_Id;
   end Clear_Request_Id;

   function Current_Request_Id return String is
   begin
      return ChronAda.Extensions.Current_Request_Id;
   end Current_Request_Id;

   procedure Set_Hook (Hook : in Log_Hook_Access) is
      function To_Ext_Hook is new Ada.Unchecked_Conversion
        (Source => Log_Hook_Access,
         Target => ChronAda.Extensions.Log_Hook_Access);
   begin
      ChronAda.Extensions.Set_Hook (To_Ext_Hook (Hook));
   end Set_Hook;

   procedure Clear_Hook is
   begin
      ChronAda.Extensions.Clear_Hook;
   end Clear_Hook;

   procedure Compress_Archive
     (Log_Dir         : in  String;
      Older_Than_Days : in  Natural := 0;
      Archived_Count  : out Natural;
      Ok              : out Boolean) is
   begin
      ChronAda.Archive.Compress_Archive
        (Log_Dir         => Log_Dir,
         Older_Than_Days => Older_Than_Days,
         Archived_Count  => Archived_Count,
         Ok              => Ok,
         Format          => ChronAda.Archive.Get_Default_Format);
   end Compress_Archive;

   procedure Compress_Archive_Async
     (Log_Dir         : in String;
      Older_Than_Days : in Natural := 0) is
   begin
      ChronAda.Archive.Compress_Archive_Async
        (Log_Dir         => Log_Dir,
         Older_Than_Days => Older_Than_Days,
         Format          => ChronAda.Archive.Get_Default_Format);
   end Compress_Archive_Async;

   procedure Set_Flight_Recorder
     (Capacity      : in Natural;
      Trigger_Level : in Level_Type := Level_Error) is
   begin
      ChronAda.Diagnostics.Configure_Flight_Recorder (Capacity, Trigger_Level);
   end Set_Flight_Recorder;

   function Flight_Recorder_Count return Natural is
   begin
      return ChronAda.Diagnostics.Flight_Recorder_Count;
   end Flight_Recorder_Count;

   procedure Set_Hash_Chaining (Enabled : in Boolean) is
   begin
      ChronAda.Diagnostics.Set_Hash_Chaining (Enabled);
   end Set_Hash_Chaining;

   function Is_Hash_Chaining_Enabled return Boolean is
   begin
      return ChronAda.Diagnostics.Is_Hash_Chaining_Enabled;
   end Is_Hash_Chaining_Enabled;

   procedure Reset_Hash_Chain is
   begin
      ChronAda.Diagnostics.Reset_Hash_Chain;
   end Reset_Hash_Chain;

   procedure Configure_Alert
     (Threshold : in Natural;
      Window_Ms : in Positive          := 10_000;
      Min_Level : in Level_Type        := Level_Error;
      Hook      : in Alert_Hook_Access := null)
   is
      function To_Diag_Hook is new Ada.Unchecked_Conversion
        (Source => Alert_Hook_Access,
         Target => ChronAda.Diagnostics.Alert_Hook_Access);
   begin
      ChronAda.Diagnostics.Configure_Alert
        (Threshold, Window_Ms, Min_Level, To_Diag_Hook (Hook));
   end Configure_Alert;

   procedure Clear_Alert_Hook is
   begin
      ChronAda.Diagnostics.Clear_Alert_Hook;
   end Clear_Alert_Hook;

   function Alerts_Fired_Count return Natural is
   begin
      return ChronAda.Diagnostics.Alerts_Fired_Count;
   end Alerts_Fired_Count;

   procedure Set_Archive_Format (Format : in Archive_Format_Type) is
   begin
      case Format is
         when Archive_Tgz => ChronAda.Archive.Set_Default_Format (ChronAda.Archive.Archive_Tgz);
         when Archive_Zst => ChronAda.Archive.Set_Default_Format (ChronAda.Archive.Archive_Zst);
      end case;
   end Set_Archive_Format;

   function Current_Archive_Format return Archive_Format_Type is
   begin
      case ChronAda.Archive.Get_Default_Format is
         when ChronAda.Archive.Archive_Tgz => return Archive_Tgz;
         when ChronAda.Archive.Archive_Zst => return Archive_Zst;
      end case;
   end Current_Archive_Format;

   procedure Enforce_Disk_Quota
     (Log_Dir       : in  String;
      Max_Bytes     : in  Long_Long_Integer;
      Deleted_Count : out Natural) is
   begin
      ChronAda.Archive.Enforce_Disk_Quota (Log_Dir, Max_Bytes, Deleted_Count);
   end Enforce_Disk_Quota;

   procedure Load_Config (Path : in String) is
   begin
      ChronAda.Config.Load_File (Path => Path);
   end Load_Config;

   procedure Load_Config
     (Path : in  String;
      Ok   : out Boolean) is
   begin
      ChronAda.Config.Load_File (Path => Path, Ok => Ok);
   end Load_Config;

   procedure Reload_Config_If_Changed
     (Reloaded : out Boolean;
      Ok       : out Boolean) is
   begin
      ChronAda.Config.Reload_If_Changed (Reloaded => Reloaded, Ok => Ok);
   end Reload_Config_If_Changed;

   procedure Set_Mode (Mode : in Mode_Type) is
   begin
      ChronAda.IO.Set_Mode (Mode => Mode);
   end Set_Mode;

   function Current_Mode return Mode_Type is
   begin
      return ChronAda.IO.Get_Mode;
   end Current_Mode;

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

   procedure Set_Color_Mode (Mode : in Color_Mode_Type) is
   begin
      ChronAda.IO.Set_Color_Mode (Mode => Mode);
   end Set_Color_Mode;

   function Current_Color_Mode return Color_Mode_Type is
   begin
      return ChronAda.IO.Get_Color_Mode;
   end Current_Color_Mode;

   procedure Set_Errors_To_Stderr (Enabled : in Boolean) is
   begin
      ChronAda.IO.Set_Errors_To_Stderr (Enabled => Enabled);
   end Set_Errors_To_Stderr;

   procedure Apply_Env_Level is
   begin
      ChronAda.Config.Apply_Env_Level;
   end Apply_Env_Level;

   procedure Apply_Level_Spec (Spec : in String) is
   begin
      ChronAda.Config.Apply_Level_Spec (Spec => Spec);
   end Apply_Level_Spec;

   procedure Set_Time_Fraction (Enabled : in Boolean) is
   begin
      ChronAda.IO.Set_Time_Fraction (Enabled => Enabled);
   end Set_Time_Fraction;

   --  =========================================================================
   --  KONTROLA WYJŚCIA: VERBOSE, MUTE / UNMUTE, FOCUS
   --  =========================================================================

   procedure Set_Verbose (Enabled : in Boolean) is
   begin
      ChronAda.IO.Set_Root_Verbose (Enabled => Enabled);
   end Set_Verbose;

   function Current_Verbose return Boolean is
   begin
      return ChronAda.IO.Get_Root_Verbose;
   end Current_Verbose;

   procedure Mute (Name : in String) is
   begin
      ChronAda.IO.Mute_Branch (Name => Name);
   end Mute;

   procedure Unmute (Name : in String) is
   begin
      ChronAda.IO.Unmute_Branch (Name => Name);
   end Unmute;

   function Is_Muted (Name : in String) return Boolean is
   begin
      return ChronAda.IO.Is_Muted (Name => Name);
   end Is_Muted;

   procedure Focus
     (Name           : in String;
      Allow_Critical : in Boolean := True) is
   begin
      ChronAda.IO.Set_Focus (Name => Name, Allow_Critical => Allow_Critical);
   end Focus;

   procedure Clear_Focus is
   begin
      ChronAda.IO.Clear_Focus;
   end Clear_Focus;

   function Is_Focused return Boolean is
   begin
      return ChronAda.IO.Is_Focused;
   end Is_Focused;

   function Focus_Target return String is
   begin
      return ChronAda.IO.Focus_Target;
   end Focus_Target;

   --  =========================================================================
   --  HIERARCHIA LOGGERÓW (GAŁĘZIE)
   --  =========================================================================

   function Get (Name : in String) return Logger_Type is
   begin
      return
        (Name   => To_Unbounded_String (ChronAda.Hierarchy.Normalize_Name (Name)),
         Bounds => Bound_Field_Vectors.Empty_Vector);
   end Get;

   function Name_Of (Self : in Logger_Type) return String is
   begin
      return To_String (Self.Name);
   end Name_Of;

   function With_Fields
     (Self   : in Logger_Type;
      Fields : in Field_Array) return Logger_Type
   is
      Child : Logger_Type := Self;
   begin
      for Field of Fields loop
         Child.Bounds.Append (Field);
      end loop;
      return Child;
   end With_Fields;

   function Is_Enabled
     (Self  : in Logger_Type;
      Level : in Level_Type) return Boolean is
   begin
      return ChronAda.Hierarchy.Should_Emit (To_String (Self.Name), Level);
   end Is_Enabled;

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

   procedure Set_Verbose
     (Self    : in Logger_Type;
      Enabled : in Boolean) is
   begin
      ChronAda.IO.Set_Branch_Verbose (Name => To_String (Self.Name), Enabled => Enabled);
   end Set_Verbose;

   procedure Reset_Verbose (Self : in Logger_Type) is
   begin
      ChronAda.IO.Reset_Branch_Verbose (Name => To_String (Self.Name));
   end Reset_Verbose;

   function Effective_Verbose (Self : in Logger_Type) return Boolean is
   begin
      return ChronAda.IO.Effective_Verbose (Name => To_String (Self.Name));
   end Effective_Verbose;

   procedure Mute (Self : in Logger_Type) is
   begin
      ChronAda.IO.Mute_Branch (Name => To_String (Self.Name));
   end Mute;

   procedure Unmute (Self : in Logger_Type) is
   begin
      ChronAda.IO.Unmute_Branch (Name => To_String (Self.Name));
   end Unmute;

   function Is_Muted (Self : in Logger_Type) return Boolean is
   begin
      return ChronAda.IO.Is_Muted (Name => To_String (Self.Name));
   end Is_Muted;

   procedure Focus
     (Self           : in Logger_Type;
      Allow_Critical : in Boolean := True) is
   begin
      ChronAda.IO.Set_Focus (Name => To_String (Self.Name), Allow_Critical => Allow_Critical);
   end Focus;

   procedure Emit
     (Self        : in Logger_Type;
      Level       : in Level_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      ChronAda.IO.Write_Entry
        (Level       => Level,
         Message     => Message,
         Fields      => Merge_Fields (Self, Fields),
         Logger_Name => To_String (Self.Name),
         Verbose     => Verbose,
         Source      => Format_Source (Source_File, Source_Line));
   end Emit;

   procedure Trace
     (Self        : in Logger_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      Self.Emit
        (Level       => Level_Trace,
         Message     => Message,
         Fields      => Fields,
         Verbose     => Verbose,
         Source_File => Source_File,
         Source_Line => Source_Line);
   end Trace;

   procedure Debug
     (Self        : in Logger_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      Self.Emit
        (Level       => Level_Debug,
         Message     => Message,
         Fields      => Fields,
         Verbose     => Verbose,
         Source_File => Source_File,
         Source_Line => Source_Line);
   end Debug;

   procedure Info
     (Self        : in Logger_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      Self.Emit
        (Level       => Level_Info,
         Message     => Message,
         Fields      => Fields,
         Verbose     => Verbose,
         Source_File => Source_File,
         Source_Line => Source_Line);
   end Info;

   procedure Info_Once
     (Self        : in Logger_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      if ChronAda.Extensions.Should_Emit_Once (To_String (Self.Name), Level_Info, Message) then
         Self.Info (Message, Fields, Verbose, Source_File, Source_Line);
      end if;
   end Info_Once;

   procedure Warn_Once
     (Self        : in Logger_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      if ChronAda.Extensions.Should_Emit_Once (To_String (Self.Name), Level_Warn, Message) then
         Self.Warn (Message, Fields, Verbose, Source_File, Source_Line);
      end if;
   end Warn_Once;

   procedure Warn_If
     (Self        : in Logger_Type;
      Condition   : in Boolean;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      if Condition then
         Self.Warn (Message, Fields, Verbose, Source_File, Source_Line);
      end if;
   end Warn_If;

   procedure Error_If
     (Self        : in Logger_Type;
      Condition   : in Boolean;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      if Condition then
         Self.Error (Message, Fields, Verbose, Source_File, Source_Line);
      end if;
   end Error_If;

   procedure Warn
     (Self        : in Logger_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      Self.Emit
        (Level       => Level_Warn,
         Message     => Message,
         Fields      => Fields,
         Verbose     => Verbose,
         Source_File => Source_File,
         Source_Line => Source_Line);
   end Warn;

   procedure Error
     (Self        : in Logger_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      Self.Emit
        (Level       => Level_Error,
         Message     => Message,
         Fields      => Fields,
         Verbose     => Verbose,
         Source_File => Source_File,
         Source_Line => Source_Line);
   end Error;

   procedure Critical
     (Self        : in Logger_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      Self.Emit
        (Level       => Level_Critical,
         Message     => Message,
         Fields      => Fields,
         Verbose     => Verbose,
         Source_File => Source_File,
         Source_Line => Source_Line);
   end Critical;

   procedure Fatal
     (Self        : in Logger_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      Self.Critical
        (Message     => Message,
         Fields      => Fields,
         Verbose     => Verbose,
         Source_File => Source_File,
         Source_Line => Source_Line);
   end Fatal;

   procedure Log_Exception
     (Self         : in Logger_Type;
      E            : in Ada.Exceptions.Exception_Occurrence;
      Message      : in String      := "";
      Level        : in Level_Type  := Level_Error;
      Fields       : in Field_Array := No_Fields;
      Include_Info : in Boolean     := False;
      Verbose      : in Boolean     := False;
      Source_File  : in String      := GNAT.Source_Info.File;
      Source_Line  : in Positive    := GNAT.Source_Info.Line) is
   begin
      Emit_Exception_Internal
        (Logger_Name  => To_String (Self.Name),
         E            => E,
         Message      => Message,
         Level        => Level,
         Fields       => Merge_Fields (Self, Fields),
         Include_Info => Include_Info,
         Verbose      => Verbose,
         Source_File  => Source_File,
         Source_Line  => Source_Line);
   end Log_Exception;

   --  =========================================================================
   --  GLOBALNE WYWOŁANIA LOGOWANIA (ROOT)
   --  =========================================================================

   procedure Emit
     (Level       : in Level_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      ChronAda.IO.Write_Entry
        (Level   => Level,
         Message => Message,
         Fields  => Fields,
         Verbose => Verbose,
         Source  => Format_Source (Source_File, Source_Line));
   end Emit;

   function Is_Enabled (Level : in Level_Type) return Boolean is
   begin
      return ChronAda.Hierarchy.Should_Emit ("", Level);
   end Is_Enabled;

   procedure Reset_Once is
   begin
      ChronAda.Extensions.Reset_Once;
   end Reset_Once;

   procedure Info_Once
     (Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      if ChronAda.Extensions.Should_Emit_Once ("", Level_Info, Message) then
         Info (Message, Fields, Verbose, Source_File, Source_Line);
      end if;
   end Info_Once;

   procedure Warn_Once
     (Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      if ChronAda.Extensions.Should_Emit_Once ("", Level_Warn, Message) then
         Warn (Message, Fields, Verbose, Source_File, Source_Line);
      end if;
   end Warn_Once;

   procedure Warn_If
     (Condition   : in Boolean;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      if Condition then
         Warn (Message, Fields, Verbose, Source_File, Source_Line);
      end if;
   end Warn_If;

   procedure Error_If
     (Condition   : in Boolean;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      if Condition then
         Error (Message, Fields, Verbose, Source_File, Source_Line);
      end if;
   end Error_If;

   procedure Trace
     (Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      Emit
        (Level       => Level_Trace,
         Message     => Message,
         Fields      => Fields,
         Verbose     => Verbose,
         Source_File => Source_File,
         Source_Line => Source_Line);
   end Trace;

   procedure Debug
     (Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      Emit
        (Level       => Level_Debug,
         Message     => Message,
         Fields      => Fields,
         Verbose     => Verbose,
         Source_File => Source_File,
         Source_Line => Source_Line);
   end Debug;

   procedure Info
     (Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      Emit
        (Level       => Level_Info,
         Message     => Message,
         Fields      => Fields,
         Verbose     => Verbose,
         Source_File => Source_File,
         Source_Line => Source_Line);
   end Info;

   procedure Warn
     (Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      Emit
        (Level       => Level_Warn,
         Message     => Message,
         Fields      => Fields,
         Verbose     => Verbose,
         Source_File => Source_File,
         Source_Line => Source_Line);
   end Warn;

   procedure Error
     (Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      Emit
        (Level       => Level_Error,
         Message     => Message,
         Fields      => Fields,
         Verbose     => Verbose,
         Source_File => Source_File,
         Source_Line => Source_Line);
   end Error;

   procedure Critical
     (Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Verbose     : in Boolean     := False;
      Source_File : in String      := GNAT.Source_Info.File;
      Source_Line : in Positive    := GNAT.Source_Info.Line) is
   begin
      Emit
        (Level       => Level_Critical,
         Message     => Message,
         Fields      => Fields,
         Verbose     => Verbose,
         Source_File => Source_File,
         Source_Line => Source_Line);
   end Critical;

   procedure Log_Exception
     (E            : in Ada.Exceptions.Exception_Occurrence;
      Message      : in String      := "";
      Level        : in Level_Type  := Level_Error;
      Fields       : in Field_Array := No_Fields;
      Include_Info : in Boolean     := False;
      Verbose      : in Boolean     := False;
      Source_File  : in String      := GNAT.Source_Info.File;
      Source_Line  : in Positive    := GNAT.Source_Info.Line) is
   begin
      Emit_Exception_Internal
        (Logger_Name  => "",
         E            => E,
         Message      => Message,
         Level        => Level,
         Fields       => Fields,
         Include_Info => Include_Info,
         Verbose      => Verbose,
         Source_File  => Source_File,
         Source_Line  => Source_Line);
   end Log_Exception;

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
