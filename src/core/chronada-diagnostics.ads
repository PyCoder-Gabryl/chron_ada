--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Diagnostyka i bezpieczenstwo Paczki 1.1-C:
--                    - Flight Recorder (bufor kolowy DEBUG/TRACE zrzucany
--                      automatycznie przy ERROR/CRITICAL),
--                    - lancuch skrotow SHA-256 (tamper-evident hash chaining),
--                    - progi alertowania w oknie przesuwnym (sliding-window).
--  ============================================================================
--  PATH:             src/core/chronada-diagnostics.ads
--  CREATED:          2026-12-30
--  ============================================================================

with Ada.Calendar;
with Ada.Containers.Vectors;
with ChronAda.Records;

package ChronAda.Diagnostics is
   pragma SPARK_Mode (Off);

   subtype Hash_String is String (1 .. 64);

   Genesis_Hash : constant Hash_String := [others => '0'];

   package Record_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => ChronAda.Records.Log_Record,
      "="          => ChronAda.Records."=");

   type Alert_Hook_Access is access procedure
     (Count     : in Natural;
      Window_Ms : in Positive;
      Min_Level : in Level_Type);

   --  =========================================================================
   --  FLIGHT RECORDER (CZARNA SKRZYNKA / RING BUFFER)
   --  =========================================================================

   procedure Configure_Flight_Recorder
     (Capacity      : in Natural;
      Trigger_Level : in Level_Type := Level_Error);

   function Flight_Recorder_Capacity return Natural;

   function Flight_Recorder_Count return Natural;

   function Flight_Recorder_Trigger return Level_Type;

   procedure Record_Flight_Entry (Rec : in ChronAda.Records.Log_Record);

   --  Gdy Trigger_Level zostanie osiagniety, przenosi bufor (FIFO) do Out_Vec
   --  i czysci go, aby uniknac podwojnych zrzutow.
   procedure Drain_If_Triggered
     (Level   : in  Level_Type;
      Out_Vec : out Record_Vectors.Vector);

   procedure Reset_Flight_Recorder;

   --  =========================================================================
   --  TAMPER-EVIDENT HASH CHAINING (SHA-256)
   --  =========================================================================

   procedure Set_Hash_Chaining (Enabled : in Boolean);

   function Is_Hash_Chaining_Enabled return Boolean;

   procedure Reset_Hash_Chain;

   procedure Compute_Chain_Hashes
     (Level       : in  Level_Type;
      Logger_Name : in  String;
      Message     : in  String;
      Prev_Hash   : out Hash_String;
      Entry_Hash  : out Hash_String);

   function Verify_Hash_Step
     (Prev_Hash     : in Hash_String;
      Level         : in Level_Type;
      Logger_Name   : in String;
      Message       : in String;
      Expected_Hash : in Hash_String) return Boolean;

   --  =========================================================================
   --  SLIDING-WINDOW ALERTING
   --  =========================================================================

   procedure Configure_Alert
     (Threshold : in Natural;
      Window_Ms : in Positive          := 10_000;
      Min_Level : in Level_Type        := Level_Error;
      Hook      : in Alert_Hook_Access := null);

   procedure Set_Alert_Hook (Hook : in Alert_Hook_Access);

   procedure Clear_Alert_Hook;

   procedure Reset_Alerts;

   procedure Evaluate_Alert
     (Level     : in  Level_Type;
      Now       : in  Ada.Calendar.Time := Ada.Calendar.Clock;
      Triggered : out Boolean;
      Hit_Count : out Natural);

   procedure Invoke_Alert_Hook (Hit_Count : in Natural);

   function Alerts_Fired_Count return Natural;

end ChronAda.Diagnostics;
