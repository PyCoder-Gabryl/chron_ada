--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja dyspozytora I/O dla ChronAda.
--                    Przed założeniem zamka sprawdza efektywny próg gałęzi
--                    w ChronAda.Hierarchy, dzięki czemu odfiltrowane wpisy
--                    nie blokują innych wątków i nie tworzą Log_Record.
--  ============================================================================
--  PATH:             src/driver/chronada-io.adb
--  CREATED:          2026-12-16
--  ============================================================================

with Ada.Calendar;
with Ada.Containers.Vectors;
with Ada.Exceptions;
with Ada.Finalization;
with Ada.Synchronous_Task_Control;
with Ada.Text_IO;
with ChronAda.Hierarchy;
with ChronAda.Levels;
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

   --  Flagi aktywności wbudowanych sinków dostępne bezpiecznie z wielu wątków.
   protected Sink_Flags is
      procedure Set_Console (Enabled : in Boolean);
      function Console_On return Boolean;
      procedure Set_Memory (Enabled : in Boolean);
      function Memory_On return Boolean;
   private
      Console_Active : Boolean := True;
      Memory_Active  : Boolean := False;
   end Sink_Flags;

   --  Strażnik zamka wątkowego oparty o wzorzec RAII (Limited_Controlled).
   --  Gwarantuje zwolnienie zamka nawet w przypadku wystąpienia wyjątku.
   type Lock_Guard_Type is new Ada.Finalization.Limited_Controlled with null record;

   overriding procedure Initialize (Guard : in out Lock_Guard_Type);
   overriding procedure Finalize (Guard : in out Lock_Guard_Type);

   --  Strażnik życia sesji: automatycznie zamyka i spłukuje plik logu
   --  podczas kończenia programu, nawet jeśli użytkownik zapomni o Shutdown.
   type Session_Guard_Type is new Ada.Finalization.Limited_Controlled with null record;

   overriding procedure Finalize (Guard : in out Session_Guard_Type);

   --  Zamek musi zostać zadeklarowany przed Session_Guard, ponieważ w Adzie
   --  finalizacja obiektów pakietowych zachodzi w odwrotnej kolejności.
   Access_Lock   : Ada.Synchronous_Task_Control.Suspension_Object;
   Session_Guard : Session_Guard_Type;
   pragma Unreferenced (Session_Guard);

   --  Domyślne sinki i rejestr dodatkowych sinków zewnętrznych.
   Default_Console : ChronAda.Sinks.Console_Sink;
   Default_File    : ChronAda.Sinks.File_Sink;
   Default_Memory  : ChronAda.Sinks.Memory_Sink;
   Extra_Sinks     : Sink_Vectors.Vector;

   --  =========================================================================
   --  OBIEKTY SYNCHRONIZACJI
   --  =========================================================================

   protected body Sink_Flags is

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

   end Sink_Flags;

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

   --  =========================================================================
   --  SESJA I POZIOMY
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
      Sink_Flags.Set_Console (Use_Console);
      Sink_Flags.Set_Memory (Use_Memory);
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
      Sink_Flags.Set_Console (Enabled);
   end Set_Console_Enabled;

   --  =========================================================================
   --  WBUDOWANY MEMORY_SINK
   --  =========================================================================

   procedure Set_Memory_Sink
     (Enabled     : in Boolean;
      Max_Entries : in Memory_Capacity := Default_Memory_Capacity) is
   begin
      Default_Memory.Set_Capacity (Max_Entries);
      Sink_Flags.Set_Memory (Enabled);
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
      Logger_Name : in String      := "")
   is
      Clean_Name : constant String := ChronAda.Hierarchy.Normalize_Name (Logger_Name);
   begin
      --  Szybkie hierarchiczne filtrowanie przed założeniem zamka i budową Log_Record.
      if not ChronAda.Levels.Should_Log
               (Message_Level => Level,
                Min_Level     => ChronAda.Hierarchy.Effective_Level (Clean_Name))
      then
         return;
      end if;

      declare
         Lock_Guard : Lock_Guard_Type;
         pragma Unreferenced (Lock_Guard);

         Rec : constant ChronAda.Records.Log_Record :=
           ChronAda.Records.Make_Record
             (Timestamp   => Ada.Calendar.Clock,
              Level       => Level,
              Message     => Message,
              Fields      => Fields,
              Logger_Name => Clean_Name);
      begin
         if Sink_Flags.Console_On then
            Default_Console.Write (Rec);
         end if;

         Default_File.Write (Rec);

         if Sink_Flags.Memory_On then
            Default_Memory.Write (Rec);
         end if;

         for Sink of Extra_Sinks loop
            if Sink /= null then
               begin
                  Sink.Write (Rec);
               exception
                  when E : others =>
                     --  Błąd dodatkowego sinka nie może przerwać logowania.
                     Ada.Text_IO.Put_Line
                       (File => Ada.Text_IO.Standard_Error,
                        Item => "[ChronAda] Warning: external sink failed ("
                                & Ada.Exceptions.Exception_Message (E)
                                & ").");
               end;
            end if;
         end loop;
      end;
   end Write_Entry;

begin
   --  Otwarcie zamka po zakończeniu inicjalizacji zmiennych pakietowych.
   Ada.Synchronous_Task_Control.Set_True (Access_Lock);
end ChronAda.IO;
