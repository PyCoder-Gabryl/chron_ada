--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja Flight Recordera, SHA-256 Hash Chainingu
--                    oraz alertowania w oknie przesuwnym.
--  ============================================================================
--  PATH:             src/core/chronada-diagnostics.adb
--  CREATED:          2026-12-30
--  ============================================================================

with GNAT.SHA256;

package body ChronAda.Diagnostics is
   pragma SPARK_Mode (Off);

   use type Ada.Calendar.Time;

   package Time_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Ada.Calendar.Time);

   function Digest_Step
     (Prev_Hash   : in Hash_String;
      Level       : in Level_Type;
      Logger_Name : in String;
      Message     : in String) return Hash_String;

   protected State is
      procedure Set_FR (Capacity : in Natural; Trigger : in Level_Type);
      function Get_FR_Cap return Natural;
      function Get_FR_Count return Natural;
      function Get_FR_Trigger return Level_Type;
      procedure Push_FR (Rec : in ChronAda.Records.Log_Record);
      procedure Drain_FR (Level : in Level_Type; Out_Vec : out Record_Vectors.Vector);
      procedure Clear_FR;

      procedure Set_Hash_On (Enabled : in Boolean);
      function Get_Hash_On return Boolean;
      procedure Clear_Hash;
      procedure Next_Hash
        (Level       : in  Level_Type;
         Logger_Name : in  String;
         Message     : in  String;
         Prev_Hash   : out Hash_String;
         Entry_Hash  : out Hash_String);

      procedure Set_Alert
        (Threshold : in Natural;
         Window_Ms : in Positive;
         Min_Level : in Level_Type;
         Hook      : in Alert_Hook_Access);
      procedure Set_Hook_Only (Hook : in Alert_Hook_Access);
      procedure Clear_Alert_State;
      procedure Eval_Alert
        (Level     : in  Level_Type;
         Now       : in  Ada.Calendar.Time;
         Triggered : out Boolean;
         Hit_Count : out Natural);
      procedure Get_Hook_Meta
        (Hook      : out Alert_Hook_Access;
         Window_Ms : out Positive;
         Min_Level : out Level_Type);
      function Get_Alerts_Fired return Natural;
   private
      FR_Capacity     : Natural             := 0;
      FR_Trigger      : Level_Type          := Level_Error;
      FR_Items        : Record_Vectors.Vector;

      Hash_Enabled    : Boolean             := False;
      Last_Hash       : Hash_String         := Genesis_Hash;

      Alert_Threshold : Natural             := 0;
      Alert_Window_Ms : Positive            := 10_000;
      Alert_Min_Level : Level_Type          := Level_Error;
      Alert_Hook      : Alert_Hook_Access   := null;
      Alert_Hits      : Time_Vectors.Vector;
      Alerts_Fired    : Natural             := 0;
   end State;

   function Digest_Step
     (Prev_Hash   : in Hash_String;
      Level       : in Level_Type;
      Logger_Name : in String;
      Message     : in String) return Hash_String is
   begin
      return GNAT.SHA256.Digest (Prev_Hash & "|" & Level_Type'Image (Level) & "|" & Logger_Name & "|" & Message);
   end Digest_Step;

   protected body State is

      procedure Set_FR (Capacity : in Natural; Trigger : in Level_Type) is
      begin
         FR_Capacity := Capacity;
         FR_Trigger  := Trigger;
         if Capacity = 0 then
            FR_Items.Clear;
         else
            while Natural (FR_Items.Length) > FR_Capacity loop
               FR_Items.Delete_First;
            end loop;
         end if;
      end Set_FR;

      function Get_FR_Cap return Natural is
      begin
         return FR_Capacity;
      end Get_FR_Cap;

      function Get_FR_Count return Natural is
      begin
         return Natural (FR_Items.Length);
      end Get_FR_Count;

      function Get_FR_Trigger return Level_Type is
      begin
         return FR_Trigger;
      end Get_FR_Trigger;

      procedure Push_FR (Rec : in ChronAda.Records.Log_Record) is
         Copy : ChronAda.Records.Log_Record := Rec;
      begin
         if FR_Capacity = 0 then
            return;
         end if;

         while Natural (FR_Items.Length) >= FR_Capacity loop
            FR_Items.Delete_First;
         end loop;

         Copy.Fields.Append (KV_Bool ("flight_recorder", True));
         FR_Items.Append (Copy);
      end Push_FR;

      procedure Drain_FR (Level : in Level_Type; Out_Vec : out Record_Vectors.Vector) is
      begin
         Out_Vec.Clear;
         if FR_Capacity = 0 or else Level < FR_Trigger or else FR_Items.Is_Empty then
            return;
         end if;

         Out_Vec := FR_Items;
         FR_Items.Clear;
      end Drain_FR;

      procedure Clear_FR is
      begin
         FR_Items.Clear;
      end Clear_FR;

      procedure Set_Hash_On (Enabled : in Boolean) is
      begin
         Hash_Enabled := Enabled;
      end Set_Hash_On;

      function Get_Hash_On return Boolean is
      begin
         return Hash_Enabled;
      end Get_Hash_On;

      procedure Clear_Hash is
      begin
         Last_Hash := Genesis_Hash;
      end Clear_Hash;

      procedure Next_Hash
        (Level       : in  Level_Type;
         Logger_Name : in  String;
         Message     : in  String;
         Prev_Hash   : out Hash_String;
         Entry_Hash  : out Hash_String) is
      begin
         Prev_Hash  := Last_Hash;
         Entry_Hash := Digest_Step (Last_Hash, Level, Logger_Name, Message);
         Last_Hash  := Entry_Hash;
      end Next_Hash;

      procedure Set_Alert
        (Threshold : in Natural;
         Window_Ms : in Positive;
         Min_Level : in Level_Type;
         Hook      : in Alert_Hook_Access) is
      begin
         Alert_Threshold := Threshold;
         Alert_Window_Ms := Window_Ms;
         Alert_Min_Level := Min_Level;
         if Hook /= null then
            Alert_Hook := Hook;
         end if;
         Alert_Hits.Clear;
      end Set_Alert;

      procedure Set_Hook_Only (Hook : in Alert_Hook_Access) is
      begin
         Alert_Hook := Hook;
      end Set_Hook_Only;

      procedure Clear_Alert_State is
      begin
         Alert_Threshold := 0;
         Alert_Window_Ms := 10_000;
         Alert_Min_Level := Level_Error;
         Alert_Hook      := null;
         Alert_Hits.Clear;
         Alerts_Fired    := 0;
      end Clear_Alert_State;

      procedure Eval_Alert
        (Level     : in  Level_Type;
         Now       : in  Ada.Calendar.Time;
         Triggered : out Boolean;
         Hit_Count : out Natural)
      is
         Win : constant Duration := Duration (Alert_Window_Ms) / 1_000.0;
      begin
         Triggered := False;
         Hit_Count := 0;

         if Alert_Threshold = 0 or else Level < Alert_Min_Level then
            return;
         end if;

         while not Alert_Hits.Is_Empty and then Now - Alert_Hits.First_Element > Win loop
            Alert_Hits.Delete_First;
         end loop;

         Alert_Hits.Append (Now);

         if Natural (Alert_Hits.Length) >= Alert_Threshold then
            Triggered    := True;
            Hit_Count    := Natural (Alert_Hits.Length);
            Alerts_Fired := Alerts_Fired + 1;
            Alert_Hits.Clear;
         end if;
      end Eval_Alert;

      procedure Get_Hook_Meta
        (Hook      : out Alert_Hook_Access;
         Window_Ms : out Positive;
         Min_Level : out Level_Type) is
      begin
         Hook      := Alert_Hook;
         Window_Ms := Alert_Window_Ms;
         Min_Level := Alert_Min_Level;
      end Get_Hook_Meta;

      function Get_Alerts_Fired return Natural is
      begin
         return Alerts_Fired;
      end Get_Alerts_Fired;

   end State;

   --  =========================================================================
   --  PUBLICZNE API
   --  =========================================================================

   procedure Configure_Flight_Recorder
     (Capacity      : in Natural;
      Trigger_Level : in Level_Type := Level_Error) is
   begin
      State.Set_FR (Capacity, Trigger_Level);
   end Configure_Flight_Recorder;

   function Flight_Recorder_Capacity return Natural is
   begin
      return State.Get_FR_Cap;
   end Flight_Recorder_Capacity;

   function Flight_Recorder_Count return Natural is
   begin
      return State.Get_FR_Count;
   end Flight_Recorder_Count;

   function Flight_Recorder_Trigger return Level_Type is
   begin
      return State.Get_FR_Trigger;
   end Flight_Recorder_Trigger;

   procedure Record_Flight_Entry (Rec : in ChronAda.Records.Log_Record) is
   begin
      State.Push_FR (Rec);
   end Record_Flight_Entry;

   procedure Drain_If_Triggered
     (Level   : in  Level_Type;
      Out_Vec : out Record_Vectors.Vector) is
   begin
      State.Drain_FR (Level, Out_Vec);
   end Drain_If_Triggered;

   procedure Reset_Flight_Recorder is
   begin
      State.Clear_FR;
   end Reset_Flight_Recorder;

   procedure Set_Hash_Chaining (Enabled : in Boolean) is
   begin
      State.Set_Hash_On (Enabled);
   end Set_Hash_Chaining;

   function Is_Hash_Chaining_Enabled return Boolean is
   begin
      return State.Get_Hash_On;
   end Is_Hash_Chaining_Enabled;

   procedure Reset_Hash_Chain is
   begin
      State.Clear_Hash;
   end Reset_Hash_Chain;

   procedure Compute_Chain_Hashes
     (Level       : in  Level_Type;
      Logger_Name : in  String;
      Message     : in  String;
      Prev_Hash   : out Hash_String;
      Entry_Hash  : out Hash_String) is
   begin
      State.Next_Hash (Level, Logger_Name, Message, Prev_Hash, Entry_Hash);
   end Compute_Chain_Hashes;

   function Verify_Hash_Step
     (Prev_Hash     : in Hash_String;
      Level         : in Level_Type;
      Logger_Name   : in String;
      Message       : in String;
      Expected_Hash : in Hash_String) return Boolean is
   begin
      return Digest_Step (Prev_Hash, Level, Logger_Name, Message) = Expected_Hash;
   end Verify_Hash_Step;

   procedure Configure_Alert
     (Threshold : in Natural;
      Window_Ms : in Positive          := 10_000;
      Min_Level : in Level_Type        := Level_Error;
      Hook      : in Alert_Hook_Access := null) is
   begin
      State.Set_Alert (Threshold, Window_Ms, Min_Level, Hook);
   end Configure_Alert;

   procedure Set_Alert_Hook (Hook : in Alert_Hook_Access) is
   begin
      State.Set_Hook_Only (Hook);
   end Set_Alert_Hook;

   procedure Clear_Alert_Hook is
   begin
      State.Set_Hook_Only (null);
   end Clear_Alert_Hook;

   procedure Reset_Alerts is
   begin
      State.Clear_Alert_State;
   end Reset_Alerts;

   procedure Evaluate_Alert
     (Level     : in  Level_Type;
      Now       : in  Ada.Calendar.Time := Ada.Calendar.Clock;
      Triggered : out Boolean;
      Hit_Count : out Natural) is
   begin
      State.Eval_Alert (Level, Now, Triggered, Hit_Count);
   end Evaluate_Alert;

   procedure Invoke_Alert_Hook (Hit_Count : in Natural) is
      Hook      : Alert_Hook_Access := null;
      Window_Ms : Positive          := 10_000;
      Min_Level : Level_Type        := Level_Error;
   begin
      State.Get_Hook_Meta (Hook, Window_Ms, Min_Level);
      if Hook /= null then
         begin
            Hook (Hit_Count, Window_Ms, Min_Level);
         exception
            when others =>
               null;
         end;
      end if;
   end Invoke_Alert_Hook;

   function Alerts_Fired_Count return Natural is
   begin
      return State.Get_Alerts_Fired;
   end Alerts_Fired_Count;

end ChronAda.Diagnostics;
