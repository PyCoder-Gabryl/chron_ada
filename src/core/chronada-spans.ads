--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Spany czasu trwania (RAII oparte o Limited_Controlled)
--                    z monotonicznym zegarem Ada.Real_Time. Automatycznie
--                    logują koniec operacji z polem duration_ms również wtedy,
--                    gdy blok kodu zakończy się wyjątkiem.
--  ============================================================================
--  PATH:             src/core/chronada-spans.ads
--  CREATED:          2026-12-30
--  ============================================================================

private with Ada.Finalization;
private with Ada.Real_Time;
private with Ada.Strings.Unbounded;

package ChronAda.Spans is
   pragma SPARK_Mode (Off);

   type Span_Type is limited private;

   --  Tworzy span dla globalnego loggera (domyślnie Level_Debug).
   --  Log_Start => True dodatkowo zapisuje linię startu operacji.
   function Start_Span
     (Name        : in String;
      Level       : in Level_Type := Level_Debug;
      Log_Start   : in Boolean    := False;
      Logger_Name : in String     := "") return Span_Type;

   --  Tworzy span przypisany do konkretnej gałęzi loggera.
   function Start_Span
     (Logger    : in Logger_Type;
      Name      : in String;
      Level     : in Level_Type := Level_Debug;
      Log_Start : in Boolean    := False) return Span_Type;

   --  Opcjonalne ręczne zamknięcie spana z dodatkowymi polami kontekstowymi.
   --  Późniejsze automatyczne Finalize nie utworzy duplikatu.
   procedure Finish
     (Self   : in out Span_Type;
      Fields : in     Field_Array := No_Fields);

private

   type Span_Type is new Ada.Finalization.Limited_Controlled with record
      Name        : Ada.Strings.Unbounded.Unbounded_String;
      Logger_Name : Ada.Strings.Unbounded.Unbounded_String;
      Level       : Level_Type         := Level_Debug;
      Started_At  : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
      Closed      : Boolean            := True;
   end record;

   overriding procedure Finalize (Self : in out Span_Type);

end ChronAda.Spans;
