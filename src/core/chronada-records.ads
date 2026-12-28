--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Struktura pojedynczego rekordu logu przekazywanego
--                    do formatterów i sinków (poziom, gałąź, czas, pola
--                    kontekstowe oraz opcjonalne metadane Verbose).
--  ============================================================================
--  PATH:             src/core/chronada-records.ads
--  CREATED:          2026-12-27
--  ============================================================================

with Ada.Calendar;
with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;

package ChronAda.Records is
   pragma SPARK_Mode (Off);

   --  =========================================================================
   --  SEKCJA DEFINICJI
   --  =========================================================================

   package Field_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Field_Type);

   --  Pełny, samodzielny rekord zdarzenia logowania.
   type Log_Record is record
      Timestamp   : Ada.Calendar.Time := Ada.Calendar.Time_Of (2000, 1, 1, 0.0);
      Level       : Level_Type        := Level_Info;
      Logger_Name : Ada.Strings.Unbounded.Unbounded_String;
      Message     : Ada.Strings.Unbounded.Unbounded_String;
      Fields      : Field_Vectors.Vector;
      Verbose     : Boolean           := False;
      Task_Name   : Ada.Strings.Unbounded.Unbounded_String;
      Source      : Ada.Strings.Unbounded.Unbounded_String;
   end record;

   --  =========================================================================
   --  PUBLICZNY INTERFEJS
   --  =========================================================================

   --  Buduje rekord logu zachowując kolejność pól kontekstowych.
   function Make_Record
     (Timestamp   : in Ada.Calendar.Time;
      Level       : in Level_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Logger_Name : in String      := "";
      Verbose     : in Boolean     := False;
      Task_Name   : in String      := "";
      Source      : in String      := "") return Log_Record;

end ChronAda.Records;
