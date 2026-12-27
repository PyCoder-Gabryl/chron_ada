--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja dyspozytora I/O dla ChronAda.
--                    Stosuje lekki protected object do wstępnego filtrowania
--                    poziomu bez blokowania zapisu, zamek RAII do serializacji
--                    sinków oraz Session_Guard zamykający sesję przy wyjściu.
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

   --  Szybki chroniony odczyt/zapis progu filtrowania przed założeniem
   --  głównego zamka I/O (odfiltrowane wpisy nie tworzą Log_Record).
   protected Level_State is
      procedure Set (Value : in Level_Type);
      function Get return Level_Type;
   private
      Current : Level_Type := Level_Info;
   end Level_State;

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
   Extra_Sinks     : Sink_Vectors.Vector;

   --  =========================================================================
   --  OBIEKTY SYNCHRONIZACJI
   --  =========================================================================

   protected body Level_State is
      procedure Set (Value : in Level_Type) is
      begin
         Current := Value;
      end Set;

      function Get return Level_Type is
      begin
         return Current;
      end Get;
   end Level_State;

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
   --  IMPLEMENTACJA PRYWATNA
   --  =========================================================================

   procedure Open_Session
     (Log_Dir    : in String;
      Min_Level  : in Level_Type;
      Use_Colors : in Boolean)
   is
      Lock_Guard : Lock_Guard_Type;
      pragma Unreferenced (Lock_Guard);
   begin
      Default_File.Close;
      Level_State.Set (Min_Level);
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
      Level_State.Set (Min_Level);
   end Set_Min_Level;

   function Get_Min_Level return Level_Type is
   begin
      return Level_State.Get;
   end Get_Min_Level;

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
   begin
      --  Szybkie filtrowanie przed założeniem zamka i budową Log_Record.
      if not ChronAda.Levels.Should_Log
               (Message_Level => Level,
                Min_Level     => Level_State.Get)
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
              Logger_Name => Logger_Name);
      begin
         Default_Console.Write (Rec);
         Default_File.Write (Rec);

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
