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
with Ada.Containers.Vectors;
with Ada.Exceptions;
with Ada.Finalization;
with Ada.Synchronous_Task_Control;
with Ada.Task_Identification;
with Ada.Text_IO;
with ChronAda.Hierarchy;
with ChronAda.Records;

package body ChronAda.IO is
   pragma SPARK_Mode (Off);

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
   private
      Console_Active : Boolean   := True;
      Memory_Active  : Boolean   := False;
      Current_Mode   : Mode_Type := Mode_Dev;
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
      Lock_Guard : Lock_Guard_Type;
      pragma Unreferenced (Lock_Guard);
   begin
      Default_File.Close;
      ChronAda.Hierarchy.Set_Root_Level (Min_Level);
      Runtime_State.Set_Console (Use_Console);
      Runtime_State.Set_Memory (Use_Memory);
      Default_Console.Set_Colors (Use_Colors);
      Default_File.Open (Log_Dir => Log_Dir, Stamp => Ada.Calendar.Clock);
   end Open_Session;

   procedure Close_Session is
      Lock_Guard : Lock_Guard_Type;
      pragma Unreferenced (Lock_Guard);
   begin
      Default_File.Close;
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
   end Close_Session;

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
         return;
      end if;

      declare
         Use_Verbose : constant Boolean :=
           ChronAda.Hierarchy.Effective_Verbose (Name => Clean_Name, Call_Verbose => Verbose);
         Rec         : constant ChronAda.Records.Log_Record :=
           ChronAda.Records.Make_Record
             (Timestamp   => Ada.Calendar.Clock,
              Level       => Level,
              Message     => Message,
              Fields      => Fields,
              Logger_Name => Clean_Name,
              Verbose     => Use_Verbose,
              Task_Name   => (if Use_Verbose then Current_Task_Image else ""),
              Source      => (if Use_Verbose then Source else ""));
      begin
         Dispatch_Record (Rec);
      end;
   end Write_Entry;

begin
   Ada.Synchronous_Task_Control.Set_True (Access_Lock);
end ChronAda.IO;
