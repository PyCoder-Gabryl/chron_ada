--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja chronionego rate limitera i deduplikatora.
--  ============================================================================
--  PATH:             src/core/chronada-limiter.adb
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Characters.Handling;
with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Strings.Hash;

package body ChronAda.Limiter is
   pragma SPARK_Mode (Off);

   use type Ada.Calendar.Time;

   type Dedup_Entry is record
      Last_Seen : Ada.Calendar.Time := Ada.Calendar.Time_Of (2000, 1, 1, 0.0);
   end record;

   package Dedup_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type        => String,
      Element_Type    => Dedup_Entry,
      Hash            => Ada.Strings.Hash,
      Equivalent_Keys => "=");

   --  Deklaracja zapowiadająca funkcji pomocniczej wymaganej przez -gnatys.
   function Make_Dedup_Key
     (Logger_Name : in String;
      Level       : in Level_Type;
      Message     : in String) return String;

   protected State is
      procedure Set_Cfg (Options : in Limiter_Options);
      function Get_Cfg return Limiter_Options;
      procedure Reset_All;
      procedure Check
        (Key      : in  String;
         Level    : in  Level_Type;
         Now      : in  Ada.Calendar.Time;
         Decision : out Allow_Decision);
      procedure Drain_Pending (Count : out Natural);
      function Get_Total_Dropped return Natural;
   private
      Cfg             : Limiter_Options;
      Window_Started  : Boolean           := False;
      Window_Start    : Ada.Calendar.Time := Ada.Calendar.Time_Of (2000, 1, 1, 0.0);
      Count_In_Window : Natural           := 0;
      Pending_Dropped : Natural           := 0;
      Dropped_All     : Natural           := 0;
      Seen            : Dedup_Maps.Map;
   end State;

   function Make_Dedup_Key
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
   end Make_Dedup_Key;

   protected body State is

      procedure Set_Cfg (Options : in Limiter_Options) is
      begin
         Cfg := Options;
      end Set_Cfg;

      function Get_Cfg return Limiter_Options is
      begin
         return Cfg;
      end Get_Cfg;

      procedure Reset_All is
      begin
         Cfg             := (others => <>);
         Window_Started  := False;
         Count_In_Window := 0;
         Pending_Dropped := 0;
         Dropped_All     := 0;
         Seen.Clear;
      end Reset_All;

      procedure Check
        (Key      : in  String;
         Level    : in  Level_Type;
         Now      : in  Ada.Calendar.Time;
         Decision : out Allow_Decision)
      is
         Rate_Win  : constant Duration := Duration (Cfg.Window_Ms) / 1_000.0;
         Dedup_Win : constant Duration := Duration (Cfg.Dedup_Window_Ms) / 1_000.0;
      begin
         Decision := (Allowed => True, Summary_Count => 0);

         if Level >= Cfg.Bypass_From_Level then
            return;
         end if;

         --  1. Zakończenie okna rate limitera i oddanie licznika podsumowania.
         if Cfg.Max_Per_Window > 0 then
            if not Window_Started or else Now - Window_Start >= Rate_Win then
               Window_Started  := True;
               Window_Start    := Now;
               Count_In_Window := 0;
               if Pending_Dropped > 0 then
                  Decision.Summary_Count := Pending_Dropped;
                  Pending_Dropped        := 0;
               end if;
            end if;
         end if;

         --  2. Adaptacyjna deduplikacja powtarzających się wpisów.
         if Cfg.Dedup_Window_Ms > 0 then
            if Seen.Contains (Key) then
               if Now - Seen.Element (Key).Last_Seen < Dedup_Win then
                  Pending_Dropped  := Pending_Dropped + 1;
                  Dropped_All      := Dropped_All + 1;
                  Decision.Allowed := False;
                  return;
               else
                  Seen.Replace (Key, (Last_Seen => Now));
               end if;
            else
               if Natural (Seen.Length) >= Cfg.Max_Dedup_Keys then
                  Seen.Clear;
               end if;
               Seen.Include (Key, (Last_Seen => Now));
            end if;
         end if;

         --  3. Twardy limit wiadomości w oknie czasowym.
         if Cfg.Max_Per_Window > 0 then
            if Count_In_Window >= Cfg.Max_Per_Window then
               Pending_Dropped  := Pending_Dropped + 1;
               Dropped_All      := Dropped_All + 1;
               Decision.Allowed := False;
               return;
            end if;
            Count_In_Window := Count_In_Window + 1;
         end if;
      end Check;

      procedure Drain_Pending (Count : out Natural) is
      begin
         Count           := Pending_Dropped;
         Pending_Dropped := 0;
      end Drain_Pending;

      function Get_Total_Dropped return Natural is
      begin
         return Dropped_All;
      end Get_Total_Dropped;

   end State;

   procedure Configure (Options : in Limiter_Options) is
   begin
      State.Set_Cfg (Options);
   end Configure;

   function Get_Options return Limiter_Options is
   begin
      return State.Get_Cfg;
   end Get_Options;

   procedure Reset is
   begin
      State.Reset_All;
   end Reset;

   function Allow
     (Logger_Name : in String;
      Level       : in Level_Type;
      Message     : in String;
      Now         : in Ada.Calendar.Time := Ada.Calendar.Clock) return Allow_Decision
   is
      Decision : Allow_Decision;
   begin
      State.Check
        (Key      => Make_Dedup_Key (Logger_Name, Level, Message),
         Level    => Level,
         Now      => Now,
         Decision => Decision);
      return Decision;
   end Allow;

   procedure Drain_Pending_Dropped (Count : out Natural) is
   begin
      State.Drain_Pending (Count);
   end Drain_Pending_Dropped;

   function Total_Dropped return Natural is
   begin
      return State.Get_Total_Dropped;
   end Total_Dropped;

end ChronAda.Limiter;
