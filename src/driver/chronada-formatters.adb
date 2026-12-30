--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja formatterów Plain, JSON Lines oraz logfmt
--                    wraz ze ścisłym escapowaniem JSON i cytowaniem logfmt.
--  ============================================================================
--  PATH:             src/driver/chronada-formatters.adb
--  CREATED:          2026-12-27
--  ============================================================================

with Ada.Calendar.Formatting;
with Ada.Calendar.Time_Zones;
with Ada.Characters.Latin_1;
with Ada.Strings.Unbounded;
with ChronAda.Extensions;
with ChronAda.Levels;

package body ChronAda.Formatters is
   pragma SPARK_Mode (Off);

   use Ada.Strings.Unbounded;

   package Latin_1 renames Ada.Characters.Latin_1;

   Masked_Placeholder : constant String := "***";
   Hex_Digits         : constant String := "0123456789abcdef";

   --  Deklaracje zapowiadające procedur pomocniczych wymagane przez -gnatys.
   function Needs_Logfmt_Quotes (Text : in String) return Boolean;
   function To_Hex_Byte (Code : in Natural) return String;
   function Plain_Label (Level : in Level_Type) return String;

   --  =========================================================================
   --  FUNKCJE POMOCNICZE
   --  =========================================================================

   function To_Hex_Byte (Code : in Natural) return String is
      Hi : constant Natural := (Code / 16) mod 16;
      Lo : constant Natural := Code mod 16;
   begin
      return
        [1 => Hex_Digits (Hex_Digits'First + Hi),
         2 => Hex_Digits (Hex_Digits'First + Lo)];
   end To_Hex_Byte;

   function Plain_Label (Level : in Level_Type) return String is
   begin
      if ChronAda.Extensions.Has_Custom_Level (Level) then
         declare
            Name : constant String := ChronAda.Extensions.Custom_Level_Name (Level);
         begin
            if Name'Length < 5 then
               return "[" & Name & [1 .. 5 - Name'Length => ' '] & "]";
            else
               return "[" & Name & "]";
            end if;
         end;
      end if;

      return ChronAda.Levels.To_Label (Level);
   end Plain_Label;

   function Level_Token (Level : in Level_Type) return String is
   begin
      if ChronAda.Extensions.Has_Custom_Level (Level) then
         return ChronAda.Extensions.Custom_Level_Name (Level);
      end if;

      case Level is
         when Level_Trace =>
            return "TRACE";
         when Level_Debug =>
            return "DEBUG";
         when Level_Info =>
            return "INFO";
         when Level_Warn =>
            return "WARN";
         when Level_Error =>
            return "ERROR";
         when Level_Critical =>
            return "CRITICAL";
         when others =>
            declare
               Label : constant ChronAda.Levels.Label_String := ChronAda.Levels.To_Label (Level);
            begin
               return Label (2 .. 5);
            end;
      end case;
   end Level_Token;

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
            Offset := 0;
      end;

      return Ada.Calendar.Formatting.Image
        (Date                  => Stamp,
         Include_Time_Fraction => Include_Fraction,
         Time_Zone             => Offset);
   end Format_Timestamp;

   function Format_ISO_Timestamp
     (Stamp            : in Ada.Calendar.Time;
      Include_Fraction : in Boolean := False) return String
   is
      Result : String := Format_Timestamp (Stamp, Include_Fraction);
   begin
      if Result'Length >= 11 then
         Result (Result'First + 10) := 'T';
      end if;
      return Result;
   end Format_ISO_Timestamp;

   function Escape_Json (Text : in String) return String is
      Result : Unbounded_String;
      Code   : Natural;
   begin
      for Ch of Text loop
         case Ch is
            when '"' =>
               Append (Result, "\""");
            when '\' =>
               Append (Result, "\\");
            when Latin_1.BS =>
               Append (Result, "\b");
            when Latin_1.FF =>
               Append (Result, "\f");
            when Latin_1.LF =>
               Append (Result, "\n");
            when Latin_1.CR =>
               Append (Result, "\r");
            when Latin_1.HT =>
               Append (Result, "\t");
            when others =>
               Code := Character'Pos (Ch);
               if Code < 32 then
                  Append (Result, "\u00");
                  Append (Result, To_Hex_Byte (Code));
               else
                  Append (Result, Ch);
               end if;
         end case;
      end loop;

      return To_String (Result);
   end Escape_Json;

   function Needs_Logfmt_Quotes (Text : in String) return Boolean is
   begin
      if Text'Length = 0 then
         return True;
      end if;

      for Ch of Text loop
         if Ch = ' '
           or else Ch = '='
           or else Ch = '"'
           or else Ch = '\'
           or else Character'Pos (Ch) < 32
         then
            return True;
         end if;
      end loop;

      return False;
   end Needs_Logfmt_Quotes;

   function Format_Logfmt_Value (Text : in String) return String is
      Result : Unbounded_String;
   begin
      if not Needs_Logfmt_Quotes (Text) then
         return Text;
      end if;

      Append (Result, '"');
      for Ch of Text loop
         case Ch is
            when '"' =>
               Append (Result, "\""");
            when '\' =>
               Append (Result, "\\");
            when Latin_1.LF =>
               Append (Result, "\n");
            when Latin_1.CR =>
               Append (Result, "\r");
            when Latin_1.HT =>
               Append (Result, "\t");
            when others =>
               if Character'Pos (Ch) < 32 then
                  Append (Result, ' ');
               else
                  Append (Result, Ch);
               end if;
         end case;
      end loop;
      Append (Result, '"');

      return To_String (Result);
   end Format_Logfmt_Value;

   --  =========================================================================
   --  PLAIN_FORMATTER
   --  =========================================================================

   overriding function Format
     (Self : in Plain_Formatter;
      Rec  : in ChronAda.Records.Log_Record) return String
   is
      Use_Fraction : constant Boolean := Self.Include_Time_Fraction or else Rec.Verbose;
      Result       : Unbounded_String :=
        To_Unbounded_String
          (Format_Timestamp (Rec.Timestamp, Use_Fraction)
           & " "
           & Plain_Label (Rec.Level));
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

   --  =========================================================================
   --  JSON_FORMATTER (RFC 8259 JSON Lines)
   --  =========================================================================

   overriding function Format
     (Self : in Json_Formatter;
      Rec  : in ChronAda.Records.Log_Record) return String
   is
      Use_Fraction : constant Boolean := Self.Include_Time_Fraction or else Rec.Verbose;
      Level_Img    : constant String  := Level_Type'Image (Rec.Level);
      Result       : Unbounded_String;
      First_Field  : Boolean := True;
   begin
      Append (Result, "{""ts"":""");
      Append (Result, Escape_Json (Format_ISO_Timestamp (Rec.Timestamp, Use_Fraction)));
      Append (Result, """,""level"":""");
      Append (Result, Escape_Json (Level_Token (Rec.Level)));
      Append (Result, """,""level_num"":");
      Append (Result, Level_Img (Level_Img'First + 1 .. Level_Img'Last));

      if Length (Rec.Logger_Name) > 0 then
         Append (Result, ",""logger"":""");
         Append (Result, Escape_Json (To_String (Rec.Logger_Name)));
         Append (Result, '"');
      end if;

      if Rec.Verbose and then Length (Rec.Source) > 0 then
         Append (Result, ",""src"":""");
         Append (Result, Escape_Json (To_String (Rec.Source)));
         Append (Result, '"');
      end if;

      if Rec.Verbose and then Length (Rec.Task_Name) > 0 then
         Append (Result, ",""task"":""");
         Append (Result, Escape_Json (To_String (Rec.Task_Name)));
         Append (Result, '"');
      end if;

      Append (Result, ",""msg"":""");
      Append (Result, Escape_Json (To_String (Rec.Message)));
      Append (Result, '"');

      if not Rec.Fields.Is_Empty then
         Append (Result, ",""fields"":{");
         for Field of Rec.Fields loop
            if First_Field then
               First_Field := False;
            else
               Append (Result, ',');
            end if;

            Append (Result, '"');
            Append (Result, Escape_Json (Key_Of (Field)));
            Append (Result, """:");
            if Is_Sensitive (Field) then
               Append (Result, '"');
               Append (Result, Masked_Placeholder);
               Append (Result, '"');
            else
               case Kind_Of (Field) is
                  when Field_String =>
                     Append (Result, '"');
                     Append (Result, Escape_Json (Value_Of (Field)));
                     Append (Result, '"');
                  when Field_Integer | Field_Boolean | Field_Float =>
                     Append (Result, Value_Of (Field));
               end case;
            end if;
         end loop;
         Append (Result, '}');
      end if;

      Append (Result, '}');
      return To_String (Result);
   end Format;

   --  =========================================================================
   --  LOGFMT_FORMATTER (structlog-style key=value)
   --  =========================================================================

   overriding function Format
     (Self : in Logfmt_Formatter;
      Rec  : in ChronAda.Records.Log_Record) return String
   is
      Use_Fraction : constant Boolean := Self.Include_Time_Fraction or else Rec.Verbose;
      Result       : Unbounded_String;
   begin
      Append (Result, "ts=");
      Append (Result, Format_ISO_Timestamp (Rec.Timestamp, Use_Fraction));
      Append (Result, " level=");
      Append (Result, Level_Token (Rec.Level));

      if Length (Rec.Logger_Name) > 0 then
         Append (Result, " logger=");
         Append (Result, Format_Logfmt_Value (To_String (Rec.Logger_Name)));
      end if;

      if Rec.Verbose and then Length (Rec.Source) > 0 then
         Append (Result, " src=");
         Append (Result, Format_Logfmt_Value (To_String (Rec.Source)));
      end if;

      if Rec.Verbose and then Length (Rec.Task_Name) > 0 then
         Append (Result, " task=");
         Append (Result, Format_Logfmt_Value (To_String (Rec.Task_Name)));
      end if;

      Append (Result, " msg=");
      Append (Result, Format_Logfmt_Value (To_String (Rec.Message)));

      for Field of Rec.Fields loop
         Append (Result, ' ');
         Append (Result, Key_Of (Field));
         Append (Result, '=');
         if Is_Sensitive (Field) then
            Append (Result, Masked_Placeholder);
         else
            Append (Result, Format_Logfmt_Value (Value_Of (Field)));
         end if;
      end loop;

      return To_String (Result);
   end Format;

end ChronAda.Formatters;
