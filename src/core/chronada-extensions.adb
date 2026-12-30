--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja chronionych rozszerzeń Paczki 8.
--  ============================================================================
--  PATH:             src/core/chronada-extensions.adb
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Characters.Handling;
with Ada.Characters.Latin_1;
with Ada.Containers.Indefinite_Hashed_Sets;
with Ada.Strings.Hash;
with Ada.Strings.Unbounded;
with Ada.Task_Attributes;

package body ChronAda.Extensions is
   pragma SPARK_Mode (Off);

   use Ada.Strings.Unbounded;

   package Latin_1 renames Ada.Characters.Latin_1;

   type Level_Name_Array is array (Level_Type) of Unbounded_String;
   type Level_Count_Array is array (Level_Type) of Natural;

   --  Izolowany per zadanie (task-local) identyfikator Request_ID.
   --  Automatycznie zwalniany przy zakonczeniu kazdego zadania Ada.
   package Task_Req_Id is new Ada.Task_Attributes
     (Attribute     => Unbounded_String,
      Initial_Value => Null_Unbounded_String);

   Max_Once_Keys : constant Positive := 1_024;

   package Once_Sets is new Ada.Containers.Indefinite_Hashed_Sets
     (Element_Type        => String,
      Hash                => Ada.Strings.Hash,
      Equivalent_Elements => "=");

   function Make_Once_Key
     (Logger_Name : in String;
      Level       : in Level_Type;
      Message     : in String) return String;

   protected State is
      procedure Set_Custom_Name (Level : in Level_Type; Upper_Name : in String);
      function Has_Name (Level : in Level_Type) return Boolean;
      function Get_Name (Level : in Level_Type) return String;
      procedure Find_Name (Upper_Name : in String; Level : out Level_Type; Found : out Boolean);
      procedure Clear_Names;

      procedure Inc_Emitted (Level : in Level_Type);
      procedure Inc_Drop_Limiter;
      procedure Inc_Drop_Sampling;
      procedure Inc_Sink_Err;
      function Get_Emitted_Total return Natural;
      function Get_Emitted_Level (Level : in Level_Type) return Natural;
      function Get_Drop_Limiter return Natural;
      function Get_Drop_Sampling return Natural;
      function Get_Sink_Err return Natural;
      procedure Clear_Stats;

      procedure Configure_Sampling (Every_N : in Positive; Up_To_Level : in Level_Type);
      procedure Check_Sample (Level : in Level_Type; Allowed : out Boolean);
      procedure Clear_Sampling;

      procedure Check_Once (Key : in String; First_Time : out Boolean);
      procedure Clear_Once;

      procedure Set_Callback (Hook : in Log_Hook_Access);
      function Get_Callback return Log_Hook_Access;
   private
      Names            : Level_Name_Array  := [others => Null_Unbounded_String];
      Counts           : Level_Count_Array := [others => 0];
      Total_Emitted    : Natural           := 0;
      Dropped_Limiter  : Natural           := 0;
      Dropped_Sampling : Natural           := 0;
      Sink_Errors      : Natural           := 0;
      Sample_Every     : Positive          := 1;
      Sample_Max_Level : Level_Type        := Level_Debug;
      Sample_Counter   : Natural           := 0;
      Once_Keys        : Once_Sets.Set;
      Callback         : Log_Hook_Access   := null;
   end State;

   function Make_Once_Key
     (Logger_Name : in String;
      Level       : in Level_Type;
      Message     : in String) return String is
   begin
      return
        Ada.Characters.Handling.To_Lower (Logger_Name)
        & "|"
        & Level_Type'Image (Level)
        & "|"
        & Message;
   end Make_Once_Key;

   protected body State is

      procedure Set_Custom_Name (Level : in Level_Type; Upper_Name : in String) is
      begin
         Names (Level) := To_Unbounded_String (Upper_Name);
      end Set_Custom_Name;

      function Has_Name (Level : in Level_Type) return Boolean is
      begin
         return Length (Names (Level)) > 0;
      end Has_Name;

      function Get_Name (Level : in Level_Type) return String is
      begin
         return To_String (Names (Level));
      end Get_Name;

      procedure Find_Name (Upper_Name : in String; Level : out Level_Type; Found : out Boolean) is
      begin
         Level := Level_Info;
         Found := False;
         if Upper_Name'Length = 0 then
            return;
         end if;

         for Lv in Level_Type loop
            if Length (Names (Lv)) > 0 and then To_String (Names (Lv)) = Upper_Name then
               Level := Lv;
               Found := True;
               return;
            end if;
         end loop;
      end Find_Name;

      procedure Clear_Names is
      begin
         Names := [others => Null_Unbounded_String];
      end Clear_Names;

      procedure Inc_Emitted (Level : in Level_Type) is
      begin
         Total_Emitted  := Total_Emitted + 1;
         Counts (Level) := Counts (Level) + 1;
      end Inc_Emitted;

      procedure Inc_Drop_Limiter is
      begin
         Dropped_Limiter := Dropped_Limiter + 1;
      end Inc_Drop_Limiter;

      procedure Inc_Drop_Sampling is
      begin
         Dropped_Sampling := Dropped_Sampling + 1;
      end Inc_Drop_Sampling;

      procedure Inc_Sink_Err is
      begin
         Sink_Errors := Sink_Errors + 1;
      end Inc_Sink_Err;

      function Get_Emitted_Total return Natural is
      begin
         return Total_Emitted;
      end Get_Emitted_Total;

      function Get_Emitted_Level (Level : in Level_Type) return Natural is
      begin
         return Counts (Level);
      end Get_Emitted_Level;

      function Get_Drop_Limiter return Natural is
      begin
         return Dropped_Limiter;
      end Get_Drop_Limiter;

      function Get_Drop_Sampling return Natural is
      begin
         return Dropped_Sampling;
      end Get_Drop_Sampling;

      function Get_Sink_Err return Natural is
      begin
         return Sink_Errors;
      end Get_Sink_Err;

      procedure Clear_Stats is
      begin
         Counts           := [others => 0];
         Total_Emitted    := 0;
         Dropped_Limiter  := 0;
         Dropped_Sampling := 0;
         Sink_Errors      := 0;
      end Clear_Stats;

      procedure Configure_Sampling (Every_N : in Positive; Up_To_Level : in Level_Type) is
      begin
         Sample_Every     := Every_N;
         Sample_Max_Level := Up_To_Level;
         Sample_Counter   := 0;
      end Configure_Sampling;

      procedure Check_Sample (Level : in Level_Type; Allowed : out Boolean) is
      begin
         if Sample_Every = 1 or else Level > Sample_Max_Level then
            Allowed := True;
            return;
         end if;

         Sample_Counter := Sample_Counter + 1;
         if Sample_Counter >= Sample_Every then
            Sample_Counter := 0;
            Allowed        := True;
         else
            Allowed          := False;
            Dropped_Sampling := Dropped_Sampling + 1;
         end if;
      end Check_Sample;

      procedure Clear_Sampling is
      begin
         Sample_Every     := 1;
         Sample_Max_Level := Level_Debug;
         Sample_Counter   := 0;
      end Clear_Sampling;

      procedure Check_Once (Key : in String; First_Time : out Boolean) is
      begin
         if Once_Keys.Contains (Key) then
            First_Time := False;
         else
            if Natural (Once_Keys.Length) < Max_Once_Keys then
               Once_Keys.Insert (Key);
            end if;
            First_Time := True;
         end if;
      end Check_Once;

      procedure Clear_Once is
      begin
         Once_Keys.Clear;
      end Clear_Once;

      procedure Set_Callback (Hook : in Log_Hook_Access) is
      begin
         Callback := Hook;
      end Set_Callback;

      function Get_Callback return Log_Hook_Access is
      begin
         return Callback;
      end Get_Callback;

   end State;

   --  =========================================================================
   --  PUBLICZNE API
   --  =========================================================================

   procedure Set_Hook (Hook : in Log_Hook_Access) is
   begin
      State.Set_Callback (Hook);
   end Set_Hook;

   procedure Clear_Hook is
   begin
      State.Set_Callback (null);
   end Clear_Hook;

   procedure Invoke_Hook
     (Level       : in Level_Type;
      Logger_Name : in String;
      Message     : in String)
   is
      Hook : constant Log_Hook_Access := State.Get_Callback;
   begin
      if Hook /= null then
         begin
            Hook (Level, Logger_Name, Message);
         exception
            when others =>
               null;
         end;
      end if;
   end Invoke_Hook;

   procedure Register_Level
     (Level : in Level_Type;
      Name  : in String) is
   begin
      State.Set_Custom_Name (Level, Ada.Characters.Handling.To_Upper (Name));
   end Register_Level;

   function Has_Custom_Level (Level : in Level_Type) return Boolean is
   begin
      return State.Has_Name (Level);
   end Has_Custom_Level;

   function Custom_Level_Name (Level : in Level_Type) return String is
   begin
      return State.Get_Name (Level);
   end Custom_Level_Name;

   function Lookup_Level_By_Name
     (Name  : in  String;
      Found : out Boolean) return Level_Type
   is
      Result : Level_Type := Level_Info;
   begin
      State.Find_Name (Ada.Characters.Handling.To_Upper (Name), Result, Found);
      return Result;
   end Lookup_Level_By_Name;

   procedure Reset_Custom_Levels is
   begin
      State.Clear_Names;
   end Reset_Custom_Levels;

   procedure Record_Emitted (Level : in Level_Type) is
   begin
      State.Inc_Emitted (Level);
   end Record_Emitted;

   procedure Record_Dropped_Limiter is
   begin
      State.Inc_Drop_Limiter;
   end Record_Dropped_Limiter;

   procedure Record_Dropped_Sampling is
   begin
      State.Inc_Drop_Sampling;
   end Record_Dropped_Sampling;

   procedure Record_Sink_Error is
   begin
      State.Inc_Sink_Err;
   end Record_Sink_Error;

   function Emitted_Count return Natural is
   begin
      return State.Get_Emitted_Total;
   end Emitted_Count;

   function Emitted_Count (Level : in Level_Type) return Natural is
   begin
      return State.Get_Emitted_Level (Level);
   end Emitted_Count;

   function Dropped_Limiter_Count return Natural is
   begin
      return State.Get_Drop_Limiter;
   end Dropped_Limiter_Count;

   function Dropped_Sampling_Count return Natural is
   begin
      return State.Get_Drop_Sampling;
   end Dropped_Sampling_Count;

   function Sink_Error_Count return Natural is
   begin
      return State.Get_Sink_Err;
   end Sink_Error_Count;

   function Stats_Report return String is
      NL : constant String := [1 => Latin_1.LF];
   begin
      return
        "ChronAda Stats:" & NL
        & "  emitted_total=" & Natural'Image (Emitted_Count) & NL
        & "  emitted_info=" & Natural'Image (Emitted_Count (Level_Info)) & NL
        & "  emitted_warn=" & Natural'Image (Emitted_Count (Level_Warn)) & NL
        & "  emitted_error=" & Natural'Image (Emitted_Count (Level_Error)) & NL
        & "  emitted_critical=" & Natural'Image (Emitted_Count (Level_Critical)) & NL
        & "  dropped_limiter=" & Natural'Image (Dropped_Limiter_Count) & NL
        & "  dropped_sampling=" & Natural'Image (Dropped_Sampling_Count) & NL
        & "  sink_errors=" & Natural'Image (Sink_Error_Count);
   end Stats_Report;

   procedure Reset_Stats is
   begin
      State.Clear_Stats;
   end Reset_Stats;

   procedure Set_Sampling
     (Every_N     : in Positive   := 1;
      Up_To_Level : in Level_Type := Level_Debug) is
   begin
      State.Configure_Sampling (Every_N, Up_To_Level);
   end Set_Sampling;

   function Allow_Sample (Level : in Level_Type) return Boolean is
      Allowed : Boolean := True;
   begin
      State.Check_Sample (Level, Allowed);
      return Allowed;
   end Allow_Sample;

   procedure Reset_Sampling is
   begin
      State.Clear_Sampling;
   end Reset_Sampling;

   procedure Set_Request_Id (Id : in String) is
   begin
      Task_Req_Id.Set_Value (To_Unbounded_String (Id));
   end Set_Request_Id;

   procedure Clear_Request_Id is
   begin
      Task_Req_Id.Set_Value (Null_Unbounded_String);
   end Clear_Request_Id;

   function Current_Request_Id return String is
   begin
      return To_String (Task_Req_Id.Value);
   end Current_Request_Id;

   function Should_Emit_Once
     (Logger_Name : in String;
      Level       : in Level_Type;
      Message     : in String) return Boolean
   is
      First : Boolean := False;
   begin
      State.Check_Once (Make_Once_Key (Logger_Name, Level, Message), First);
      return First;
   end Should_Emit_Once;

   procedure Reset_Once is
   begin
      State.Clear_Once;
   end Reset_Once;

end ChronAda.Extensions;
