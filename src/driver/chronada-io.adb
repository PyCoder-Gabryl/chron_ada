--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja dyspozytora I/O dla ChronAda.
--                    Przed założeniem zamka sprawdza filtr Should_Emit
--                    (Focus -> Mute -> Effective_Level), dzięki czemu
--                    odfiltrowane wpisy nie blokują innych wątków.
--  ============================================================================
--  PATH:             src/driver/chronada-io.adb
--  CREATED:          2026-12-16
--  ============================================================================

with Ada.Calendar;
with Ada.Containers.Doubly_Linked_Lists;
with Ada.Directories;
with Ada.Strings.Unbounded;
with Ada.Containers.Vectors;
with Ada.Exceptions;
with Ada.Finalization;
with Ada.Synchronous_Task_Control;
with Ada.Task_Identification;
with Ada.Text_IO;
with ChronAda.Archive;
with ChronAda.Diagnostics;
with ChronAda.Extensions;
with ChronAda.Hierarchy;
with ChronAda.Limiter;
with ChronAda.Records;
with ChronAda.Safety;

package body ChronAda.IO is
   pragma SPARK_Mode (Off);

   use Ada.Strings.Unbounded;
   use type ChronAda.Sinks.Sink_Access;

   --  =========================================================================
   --  SEKCJA DEFINICJI
   --  =========================================================================

   package Sink_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => ChronAda.Sinks.Sink_Access);

   protected Runtime_State is
      procedure Set_Console (Enabled : in Boolean);
      function Console_On return Boolean;
      procedure Set_Memory (Enabled : in Boolean);
      function Memory_On return Boolean;
      procedure Set_Active_Mode (Mode : in Mode_Type);
      function Active_Mode return Mode_Type;
      procedure Set_Session_Meta
        (Run_Id  : in String;
         Log_Dir : in String;
         Crashed : in Boolean;
         Details : in String);
      function Get_Run_Id return String;
      function Get_Log_Dir return String;
      function Get_Prev_Crash return Boolean;
      function Get_Prev_Details return String;
      procedure Set_Opened (Flag : in Boolean);
      function Is_Opened return Boolean;
      procedure Set_Async (Enabled : in Boolean);
      function Get_Async return Boolean;
      procedure Set_Overflow (Policy : in Async_Overflow_Policy);
      function Get_Overflow return Async_Overflow_Policy;
      procedure Set_Flush_Ms (Ms : in Natural);
      function Get_Flush_Ms return Natural;
   private
      Console_Active  : Boolean               := True;
      Session_Opened  : Boolean               := False;
      Async_Enabled   : Boolean               := False;
      Overflow_Policy : Async_Overflow_Policy := Overflow_Drop_Newest;
      Flush_Ms        : Natural               := 0;
      Memory_Active  : Boolean          := False;
      Current_Mode   : Mode_Type        := Mode_Dev;
      Run_Id         : Unbounded_String := Null_Unbounded_String;
      Active_Log_Dir : Unbounded_String := Null_Unbounded_String;
      Prev_Crashed   : Boolean          := False;
      Prev_Details   : Unbounded_String := Null_Unbounded_String;
   end Runtime_State;

   type Lock_Guard_Type is new Ada.Finalization.Limited_Controlled with null record;

   overriding procedure Initialize (Guard : in out Lock_Guard_Type);
   overriding procedure Finalize (Guard : in out Lock_Guard_Type);

   type Session_Guard_Type is new Ada.Finalization.Limited_Controlled with null record;

   overriding procedure Finalize (Guard : in out Session_Guard_Type);

   --  Deklaracje zapowiadające procedur pomocniczych wymagane przez -gnatys.
   procedure Dispatch_Record (Rec : in ChronAda.Records.Log_Record);
   procedure Write_System_Note (Message : in String);
   function Current_Task_Image return String;
   function Session_Lock_Path (Log_Dir : in String) return String;
   procedure Write_Session_Lock (Log_Dir : in String; Run_Id : in String);
   procedure Remove_Session_Lock (Log_Dir : in String);
   function Read_Session_Lock (Log_Dir : in String) return String;

   Max_Async_Queue : constant Positive := 4_096;

   package Record_Lists is new Ada.Containers.Doubly_Linked_Lists
     (Element_Type => ChronAda.Records.Log_Record,
      "="          => ChronAda.Records."=");

   protected Async_Queue is
      procedure Start_Accepting;
      procedure Enqueue
        (Rec      : in  ChronAda.Records.Log_Record;
         Accepted : out Boolean);
      entry Enqueue_Blocking
        (Rec      : in  ChronAda.Records.Log_Record;
         Accepted : out Boolean);
      entry Dequeue
        (Rec      : out ChronAda.Records.Log_Record;
         Stop_Now : out Boolean);
      entry Wait_Empty;
      procedure Request_Stop;
      function Depth return Natural;
      function Dropped_Count return Natural;
   private
      Items    : Record_Lists.List;
      Stopping : Boolean := False;
      Dropped  : Natural := 0;
   end Async_Queue;

   task type Log_Worker_Type;
   type Log_Worker_Access is access Log_Worker_Type;

   Worker_Task : Log_Worker_Access := null;

   procedure Emit_Limiter_Summary (Dropped : in Natural);
   procedure Stop_Async_Worker;

   Access_Lock   : Ada.Synchronous_Task_Control.Suspension_Object;
   Session_Guard : Session_Guard_Type;
   pragma Unreferenced (Session_Guard);

   Default_Console : ChronAda.Sinks.Console_Sink;
   Default_File    : ChronAda.Sinks.File_Sink;
   Default_Memory  : ChronAda.Sinks.Memory_Sink;
   Extra_Sinks     : Sink_Vectors.Vector;

   --  =========================================================================
   --  OBIEKTY SYNCHRONIZACJI I POMOCNICZE
   --  =========================================================================

   protected body Runtime_State is

      procedure Set_Console (Enabled : in Boolean) is
      begin
         Console_Active := Enabled;
      end Set_Console;

      function Console_On return Boolean is
      begin
         return Console_Active;
      end Console_On;

      procedure Set_Memory (Enabled : in Boolean) is
      begin
         Memory_Active := Enabled;
      end Set_Memory;

      function Memory_On return Boolean is
      begin
         return Memory_Active;
      end Memory_On;

      procedure Set_Active_Mode (Mode : in Mode_Type) is
      begin
         Current_Mode := Mode;
      end Set_Active_Mode;

      function Active_Mode return Mode_Type is
      begin
         return Current_Mode;
      end Active_Mode;

      procedure Set_Session_Meta
        (Run_Id  : in String;
         Log_Dir : in String;
         Crashed : in Boolean;
         Details : in String) is
      begin
         Runtime_State.Run_Id := To_Unbounded_String (Run_Id);
         Active_Log_Dir       := To_Unbounded_String (Log_Dir);
         Prev_Crashed         := Crashed;
         Prev_Details         := To_Unbounded_String (Details);
      end Set_Session_Meta;

      function Get_Run_Id return String is
      begin
         return To_String (Run_Id);
      end Get_Run_Id;

      function Get_Log_Dir return String is
      begin
         return To_String (Active_Log_Dir);
      end Get_Log_Dir;

      function Get_Prev_Crash return Boolean is
      begin
         return Prev_Crashed;
      end Get_Prev_Crash;

      function Get_Prev_Details return String is
      begin
         return To_String (Prev_Details);
      end Get_Prev_Details;

      procedure Set_Opened (Flag : in Boolean) is
      begin
         Session_Opened := Flag;
      end Set_Opened;

      function Is_Opened return Boolean is
      begin
         return Session_Opened;
      end Is_Opened;

      procedure Set_Async (Enabled : in Boolean) is
      begin
         Async_Enabled := Enabled;
      end Set_Async;

      function Get_Async return Boolean is
      begin
         return Async_Enabled;
      end Get_Async;

      procedure Set_Overflow (Policy : in Async_Overflow_Policy) is
      begin
         Overflow_Policy := Policy;
      end Set_Overflow;

      function Get_Overflow return Async_Overflow_Policy is
      begin
         return Overflow_Policy;
      end Get_Overflow;

      procedure Set_Flush_Ms (Ms : in Natural) is
      begin
         Flush_Ms := Ms;
      end Set_Flush_Ms;

      function Get_Flush_Ms return Natural is
      begin
         return Flush_Ms;
      end Get_Flush_Ms;

   end Runtime_State;

   overriding procedure Initialize (Guard : in out Lock_Guard_Type) is
      pragma Unreferenced (Guard);
   begin
      Ada.Synchronous_Task_Control.Suspend_Until_True (Access_Lock);
   end Initialize;

   overriding procedure Finalize (Guard : in out Lock_Guard_Type) is
      pragma Unreferenced (Guard);
   begin
      Ada.Synchronous_Task_Control.Set_True (Access_Lock);
   end Finalize;

   overriding procedure Finalize (Guard : in out Session_Guard_Type) is
      pragma Unreferenced (Guard);
   begin
      Close_Session;
   end Finalize;

   function Current_Task_Image return String is
   begin
      return Ada.Task_Identification.Image (Ada.Task_Identification.Current_Task);
   end Current_Task_Image;

   function Session_Lock_Path (Log_Dir : in String) return String is
   begin
      return Ada.Directories.Compose (Log_Dir, ".session_lock");
   end Session_Lock_Path;

   procedure Write_Session_Lock (Log_Dir : in String; Run_Id : in String) is
      F : Ada.Text_IO.File_Type;
   begin
      if Log_Dir'Length = 0 then
         return;
      end if;
      Ada.Directories.Create_Path (Log_Dir);
      Ada.Text_IO.Create (File => F, Mode => Ada.Text_IO.Out_File, Name => Session_Lock_Path (Log_Dir));
      Ada.Text_IO.Put_Line (File => F, Item => "run_id=" & Run_Id);
      Ada.Text_IO.Close (File => F);
   exception
      when others =>
         null;
   end Write_Session_Lock;

   procedure Remove_Session_Lock (Log_Dir : in String) is
      Path : constant String := (if Log_Dir'Length > 0 then Session_Lock_Path (Log_Dir) else "");
   begin
      if Path'Length > 0 and then Ada.Directories.Exists (Path) then
         Ada.Directories.Delete_File (Path);
      end if;
   exception
      when others =>
         null;
   end Remove_Session_Lock;

   function Read_Session_Lock (Log_Dir : in String) return String is
      Path : constant String := (if Log_Dir'Length > 0 then Session_Lock_Path (Log_Dir) else "");
      F    : Ada.Text_IO.File_Type;
      Line : Unbounded_String;
   begin
      if Path'Length = 0 or else not Ada.Directories.Exists (Path) then
         return "";
      end if;
      Ada.Text_IO.Open (File => F, Mode => Ada.Text_IO.In_File, Name => Path);
      if not Ada.Text_IO.End_Of_File (F) then
         Line := To_Unbounded_String (Ada.Text_IO.Get_Line (F));
      end if;
      Ada.Text_IO.Close (F);
      return To_String (Line);
   exception
      when others =>
         return "";
   end Read_Session_Lock;

   procedure Dispatch_Record (Rec : in ChronAda.Records.Log_Record) is
      Lock_Guard : Lock_Guard_Type;
      pragma Unreferenced (Lock_Guard);
   begin
      if Runtime_State.Console_On then
         Default_Console.Write (Rec);
      end if;

      Default_File.Write (Rec);

      if Runtime_State.Memory_On then
         Default_Memory.Write (Rec);
      end if;

      for Sink of Extra_Sinks loop
         if Sink /= null then
            begin
               Sink.Write (Rec);
            exception
               when E : others =>
                  ChronAda.Extensions.Record_Sink_Error;
                  Ada.Text_IO.Put_Line
                    (File => Ada.Text_IO.Standard_Error,
                     Item => "[ChronAda] Warning: external sink failed ("
                             & Ada.Exceptions.Exception_Message (E)
                             & ").");
            end;
         end if;
      end loop;
   end Dispatch_Record;

   --  Powiadomienia systemowe omijają filtry Focus/Mute/Level, żeby informacja
   --  o zmianie widoczności logów nigdy sama siebie nie wyciszyła.
   procedure Write_System_Note (Message : in String) is
      Rec : constant ChronAda.Records.Log_Record :=
        ChronAda.Records.Make_Record
          (Timestamp   => Ada.Calendar.Clock,
           Level       => Level_Info,
           Message     => Message,
           Logger_Name => "ChronAda");
   begin
      Dispatch_Record (Rec);
   end Write_System_Note;

   --  =========================================================================
   --  SESJA, TRYBY I POZIOMY
   --  =========================================================================

   procedure Open_Session
     (Log_Dir     : in String;
      Min_Level   : in Level_Type;
      Use_Colors  : in Boolean;
      Use_Console : in Boolean := True;
      Use_Memory  : in Boolean := False)
   is
      Now        : constant Ada.Calendar.Time := Ada.Calendar.Clock;
      New_Run_Id : constant String            := ChronAda.Safety.Generate_Run_Id (Now);
      Already_Up : constant Boolean           := Runtime_State.Is_Opened;
      Prev_Info  : constant String            :=
        (if Already_Up then "" else Read_Session_Lock (Log_Dir));
      Crashed    : constant Boolean           := Prev_Info'Length > 0;
   begin
      declare
         Lock_Guard : Lock_Guard_Type;
         pragma Unreferenced (Lock_Guard);
      begin
         Default_File.Close;
         ChronAda.Hierarchy.Set_Root_Level (Min_Level);
         Runtime_State.Set_Console (Use_Console);
         Runtime_State.Set_Memory (Use_Memory);
         Runtime_State.Set_Session_Meta
           (Run_Id  => New_Run_Id,
            Log_Dir => Log_Dir,
            Crashed => Crashed,
            Details => Prev_Info);
         Runtime_State.Set_Opened (True);
         Default_Console.Set_Colors (Use_Colors);
         Default_File.Set_Run_Id (New_Run_Id);
         Default_File.Open (Log_Dir => Log_Dir, Stamp => Now);
         Write_Session_Lock (Log_Dir, New_Run_Id);
         if Log_Dir'Length > 0 and then ChronAda.Archive.Get_Max_Disk_Mb > 0 then
            declare
               Quota_Deleted : Natural := 0;
               Max_B         : constant Long_Long_Integer :=
                 Long_Long_Integer (ChronAda.Archive.Get_Max_Disk_Mb) * 1_048_576;
            begin
               ChronAda.Archive.Enforce_Disk_Quota (Log_Dir, Max_B, Quota_Deleted);
               pragma Unreferenced (Quota_Deleted);
            end;
         end if;
      end;

      if Crashed then
         Write_System_Note ("Previous session did not close cleanly (" & Prev_Info & ")");
      end if;
   end Open_Session;

   procedure Close_Session is
      Dropped : Natural := 0;
   begin
      ChronAda.Limiter.Drain_Pending_Dropped (Dropped);
      if Dropped > 0 then
         Emit_Limiter_Summary (Dropped);
      end if;

      Stop_Async_Worker;

      declare
         Lock_Guard : Lock_Guard_Type;
         pragma Unreferenced (Lock_Guard);
      begin
         Runtime_State.Set_Opened (False);
         Default_File.Close;
         Remove_Session_Lock (Runtime_State.Get_Log_Dir);
         for Sink of Extra_Sinks loop
            if Sink /= null then
               begin
                  Sink.Flush;
               exception
                  when others =>
                     null;
               end;
            end if;
         end loop;
      end;
   end Close_Session;

   procedure Flush is
      Dropped : Natural := 0;
   begin
      ChronAda.Limiter.Drain_Pending_Dropped (Dropped);
      if Dropped > 0 then
         Emit_Limiter_Summary (Dropped);
      end if;

      if Runtime_State.Get_Async then
         Async_Queue.Wait_Empty;
      end if;

      declare
         Lock_Guard : Lock_Guard_Type;
         pragma Unreferenced (Lock_Guard);
      begin
         Default_Console.Flush;
         Default_File.Flush;
         Default_Memory.Flush;
         for Sink of Extra_Sinks loop
            if Sink /= null then
               begin
                  Sink.Flush;
               exception
                  when others =>
                     null;
               end;
            end if;
         end loop;
      end;
   end Flush;

   procedure Crash_Shutdown (Reason : in String := "") is
   begin
      --  Swiadomie bez Access_Lock, aby handler awaryjny nigdy nie wpadl w deadlock.
      Default_Console.Flush;
      Default_File.Close_Crashed (Reason);
      Remove_Session_Lock (Runtime_State.Get_Log_Dir);
      for Sink of Extra_Sinks loop
         if Sink /= null then
            begin
               Sink.Flush;
            exception
               when others =>
                  null;
            end;
         end if;
      end loop;
   end Crash_Shutdown;

   function Current_Run_Id return String is
   begin
      return Runtime_State.Get_Run_Id;
   end Current_Run_Id;

   function Had_Previous_Crash return Boolean is
   begin
      return Runtime_State.Get_Prev_Crash;
   end Had_Previous_Crash;

   protected body Async_Queue is

      procedure Start_Accepting is
      begin
         Stopping := False;
      end Start_Accepting;

      procedure Enqueue
        (Rec      : in  ChronAda.Records.Log_Record;
         Accepted : out Boolean) is
      begin
         if Natural (Items.Length) >= Max_Async_Queue then
            Dropped  := Dropped + 1;
            Accepted := False;
         else
            Items.Append (Rec);
            Accepted := True;
         end if;
      end Enqueue;

      entry Enqueue_Blocking
        (Rec      : in  ChronAda.Records.Log_Record;
         Accepted : out Boolean)
        when Natural (Items.Length) < Max_Async_Queue or else Stopping is
      begin
         if Stopping then
            Accepted := False;
         else
            Items.Append (Rec);
            Accepted := True;
         end if;
      end Enqueue_Blocking;

      entry Dequeue
        (Rec      : out ChronAda.Records.Log_Record;
         Stop_Now : out Boolean)
        when not Items.Is_Empty or else Stopping is
      begin
         if not Items.Is_Empty then
            Rec      := Items.First_Element;
            Items.Delete_First;
            Stop_Now := False;
         else
            Stop_Now := True;
         end if;
      end Dequeue;

      entry Wait_Empty when Items.Is_Empty is
      begin
         null;
      end Wait_Empty;

      procedure Request_Stop is
      begin
         Stopping := True;
      end Request_Stop;

      function Depth return Natural is
      begin
         return Natural (Items.Length);
      end Depth;

      function Dropped_Count return Natural is
      begin
         return Dropped;
      end Dropped_Count;

   end Async_Queue;

   task body Log_Worker_Type is
      Rec         : ChronAda.Records.Log_Record;
      Stop_Now    : Boolean := False;
      Interval_Ms : Natural := 0;
   begin
      loop
         Interval_Ms := Runtime_State.Get_Flush_Ms;
         if Interval_Ms > 0 then
            select
               Async_Queue.Dequeue (Rec, Stop_Now);
               exit when Stop_Now;
               Dispatch_Record (Rec);
            or
               delay Duration (Interval_Ms) / 1_000.0;
               declare
                  Lock_Guard : Lock_Guard_Type;
                  pragma Unreferenced (Lock_Guard);
               begin
                  Default_File.Flush;
                  Default_Console.Flush;
               end;
            end select;
         else
            Async_Queue.Dequeue (Rec, Stop_Now);
            exit when Stop_Now;
            Dispatch_Record (Rec);
         end if;
      end loop;
   end Log_Worker_Type;

   procedure Emit_Limiter_Summary (Dropped : in Natural) is
      Img : constant String := Natural'Image (Dropped);
   begin
      Write_System_Note
        ("Rate limiter/throttling suppressed" & Img & " message(s)");
   end Emit_Limiter_Summary;

   procedure Stop_Async_Worker is
   begin
      if Runtime_State.Get_Async then
         Runtime_State.Set_Async (False);
         Async_Queue.Request_Stop;
         if Worker_Task /= null then
            while not Worker_Task'Terminated loop
               delay 0.001;
            end loop;
            Worker_Task := null;
         end if;
      end if;
   end Stop_Async_Worker;

   procedure Set_Async_Mode (Enabled : in Boolean) is
   begin
      if Enabled and then not Runtime_State.Get_Async then
         Async_Queue.Start_Accepting;
         Worker_Task := new Log_Worker_Type;
         Runtime_State.Set_Async (True);
      elsif not Enabled and then Runtime_State.Get_Async then
         Stop_Async_Worker;
      end if;
   end Set_Async_Mode;

   function Is_Async_Mode return Boolean is
   begin
      return Runtime_State.Get_Async;
   end Is_Async_Mode;

   function Async_Queue_Depth return Natural is
   begin
      return Async_Queue.Depth;
   end Async_Queue_Depth;

   procedure Set_Async_Overflow_Policy (Policy : in Async_Overflow_Policy) is
   begin
      Runtime_State.Set_Overflow (Policy);
   end Set_Async_Overflow_Policy;

   function Get_Async_Overflow_Policy return Async_Overflow_Policy is
   begin
      return Runtime_State.Get_Overflow;
   end Get_Async_Overflow_Policy;

   procedure Set_Flush_Interval_Ms (Interval_Ms : in Natural) is
   begin
      Runtime_State.Set_Flush_Ms (Interval_Ms);
   end Set_Flush_Interval_Ms;

   function Get_Flush_Interval_Ms return Natural is
   begin
      return Runtime_State.Get_Flush_Ms;
   end Get_Flush_Interval_Ms;

   function Async_Dropped_Overflow return Natural is
   begin
      return Async_Queue.Dropped_Count;
   end Async_Dropped_Overflow;

   function Previous_Crash_Details return String is
   begin
      return Runtime_State.Get_Prev_Details;
   end Previous_Crash_Details;

   function Current_Log_Path return String is
      Lock_Guard : Lock_Guard_Type;
      pragma Unreferenced (Lock_Guard);
   begin
      return Default_File.Current_Path;
   end Current_Log_Path;

   procedure Set_Mode (Mode : in Mode_Type) is
   begin
      Runtime_State.Set_Active_Mode (Mode);
      case Mode is
         when Mode_Dev =>
            ChronAda.Hierarchy.Set_Root_Level (Level_Debug);
            ChronAda.Hierarchy.Set_Root_Verbose (False);
            Default_Console.Set_Colors (True);
            Runtime_State.Set_Console (True);
            Runtime_State.Set_Memory (False);
            Set_Time_Fraction (True);
         when Mode_Test =>
            ChronAda.Hierarchy.Set_Root_Level (Level_Trace);
            ChronAda.Hierarchy.Set_Root_Verbose (False);
            Default_Console.Set_Colors (False);
            Runtime_State.Set_Console (False);
            Runtime_State.Set_Memory (True);
            Set_Time_Fraction (False);
         when Mode_Prod | Mode_Simulation_Prod =>
            ChronAda.Hierarchy.Set_Root_Level (Level_Info);
            ChronAda.Hierarchy.Set_Root_Verbose (False);
            Default_Console.Set_Colors (False);
            Runtime_State.Set_Console (True);
            Runtime_State.Set_Memory (False);
            Set_Time_Fraction (True);
      end case;
   end Set_Mode;

   function Get_Mode return Mode_Type is
   begin
      return Runtime_State.Active_Mode;
   end Get_Mode;

   procedure Set_Min_Level (Min_Level : in Level_Type) is
   begin
      ChronAda.Hierarchy.Set_Root_Level (Min_Level);
   end Set_Min_Level;

   function Get_Min_Level return Level_Type is
   begin
      return ChronAda.Hierarchy.Get_Root_Level;
   end Get_Min_Level;

   procedure Set_Console_Enabled (Enabled : in Boolean) is
   begin
      Runtime_State.Set_Console (Enabled);
   end Set_Console_Enabled;

   procedure Set_Color_Mode (Mode : in Color_Mode_Type) is
      Lock_Guard : Lock_Guard_Type;
      pragma Unreferenced (Lock_Guard);
   begin
      Default_Console.Set_Color_Mode (Mode);
   end Set_Color_Mode;

   function Get_Color_Mode return Color_Mode_Type is
      Lock_Guard : Lock_Guard_Type;
      pragma Unreferenced (Lock_Guard);
   begin
      return Default_Console.Get_Color_Mode;
   end Get_Color_Mode;

   procedure Set_Errors_To_Stderr (Enabled : in Boolean) is
      Lock_Guard : Lock_Guard_Type;
      pragma Unreferenced (Lock_Guard);
   begin
      Default_Console.Set_Errors_To_Stderr (Enabled);
   end Set_Errors_To_Stderr;

   function Get_Errors_To_Stderr return Boolean is
      Lock_Guard : Lock_Guard_Type;
      pragma Unreferenced (Lock_Guard);
   begin
      return Default_Console.Get_Errors_To_Stderr;
   end Get_Errors_To_Stderr;

   procedure Set_Time_Fraction (Enabled : in Boolean) is
      Lock_Guard : Lock_Guard_Type;
      pragma Unreferenced (Lock_Guard);
   begin
      Default_Console.Set_Time_Fraction (Enabled);
      Default_File.Set_Time_Fraction (Enabled);
      Default_Memory.Set_Time_Fraction (Enabled);
   end Set_Time_Fraction;

   procedure Set_File_Options (Options : in ChronAda.Sinks.File_Options) is
      Lock_Guard : Lock_Guard_Type;
      pragma Unreferenced (Lock_Guard);
   begin
      Default_File.Set_Options (Options);
   end Set_File_Options;

   function Get_File_Options return ChronAda.Sinks.File_Options is
      Lock_Guard : Lock_Guard_Type;
      pragma Unreferenced (Lock_Guard);
   begin
      return Default_File.Get_Options;
   end Get_File_Options;

   --  =========================================================================
   --  VERBOSE, MUTE / UNMUTE ORAZ FOCUS
   --  =========================================================================

   procedure Set_Root_Verbose (Enabled : in Boolean) is
   begin
      ChronAda.Hierarchy.Set_Root_Verbose (Enabled);
   end Set_Root_Verbose;

   function Get_Root_Verbose return Boolean is
   begin
      return ChronAda.Hierarchy.Get_Root_Verbose;
   end Get_Root_Verbose;

   procedure Set_Branch_Verbose
     (Name    : in String;
      Enabled : in Boolean) is
   begin
      ChronAda.Hierarchy.Set_Branch_Verbose (Name => Name, Enabled => Enabled);
   end Set_Branch_Verbose;

   procedure Reset_Branch_Verbose (Name : in String) is
   begin
      ChronAda.Hierarchy.Reset_Branch_Verbose (Name => Name);
   end Reset_Branch_Verbose;

   function Effective_Verbose
     (Name         : in String;
      Call_Verbose : in Boolean := False) return Boolean is
   begin
      return ChronAda.Hierarchy.Effective_Verbose
        (Name         => Name,
         Call_Verbose => Call_Verbose);
   end Effective_Verbose;

   procedure Mute_Branch (Name : in String) is
      Clean       : constant String := ChronAda.Hierarchy.Normalize_Name (Name);
      Newly_Muted : Boolean := False;
   begin
      ChronAda.Hierarchy.Mute_Branch (Name => Clean, Newly_Muted => Newly_Muted);
      if Newly_Muted then
         if Clean'Length = 0 then
            Write_System_Note ("Branch muted: root");
         else
            Write_System_Note ("Branch muted: " & Clean);
         end if;
      end if;
   end Mute_Branch;

   procedure Unmute_Branch (Name : in String) is
      Clean     : constant String := ChronAda.Hierarchy.Normalize_Name (Name);
      Was_Muted : Boolean := False;
   begin
      ChronAda.Hierarchy.Unmute_Branch (Name => Clean, Was_Muted => Was_Muted);
      if Was_Muted then
         if Clean'Length = 0 then
            Write_System_Note ("Branch unmuted: root");
         else
            Write_System_Note ("Branch unmuted: " & Clean);
         end if;
      end if;
   end Unmute_Branch;

   function Is_Muted (Name : in String) return Boolean is
   begin
      return ChronAda.Hierarchy.Is_Muted (Name => Name);
   end Is_Muted;

   procedure Set_Focus
     (Name           : in String;
      Allow_Critical : in Boolean := True)
   is
      Clean   : constant String := ChronAda.Hierarchy.Normalize_Name (Name);
      Changed : Boolean := False;
   begin
      ChronAda.Hierarchy.Set_Focus
        (Name           => Clean,
         Allow_Critical => Allow_Critical,
         Changed        => Changed);

      if Changed then
         if Clean'Length = 0 then
            Write_System_Note ("Focus cleared");
         elsif Allow_Critical then
            Write_System_Note ("Focus enabled: " & Clean & " (critical allowed)");
         else
            Write_System_Note ("Focus enabled: " & Clean & " (strict)");
         end if;
      end if;
   end Set_Focus;

   procedure Clear_Focus is
      Was_Active : Boolean := False;
   begin
      ChronAda.Hierarchy.Clear_Focus (Was_Active => Was_Active);
      if Was_Active then
         Write_System_Note ("Focus cleared");
      end if;
   end Clear_Focus;

   function Is_Focused return Boolean is
   begin
      return ChronAda.Hierarchy.Is_Focused;
   end Is_Focused;

   function Focus_Target return String is
   begin
      return ChronAda.Hierarchy.Focus_Target;
   end Focus_Target;

   --  =========================================================================
   --  WBUDOWANY MEMORY_SINK
   --  =========================================================================

   procedure Set_Memory_Sink
     (Enabled     : in Boolean;
      Max_Entries : in Memory_Capacity := Default_Memory_Capacity) is
   begin
      Default_Memory.Set_Capacity (Max_Entries);
      Runtime_State.Set_Memory (Enabled);
   end Set_Memory_Sink;

   procedure Clear_Memory is
   begin
      Default_Memory.Clear;
   end Clear_Memory;

   function Memory_Count return Natural is
   begin
      return Default_Memory.Count;
   end Memory_Count;

   function Memory_Count (Level : in Level_Type) return Natural is
   begin
      return Default_Memory.Count (Level);
   end Memory_Count;

   function Memory_Dropped_Count return Natural is
   begin
      return Default_Memory.Dropped_Count;
   end Memory_Dropped_Count;

   function Memory_Contains (Substring : in String) return Boolean is
   begin
      return Default_Memory.Contains (Substring);
   end Memory_Contains;

   function Memory_Contains
     (Level       : in Level_Type;
      Substring   : in String;
      Exact_Level : in Boolean := True) return Boolean is
   begin
      return Default_Memory.Contains (Level, Substring, Exact_Level);
   end Memory_Contains;

   --  =========================================================================
   --  DODATKOWE SINKI I ZAPIS
   --  =========================================================================

   procedure Register_Sink (Sink : in ChronAda.Sinks.Sink_Access) is
      Lock_Guard : Lock_Guard_Type;
      pragma Unreferenced (Lock_Guard);
   begin
      if Sink /= null then
         Extra_Sinks.Append (Sink);
      end if;
   end Register_Sink;

   procedure Clear_Extra_Sinks is
      Lock_Guard : Lock_Guard_Type;
      pragma Unreferenced (Lock_Guard);
   begin
      Extra_Sinks.Clear;
   end Clear_Extra_Sinks;

   procedure Write_Entry
     (Level       : in Level_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Logger_Name : in String      := "";
      Verbose     : in Boolean     := False;
      Source      : in String      := "")
   is
      Clean_Name : constant String := ChronAda.Hierarchy.Normalize_Name (Logger_Name);
   begin
      --  Zbiorczy filtr (Focus -> Mute -> Effective_Level) bez zakładania zamka.
      if not ChronAda.Hierarchy.Should_Emit (Name => Clean_Name, Level => Level) then
         if ChronAda.Diagnostics.Flight_Recorder_Capacity > 0
           and then Level < ChronAda.Diagnostics.Flight_Recorder_Trigger
         then
            declare
               FR_Rec : constant ChronAda.Records.Log_Record :=
                 ChronAda.Records.Make_Record
                   (Timestamp   => Ada.Calendar.Clock,
                    Level       => Level,
                    Message     => ChronAda.Safety.Truncate_UTF8_Safe
                      (Message, ChronAda.Safety.Get_Max_Message_Length),
                    Fields      => ChronAda.Safety.Sanitize_Fields (Fields),
                    Logger_Name => Clean_Name);
            begin
               ChronAda.Diagnostics.Record_Flight_Entry (FR_Rec);
            end;
         end if;
         return;
      end if;

      declare
         Now      : constant Ada.Calendar.Time         := Ada.Calendar.Clock;
         Decision : constant ChronAda.Limiter.Allow_Decision :=
           ChronAda.Limiter.Allow
             (Logger_Name => Clean_Name,
              Level       => Level,
              Message     => Message,
              Now         => Now);
      begin
         if Decision.Summary_Count > 0 then
            Emit_Limiter_Summary (Decision.Summary_Count);
         end if;

         if not Decision.Allowed then
            ChronAda.Extensions.Record_Dropped_Limiter;
            return;
         end if;
      end;

      if not ChronAda.Extensions.Allow_Sample (Level) then
         return;
      end if;

      declare
         Use_Verbose : constant Boolean :=
           ChronAda.Hierarchy.Effective_Verbose (Name => Clean_Name, Call_Verbose => Verbose);
         Safe_Msg    : constant String :=
           ChronAda.Safety.Truncate_UTF8_Safe
             (Text       => Message,
              Max_Length => ChronAda.Safety.Get_Max_Message_Length);
         Req_Id      : constant String      := ChronAda.Extensions.Current_Request_Id;
         Base_Fields : constant Field_Array :=
           (if Req_Id'Length > 0 then Fields & Field_Array'[1 => KV ("request_id", Req_Id)] else Fields);
         Safe_Fields : constant Field_Array := ChronAda.Safety.Sanitize_Fields (Base_Fields);
         Flight_Dump : ChronAda.Diagnostics.Record_Vectors.Vector;
         Alert_Fired : Boolean := False;
         Alert_Hits  : Natural := 0;
         Now_Alert   : constant Ada.Calendar.Time := Ada.Calendar.Clock;
         Rec         : ChronAda.Records.Log_Record :=
           ChronAda.Records.Make_Record
             (Timestamp   => Now_Alert,
              Level       => Level,
              Message     => Safe_Msg,
              Fields      => Safe_Fields,
              Logger_Name => Clean_Name,
              Verbose     => Use_Verbose,
              Task_Name   => (if Use_Verbose then Current_Task_Image else ""),
              Source      => (if Use_Verbose then Source else ""));
      begin
         if ChronAda.Diagnostics.Is_Hash_Chaining_Enabled then
            declare
               Prev_H  : ChronAda.Diagnostics.Hash_String;
               Entry_H : ChronAda.Diagnostics.Hash_String;
            begin
               ChronAda.Diagnostics.Compute_Chain_Hashes (Level, Clean_Name, Safe_Msg, Prev_H, Entry_H);
               Rec.Fields.Append (KV ("prev_hash", Prev_H));
               Rec.Fields.Append (KV ("entry_hash", Entry_H));
            end;
         end if;

         if ChronAda.Diagnostics.Flight_Recorder_Capacity > 0 then
            ChronAda.Diagnostics.Drain_If_Triggered (Level, Flight_Dump);
            for FR_Rec of Flight_Dump loop
               Dispatch_Record (FR_Rec);
            end loop;
         end if;

         if Runtime_State.Get_Async then
            declare
               Accepted : Boolean := False;
            begin
               if Runtime_State.Get_Overflow = Overflow_Block then
                  Async_Queue.Enqueue_Blocking (Rec, Accepted);
                  if not Accepted then
                     Dispatch_Record (Rec);
                  end if;
               else
                  Async_Queue.Enqueue (Rec, Accepted);
                  if not Accepted then
                     ChronAda.Extensions.Record_Dropped_Limiter;
                     return;
                  end if;
               end if;
            end;
         else
            Dispatch_Record (Rec);
         end if;

         ChronAda.Extensions.Record_Emitted (Level);
         ChronAda.Extensions.Invoke_Hook (Level, Clean_Name, Safe_Msg);
         ChronAda.Diagnostics.Evaluate_Alert (Level, Now_Alert, Alert_Fired, Alert_Hits);
         if Alert_Fired then
            ChronAda.Diagnostics.Invoke_Alert_Hook (Alert_Hits);
         end if;
      end;
   end Write_Entry;

begin
   Ada.Synchronous_Task_Control.Set_True (Access_Lock);
end ChronAda.IO;
