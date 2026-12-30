--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Rozszerzenia Paczki 8 (SPARK_Mode => Off):
--                    - nazwane własne poziomy liczbowe (np. 35 -> "AUDIT"),
--                    - statystyki loggera i raport tekstowy,
--                    - sampling (1 na N dla poziomów <= Up_To_Level),
--                    - dziedziczony Request_ID,
--                    - lekki hook / callback wywoływany poza zamkiem I/O.
--  ============================================================================
--  PATH:             src/core/chronada-extensions.ads
--  CREATED:          2026-12-29
--  ============================================================================

package ChronAda.Extensions is
   pragma SPARK_Mode (Off);

   --  =========================================================================
   --  HOOK / CALLBACK
   --  =========================================================================

   type Log_Hook_Access is access procedure
     (Level       : in Level_Type;
      Logger_Name : in String;
      Message     : in String);

   procedure Set_Hook (Hook : in Log_Hook_Access);
   procedure Clear_Hook;
   procedure Invoke_Hook
     (Level       : in Level_Type;
      Logger_Name : in String;
      Message     : in String);

   --  =========================================================================
   --  NAZWANE WŁASNE POZIOMY NUMERYCZNE
   --  =========================================================================

   procedure Register_Level
     (Level : in Level_Type;
      Name  : in String);

   function Has_Custom_Level (Level : in Level_Type) return Boolean;
   function Custom_Level_Name (Level : in Level_Type) return String;
   function Lookup_Level_By_Name
     (Name  : in  String;
      Found : out Boolean) return Level_Type;
   procedure Reset_Custom_Levels;

   --  =========================================================================
   --  STATYSTYKI LOGGERA
   --  =========================================================================

   procedure Record_Emitted (Level : in Level_Type);
   procedure Record_Dropped_Limiter;
   procedure Record_Dropped_Sampling;
   procedure Record_Sink_Error;

   function Emitted_Count return Natural;
   function Emitted_Count (Level : in Level_Type) return Natural;
   function Dropped_Limiter_Count return Natural;
   function Dropped_Sampling_Count return Natural;
   function Sink_Error_Count return Natural;
   function Stats_Report return String;
   procedure Reset_Stats;

   --  =========================================================================
   --  SAMPLING (1 NA N)
   --  =========================================================================

   procedure Set_Sampling
     (Every_N     : in Positive   := 1;
      Up_To_Level : in Level_Type := Level_Debug);

   function Allow_Sample (Level : in Level_Type) return Boolean;
   procedure Reset_Sampling;

   --  =========================================================================
   --  REQUEST_ID / DZIEDZICZONY KONTEKST
   --  =========================================================================

   procedure Set_Request_Id (Id : in String);
   procedure Clear_Request_Id;
   function Current_Request_Id return String;

   --  =========================================================================
   --  LOGOWANIE JEDNORAZOWE (Info_Once / Warn_Once)
   --  =========================================================================

   function Should_Emit_Once
     (Logger_Name : in String;
      Level       : in Level_Type;
      Message     : in String) return Boolean;

   procedure Reset_Once;

end ChronAda.Extensions;
