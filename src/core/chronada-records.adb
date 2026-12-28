--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja konstruktora rekordu logu.
--  ============================================================================
--  PATH:             src/core/chronada-records.adb
--  CREATED:          2026-12-27
--  ============================================================================

package body ChronAda.Records is
   pragma SPARK_Mode (Off);

   use Ada.Strings.Unbounded;

   --  =========================================================================
   --  IMPLEMENTACJA PRYWATNA
   --  =========================================================================

   function Make_Record
     (Timestamp   : in Ada.Calendar.Time;
      Level       : in Level_Type;
      Message     : in String;
      Fields      : in Field_Array := No_Fields;
      Logger_Name : in String      := "";
      Verbose     : in Boolean     := False;
      Task_Name   : in String      := "";
      Source      : in String      := "") return Log_Record
   is
      Rec : Log_Record;
   begin
      Rec.Timestamp   := Timestamp;
      Rec.Level       := Level;
      Rec.Logger_Name := To_Unbounded_String (Logger_Name);
      Rec.Message     := To_Unbounded_String (Message);
      Rec.Verbose     := Verbose;
      Rec.Task_Name   := To_Unbounded_String (Task_Name);
      Rec.Source      := To_Unbounded_String (Source);

      if Fields'Length > 0 then
         Rec.Fields.Reserve_Capacity (Fields'Length);
         for Field of Fields loop
            Rec.Fields.Append (Field);
         end loop;
      end if;

      return Rec;
   end Make_Record;

end ChronAda.Records;
