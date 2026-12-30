--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Bezpieczeństwo danych i ochrona zasobów dla ChronAda:
--                    - generowanie unikalnego run_id dla sesji,
--                    - bezpieczne przycinanie UTF-8 (max_message_length),
--                    - automatyczne maskowanie pól po nazwach kluczy
--                      (domyślna lista + własne klucze z kodu lub TOML).
--  ============================================================================
--  PATH:             src/core/chronada-safety.ads
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Calendar;

package ChronAda.Safety is
   pragma SPARK_Mode (Off);

   Default_Max_Message_Length : constant Natural := 4_096;
   Default_Max_Field_Value_Length : constant Natural := 512;
   Truncated_Suffix           : constant String  := "...[truncated]";

   --  Generuje krótki, sortowalny identyfikator uruchomienia (np. 20261229T023501-0001).
   function Generate_Run_Id (Stamp : in Ada.Calendar.Time) return String;

   --  Przycina wiadomość do Max_Length bajtów bez przecinania znaków UTF-8.
   --  Max_Length = 0 wyłącza przycinanie.
   function Truncate_UTF8_Safe
     (Text       : in String;
      Max_Length : in Natural) return String;

   --  Zarządzanie limitem długości wiadomości (0 = bez limitu).
   procedure Set_Max_Message_Length (Max_Length : in Natural);
   function Get_Max_Message_Length return Natural;

   --  Limit dlugosci pojedynczej wartosci pola KV typu Field_String (0 = bez limitu).
   procedure Set_Max_Field_Value_Length (Max_Length : in Natural);
   function Get_Max_Field_Value_Length return Natural;

   --  Automatyczne maskowanie pól na podstawie nazwy klucza.
   procedure Set_Auto_Mask (Enabled : in Boolean);
   function Get_Auto_Mask return Boolean;

   procedure Reset_Sensitive_Keys;
   procedure Add_Sensitive_Key (Key : in String);
   function Is_Sensitive_Key (Key : in String) return Boolean;

   --  Zwraca kopię pól z oznaczonymi Sensitive => True dla dopasowanych kluczy.
   function Sanitize_Fields (Fields : in Field_Array) return Field_Array;

end ChronAda.Safety;
