--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja mechanizmów bezpieczeństwa danych:
--                    run_id, UTF-8 safe truncation oraz chronionego rejestru
--                    kluczy wrażliwych.
--  ============================================================================
--  PATH:             src/core/chronada-safety.adb
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Characters.Handling;
with Ada.Containers.Indefinite_Vectors;
with Ada.Strings.Fixed;
with ChronAda.Formatters;

package body ChronAda.Safety is
   pragma SPARK_Mode (Off);

   package Key_Vectors is new Ada.Containers.Indefinite_Vectors
     (Index_Type   => Positive,
      Element_Type => String);

   --  Deklaracje zapowiadające procedur pomocniczych wymagane przez -gnatys.
   function Pad_4 (Num : in Natural) return String;
   function Backoff_UTF8 (Text : in String; Last_Idx : in Natural) return Natural;

   protected Security_State is
      procedure Next_Seq (Val : out Natural);
      procedure Set_Max_Len (Max_Length : in Natural);
      function Get_Max_Len return Natural;
      procedure Set_Max_Field_Len (Max_Length : in Natural);
      function Get_Max_Field_Len return Natural;
      procedure Set_Mask (Enabled : in Boolean);
      function Get_Mask return Boolean;
      procedure Reset_Keys;
      procedure Add_Key (Lower_Key : in String);
      function Matches_Key (Lower_Key : in String) return Boolean;
   private
      Initialized : Boolean          := False;
      Run_Seq     : Natural          := 0;
      Max_Len     : Natural          := Default_Max_Message_Length;
      Max_Fld_Len : Natural          := Default_Max_Field_Value_Length;
      Auto_Mask   : Boolean          := True;
      Keys        : Key_Vectors.Vector;
   end Security_State;

   --  =========================================================================
   --  POMOCNICZE
   --  =========================================================================

   function Pad_4 (Num : in Natural) return String is
      Img : constant String := Natural'Image (Num mod 10_000);
      Raw : constant String := Img (Img'First + 1 .. Img'Last);
   begin
      if Raw'Length = 1 then
         return "000" & Raw;
      elsif Raw'Length = 2 then
         return "00" & Raw;
      elsif Raw'Length = 3 then
         return "0" & Raw;
      else
         return Raw;
      end if;
   end Pad_4;

   function Backoff_UTF8 (Text : in String; Last_Idx : in Natural) return Natural is
      Idx : Natural := Last_Idx;
   begin
      if Idx < Text'First then
         return Text'First - 1;
      end if;

      --  Cofnij się przed bajty kontynuacji UTF-8 (10xxxxxx, czyli 128..191),
      --  a jeśli ucięty został bajt wiodący wielobajtowego znaku, cofnij też jego.
      if Idx < Text'Last and then Character'Pos (Text (Idx + 1)) in 128 .. 191 then
         while Idx >= Text'First and then Character'Pos (Text (Idx)) in 128 .. 191 loop
            Idx := Idx - 1;
         end loop;
         if Idx >= Text'First and then Character'Pos (Text (Idx)) >= 192 then
            Idx := Idx - 1;
         end if;
      end if;

      return Idx;
   end Backoff_UTF8;

   --  =========================================================================
   --  OBIEKT CHRONIONY
   --  =========================================================================

   protected body Security_State is

      procedure Ensure_Defaults is
      begin
         if not Initialized then
            Initialized := True;
            Keys.Clear;
            Keys.Append ("password");
            Keys.Append ("passwd");
            Keys.Append ("secret");
            Keys.Append ("token");
            Keys.Append ("api_key");
            Keys.Append ("apikey");
            Keys.Append ("authorization");
         end if;
      end Ensure_Defaults;

      procedure Next_Seq (Val : out Natural) is
      begin
         Run_Seq := Run_Seq + 1;
         Val     := Run_Seq;
      end Next_Seq;

      procedure Set_Max_Len (Max_Length : in Natural) is
      begin
         Max_Len := Max_Length;
      end Set_Max_Len;

      function Get_Max_Len return Natural is
      begin
         return Max_Len;
      end Get_Max_Len;

      procedure Set_Max_Field_Len (Max_Length : in Natural) is
      begin
         Max_Fld_Len := Max_Length;
      end Set_Max_Field_Len;

      function Get_Max_Field_Len return Natural is
      begin
         return Max_Fld_Len;
      end Get_Max_Field_Len;

      procedure Set_Mask (Enabled : in Boolean) is
      begin
         Auto_Mask := Enabled;
      end Set_Mask;

      function Get_Mask return Boolean is
      begin
         return Auto_Mask;
      end Get_Mask;

      procedure Reset_Keys is
      begin
         Initialized := False;
         Ensure_Defaults;
      end Reset_Keys;

      procedure Add_Key (Lower_Key : in String) is
      begin
         Ensure_Defaults;
         if Lower_Key'Length = 0 then
            return;
         end if;

         for Existing of Keys loop
            if Existing = Lower_Key then
               return;
            end if;
         end loop;

         Keys.Append (Lower_Key);
      end Add_Key;

      function Matches_Key (Lower_Key : in String) return Boolean is
      begin
         if not Auto_Mask or else Lower_Key'Length = 0 then
            return False;
         end if;

         for Pattern of Keys loop
            if Ada.Strings.Fixed.Index (Lower_Key, Pattern) > 0 then
               return True;
            end if;
         end loop;

         return False;
      end Matches_Key;

   end Security_State;

   --  =========================================================================
   --  PUBLICZNE API
   --  =========================================================================

   function Generate_Run_Id (Stamp : in Ada.Calendar.Time) return String is
      ISO : constant String := ChronAda.Formatters.Format_ISO_Timestamp (Stamp, Include_Fraction => False);
      Seq : Natural         := 0;
   begin
      Security_State.Next_Seq (Seq);
      return
        ISO (ISO'First .. ISO'First + 3)
        & ISO (ISO'First + 5 .. ISO'First + 6)
        & ISO (ISO'First + 8 .. ISO'First + 9)
        & "T"
        & ISO (ISO'First + 11 .. ISO'First + 12)
        & ISO (ISO'First + 14 .. ISO'First + 15)
        & ISO (ISO'First + 17 .. ISO'First + 18)
        & "-"
        & Pad_4 (Seq);
   end Generate_Run_Id;

   function Truncate_UTF8_Safe
     (Text       : in String;
      Max_Length : in Natural) return String is
   begin
      if Max_Length = 0 or else Text'Length <= Max_Length then
         return Text;
      end if;

      if Max_Length <= Truncated_Suffix'Length then
         declare
            Cut : constant Natural := Backoff_UTF8 (Text, Text'First + Max_Length - 1);
         begin
            if Cut < Text'First then
               return "";
            end if;
            return Text (Text'First .. Cut);
         end;
      end if;

      declare
         Budget : constant Natural := Max_Length - Truncated_Suffix'Length;
         Cut    : constant Natural := Backoff_UTF8 (Text, Text'First + Budget - 1);
      begin
         if Cut < Text'First then
            return Truncated_Suffix;
         end if;
         return Text (Text'First .. Cut) & Truncated_Suffix;
      end;
   end Truncate_UTF8_Safe;

   procedure Set_Max_Message_Length (Max_Length : in Natural) is
   begin
      Security_State.Set_Max_Len (Max_Length);
   end Set_Max_Message_Length;

   function Get_Max_Message_Length return Natural is
   begin
      return Security_State.Get_Max_Len;
   end Get_Max_Message_Length;

   procedure Set_Max_Field_Value_Length (Max_Length : in Natural) is
   begin
      Security_State.Set_Max_Field_Len (Max_Length);
   end Set_Max_Field_Value_Length;

   function Get_Max_Field_Value_Length return Natural is
   begin
      return Security_State.Get_Max_Field_Len;
   end Get_Max_Field_Value_Length;

   procedure Set_Auto_Mask (Enabled : in Boolean) is
   begin
      Security_State.Set_Mask (Enabled);
   end Set_Auto_Mask;

   function Get_Auto_Mask return Boolean is
   begin
      return Security_State.Get_Mask;
   end Get_Auto_Mask;

   procedure Reset_Sensitive_Keys is
   begin
      Security_State.Reset_Keys;
   end Reset_Sensitive_Keys;

   procedure Add_Sensitive_Key (Key : in String) is
   begin
      Security_State.Add_Key (Ada.Characters.Handling.To_Lower (Key));
   end Add_Sensitive_Key;

   function Is_Sensitive_Key (Key : in String) return Boolean is
   begin
      return Security_State.Matches_Key (Ada.Characters.Handling.To_Lower (Key));
   end Is_Sensitive_Key;

   function Sanitize_Fields (Fields : in Field_Array) return Field_Array is
      Result    : Field_Array (Fields'Range) := Fields;
      Mask_On   : constant Boolean := Security_State.Get_Mask;
      Fld_Limit : constant Natural := Security_State.Get_Max_Field_Len;
   begin
      for Idx in Result'Range loop
         if Mask_On
           and then not Is_Sensitive (Result (Idx))
           and then Is_Sensitive_Key (Key_Of (Result (Idx)))
         then
            Result (Idx) := Secret (Key_Of (Result (Idx)), Value_Of (Result (Idx)));
         elsif Fld_Limit > 0
           and then not Is_Sensitive (Result (Idx))
           and then Kind_Of (Result (Idx)) = Field_String
           and then Key_Of (Result (Idx)) /= "exc_info"
           and then Value_Of (Result (Idx))'Length > Fld_Limit
         then
            Result (Idx) := KV
              (Key_Of (Result (Idx)),
               Truncate_UTF8_Safe (Value_Of (Result (Idx)), Fld_Limit));
         end if;
      end loop;

      return Result;
   end Sanitize_Fields;

begin
   Security_State.Reset_Keys;
end ChronAda.Safety;
