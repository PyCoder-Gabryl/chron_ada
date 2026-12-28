--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja formattera Plain_Formatter i formatowania
--                    znaczników czasu z odpornością na nieznaną strefę czasową.
--  ============================================================================
--  PATH:             src/driver/chronada-formatters.adb
--  CREATED:          2026-12-27
--  ============================================================================

with Ada.Calendar.Formatting;
with Ada.Calendar.Time_Zones;
with Ada.Strings.Unbounded;
with ChronAda.Levels;

package body ChronAda.Formatters is
   pragma SPARK_Mode (Off);

   use Ada.Strings.Unbounded;

   Masked_Placeholder : constant String := "***";

   --  =========================================================================
   --  IMPLEMENTACJA PRYWATNA
   --  =========================================================================

   function Format_Timestamp
     (Stamp            : in Ada.Calendar.Time;
      Include_Fraction : in Boolean := False) return String
   is
      Offset : Ada.Calendar.Time_Zones.Time_Offset := 0;
   begin
      begin
         Offset := Ada.Calendar.Time_Zones.UTC_Time_Offset (Stamp);
      exception
         when Ada.Calendar.Time_Zones.Unknown_Zone_Error =>
            --  W razie braku informacji o strefie czasowej bezpiecznie używamy UTC.
            Offset := 0;
      end;

      return Ada.Calendar.Formatting.Image
        (Date                  => Stamp,
         Include_Time_Fraction => Include_Fraction,
         Time_Zone             => Offset);
   end Format_Timestamp;

   overriding function Format
     (Self : in Plain_Formatter;
      Rec  : in ChronAda.Records.Log_Record) return String
   is
      Use_Fraction : constant Boolean := Self.Include_Time_Fraction or else Rec.Verbose;
      Result       : Unbounded_String :=
        To_Unbounded_String
          (Format_Timestamp (Rec.Timestamp, Use_Fraction)
           & " "
           & ChronAda.Levels.To_Label (Rec.Level));
      First_Field  : Boolean := True;
   begin
      if Length (Rec.Logger_Name) > 0 then
         Append (Result, " [");
         Append (Result, Rec.Logger_Name);
         Append (Result, "]");
      end if;

      if Rec.Verbose and then (Length (Rec.Source) > 0 or else Length (Rec.Task_Name) > 0) then
         Append (Result, " (");
         if Length (Rec.Source) > 0 then
            Append (Result, "src=");
            Append (Result, Rec.Source);
         end if;
         if Length (Rec.Source) > 0 and then Length (Rec.Task_Name) > 0 then
            Append (Result, " ");
         end if;
         if Length (Rec.Task_Name) > 0 then
            Append (Result, "task=");
            Append (Result, Rec.Task_Name);
         end if;
         Append (Result, ")");
      end if;

      Append (Result, " ");
      Append (Result, Rec.Message);

      if not Rec.Fields.Is_Empty then
         Append (Result, " | ");
         for Field of Rec.Fields loop
            if First_Field then
               First_Field := False;
            else
               Append (Result, " ");
            end if;

            Append (Result, Key_Of (Field));
            Append (Result, "=");
            if Is_Sensitive (Field) then
               Append (Result, Masked_Placeholder);
            else
               Append (Result, Value_Of (Field));
            end if;
         end loop;
      end if;

      return To_String (Result);
   end Format;

end ChronAda.Formatters;
