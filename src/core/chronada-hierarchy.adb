--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja rejestru hierarchii loggerów z ochroną
--                    wielowątkową: poziomy, Verbose, Mute/Unmute oraz Focus.
--  ============================================================================
--  PATH:             src/core/chronada-hierarchy.adb
--  CREATED:          2026-12-27
--  ============================================================================

with Ada.Characters.Handling;
with Ada.Characters.Latin_1;
with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Strings.Hash;
with Ada.Strings.Unbounded;

package body ChronAda.Hierarchy is
   pragma SPARK_Mode (Off);

   use Ada.Strings.Unbounded;

   --  =========================================================================
   --  SEKCJA DEFINICJI
   --  =========================================================================

   type Branch_Config is record
      Has_Level     : Boolean    := False;
      Level         : Level_Type := Level_Info;
      Muted         : Boolean    := False;
      Mute_Notified : Boolean    := False;
      Has_Verbose   : Boolean    := False;
      Verbose       : Boolean    := False;
   end record;

   package Branch_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type        => String,
      Element_Type    => Branch_Config,
      Hash            => Ada.Strings.Hash,
      Equivalent_Keys => "=");

   --  Deklaracje zapowiadające procedur pomocniczych wymagane przez -gnatys.
   function Is_In_Subtree (Key : in String; Prefix : in String) return Boolean;
   function Is_Default_Config (Cfg : in Branch_Config) return Boolean;

   --  Chroniony rejestr progów i flag — zero I/O, odczyt przed zamkiem zapisu.
   protected Registry is
      procedure Set_Root (Level : in Level_Type);
      function Get_Root return Level_Type;
      procedure Set_Level (Key : in String; Level : in Level_Type);
      procedure Reset_Level (Key : in String);
      function Lookup_Effective (Key : in String) return Level_Type;

      procedure Set_Root_Verb (Enabled : in Boolean);
      function Get_Root_Verb return Boolean;
      procedure Set_Verb (Key : in String; Enabled : in Boolean);
      procedure Reset_Verb (Key : in String);
      function Lookup_Verbose (Key : in String) return Boolean;

      procedure Mute (Key : in String; Newly_Muted : out Boolean);
      procedure Unmute (Key : in String; Was_Muted : out Boolean);
      function Check_Muted (Key : in String) return Boolean;

      procedure Focus_On
        (Key            : in  String;
         Display_Name   : in  String;
         Allow_Critical : in  Boolean;
         Changed        : out Boolean);
      procedure Focus_Off (Was_Active : out Boolean);
      function Has_Focus return Boolean;
      function Current_Focus_Name return String;

      function Check_Emit (Key : in String; Level : in Level_Type) return Boolean;
      procedure Clear;
   private
      Root_Level           : Level_Type := Level_Info;
      Root_Verbose         : Boolean    := False;
      Focus_Active         : Boolean    := False;
      Focus_Key            : Unbounded_String;
      Focus_Display        : Unbounded_String;
      Focus_Allow_Critical : Boolean    := True;
      Branches             : Branch_Maps.Map;
   end Registry;

   --  =========================================================================
   --  FUNKCJE POMOCNICZE I NORMALIZACJI
   --  =========================================================================

   function Is_In_Subtree (Key : in String; Prefix : in String) return Boolean is
   begin
      if Prefix'Length = 0 then
         return True;
      elsif Key = Prefix then
         return True;
      elsif Key'Length > Prefix'Length
        and then Key (Key'First .. Key'First + Prefix'Length - 1) = Prefix
        and then Key (Key'First + Prefix'Length) = '.'
      then
         return True;
      else
         return False;
      end if;
   end Is_In_Subtree;

   function Is_Default_Config (Cfg : in Branch_Config) return Boolean is
   begin
      return not Cfg.Has_Level
        and then not Cfg.Muted
        and then not Cfg.Mute_Notified
        and then not Cfg.Has_Verbose;
   end Is_Default_Config;

   function Normalize_Name (Raw : in String) return String is
      Result   : Unbounded_String;
      Prev_Dot : Boolean := True;
   begin
      for Ch of Raw loop
         if Ch = ' ' or else Ch = Ada.Characters.Latin_1.HT then
            null;
         elsif Ch = '.' then
            if not Prev_Dot then
               Append (Result, '.');
               Prev_Dot := True;
            end if;
         else
            Append (Result, Ch);
            Prev_Dot := False;
         end if;
      end loop;

      --  Usuń ewentualną końcową kropkę (np. "App.Network.").
      if Length (Result) > 0 and then Element (Result, Length (Result)) = '.' then
         Delete (Result, Length (Result), Length (Result));
      end if;

      declare
         Cleaned : constant String := To_String (Result);
      begin
         if Ada.Characters.Handling.To_Lower (Cleaned) = "root" then
            return "";
         else
            return Cleaned;
         end if;
      end;
   end Normalize_Name;

   function To_Key (Name : in String) return String is
   begin
      return Ada.Characters.Handling.To_Lower (Normalize_Name (Name));
   end To_Key;

   function Parent_Name (Name : in String) return String is
      Cleaned : constant String := Normalize_Name (Name);
   begin
      for Idx in reverse Cleaned'Range loop
         if Cleaned (Idx) = '.' then
            if Idx = Cleaned'First then
               return "";
            else
               return Cleaned (Cleaned'First .. Idx - 1);
            end if;
         end if;
      end loop;
      return "";
   end Parent_Name;

   --  =========================================================================
   --  IMPLEMENTACJA OBIEKTU CHRONIONEGO
   --  =========================================================================

   protected body Registry is

      procedure Set_Root (Level : in Level_Type) is
      begin
         Root_Level := Level;
      end Set_Root;

      function Get_Root return Level_Type is
      begin
         return Root_Level;
      end Get_Root;

      procedure Set_Level (Key : in String; Level : in Level_Type) is
         Cfg : Branch_Config;
      begin
         if Key'Length = 0 then
            Root_Level := Level;
            return;
         end if;

         if Branches.Contains (Key) then
            Cfg := Branches.Element (Key);
         end if;

         Cfg.Has_Level := True;
         Cfg.Level     := Level;
         Branches.Include (Key, Cfg);
      end Set_Level;

      procedure Reset_Level (Key : in String) is
         Cfg : Branch_Config;
      begin
         if Key'Length = 0 then
            Root_Level := Level_Info;
            return;
         end if;

         if Branches.Contains (Key) then
            Cfg           := Branches.Element (Key);
            Cfg.Has_Level := False;
            Cfg.Level     := Level_Info;
            if Is_Default_Config (Cfg) then
               Branches.Delete (Key);
            else
               Branches.Replace (Key, Cfg);
            end if;
         end if;
      end Reset_Level;

      function Lookup_Effective (Key : in String) return Level_Type is
         Last : Natural := Key'Last;
      begin
         while Last >= Key'First loop
            declare
               Slice : constant String := Key (Key'First .. Last);
            begin
               if Branches.Contains (Slice) and then Branches.Element (Slice).Has_Level then
                  return Branches.Element (Slice).Level;
               end if;
            end;

            declare
               Dot_Pos : Natural := 0;
            begin
               for Idx in reverse Key'First .. Last loop
                  if Key (Idx) = '.' then
                     Dot_Pos := Idx;
                     exit;
                  end if;
               end loop;

               if Dot_Pos <= Key'First then
                  exit;
               end if;
               Last := Dot_Pos - 1;
            end;
         end loop;

         return Root_Level;
      end Lookup_Effective;

      procedure Set_Root_Verb (Enabled : in Boolean) is
      begin
         Root_Verbose := Enabled;
      end Set_Root_Verb;

      function Get_Root_Verb return Boolean is
      begin
         return Root_Verbose;
      end Get_Root_Verb;

      procedure Set_Verb (Key : in String; Enabled : in Boolean) is
         Cfg : Branch_Config;
      begin
         if Key'Length = 0 then
            Root_Verbose := Enabled;
            return;
         end if;

         if Branches.Contains (Key) then
            Cfg := Branches.Element (Key);
         end if;

         Cfg.Has_Verbose := True;
         Cfg.Verbose     := Enabled;
         Branches.Include (Key, Cfg);
      end Set_Verb;

      procedure Reset_Verb (Key : in String) is
         Cfg : Branch_Config;
      begin
         if Key'Length = 0 then
            Root_Verbose := False;
            return;
         end if;

         if Branches.Contains (Key) then
            Cfg             := Branches.Element (Key);
            Cfg.Has_Verbose := False;
            Cfg.Verbose     := False;
            if Is_Default_Config (Cfg) then
               Branches.Delete (Key);
            else
               Branches.Replace (Key, Cfg);
            end if;
         end if;
      end Reset_Verb;

      function Lookup_Verbose (Key : in String) return Boolean is
         Last : Natural := Key'Last;
      begin
         while Last >= Key'First loop
            declare
               Slice : constant String := Key (Key'First .. Last);
            begin
               if Branches.Contains (Slice) and then Branches.Element (Slice).Has_Verbose then
                  return Branches.Element (Slice).Verbose;
               end if;
            end;

            declare
               Dot_Pos : Natural := 0;
            begin
               for Idx in reverse Key'First .. Last loop
                  if Key (Idx) = '.' then
                     Dot_Pos := Idx;
                     exit;
                  end if;
               end loop;

               if Dot_Pos <= Key'First then
                  exit;
               end if;
               Last := Dot_Pos - 1;
            end;
         end loop;

         return Root_Verbose;
      end Lookup_Verbose;

      procedure Mute (Key : in String; Newly_Muted : out Boolean) is
         Cfg : Branch_Config;
      begin
         if Branches.Contains (Key) then
            Cfg := Branches.Element (Key);
         end if;

         if not Cfg.Mute_Notified then
            Cfg.Mute_Notified := True;
            Newly_Muted       := True;
         else
            Newly_Muted := False;
         end if;

         Cfg.Muted := True;
         Branches.Include (Key, Cfg);
      end Mute;

      procedure Unmute (Key : in String; Was_Muted : out Boolean) is
         Cfg : Branch_Config;
      begin
         Was_Muted := False;
         if Branches.Contains (Key) then
            Cfg       := Branches.Element (Key);
            Was_Muted := Cfg.Muted;
            Cfg.Muted         := False;
            Cfg.Mute_Notified := False;
            if Is_Default_Config (Cfg) then
               Branches.Delete (Key);
            else
               Branches.Replace (Key, Cfg);
            end if;
         end if;
      end Unmute;

      function Check_Muted (Key : in String) return Boolean is
         Last : Natural := Key'Last;
      begin
         --  Sprawdź także ewentualne wyciszenie samego korzenia (klucz "").
         if Branches.Contains ("") and then Branches.Element ("").Muted then
            return True;
         end if;

         while Last >= Key'First loop
            declare
               Slice : constant String := Key (Key'First .. Last);
            begin
               if Branches.Contains (Slice) and then Branches.Element (Slice).Muted then
                  return True;
               end if;
            end;

            declare
               Dot_Pos : Natural := 0;
            begin
               for Idx in reverse Key'First .. Last loop
                  if Key (Idx) = '.' then
                     Dot_Pos := Idx;
                     exit;
                  end if;
               end loop;

               if Dot_Pos <= Key'First then
                  exit;
               end if;
               Last := Dot_Pos - 1;
            end;
         end loop;

         return False;
      end Check_Muted;

      procedure Focus_On
        (Key            : in  String;
         Display_Name   : in  String;
         Allow_Critical : in  Boolean;
         Changed        : out Boolean) is
      begin
         Changed := not Focus_Active
           or else To_String (Focus_Key) /= Key
           or else Focus_Allow_Critical /= Allow_Critical;
         Focus_Active         := True;
         Focus_Key            := To_Unbounded_String (Key);
         Focus_Display        := To_Unbounded_String (Display_Name);
         Focus_Allow_Critical := Allow_Critical;
      end Focus_On;

      procedure Focus_Off (Was_Active : out Boolean) is
      begin
         Was_Active           := Focus_Active;
         Focus_Active         := False;
         Focus_Key            := Null_Unbounded_String;
         Focus_Display        := Null_Unbounded_String;
         Focus_Allow_Critical := True;
      end Focus_Off;

      function Has_Focus return Boolean is
      begin
         return Focus_Active;
      end Has_Focus;

      function Current_Focus_Name return String is
      begin
         return To_String (Focus_Display);
      end Current_Focus_Name;

      function Check_Emit (Key : in String; Level : in Level_Type) return Boolean is
      begin
         if Focus_Active then
            if not Is_In_Subtree (Key, To_String (Focus_Key)) then
               if not (Focus_Allow_Critical and then Level >= Level_Critical) then
                  return False;
               end if;
            end if;
         end if;

         if Check_Muted (Key) then
            return False;
         end if;

         return Level >= Lookup_Effective (Key);
      end Check_Emit;

      procedure Clear is
      begin
         Branches.Clear;
         Focus_Active         := False;
         Focus_Key            := Null_Unbounded_String;
         Focus_Display        := Null_Unbounded_String;
         Focus_Allow_Critical := True;
      end Clear;

   end Registry;

   --  =========================================================================
   --  PUBLICZNE PROCEDURY
   --  =========================================================================

   procedure Set_Root_Level (Level : in Level_Type) is
   begin
      Registry.Set_Root (Level);
   end Set_Root_Level;

   function Get_Root_Level return Level_Type is
   begin
      return Registry.Get_Root;
   end Get_Root_Level;

   procedure Set_Branch_Level
     (Name  : in String;
      Level : in Level_Type) is
   begin
      Registry.Set_Level (Key => To_Key (Name), Level => Level);
   end Set_Branch_Level;

   procedure Reset_Branch_Level (Name : in String) is
   begin
      Registry.Reset_Level (Key => To_Key (Name));
   end Reset_Branch_Level;

   function Effective_Level (Name : in String) return Level_Type is
   begin
      return Registry.Lookup_Effective (Key => To_Key (Name));
   end Effective_Level;

   procedure Clear_Branches is
   begin
      Registry.Clear;
   end Clear_Branches;

   procedure Set_Root_Verbose (Enabled : in Boolean) is
   begin
      Registry.Set_Root_Verb (Enabled);
   end Set_Root_Verbose;

   function Get_Root_Verbose return Boolean is
   begin
      return Registry.Get_Root_Verb;
   end Get_Root_Verbose;

   procedure Set_Branch_Verbose
     (Name    : in String;
      Enabled : in Boolean) is
   begin
      Registry.Set_Verb (Key => To_Key (Name), Enabled => Enabled);
   end Set_Branch_Verbose;

   procedure Reset_Branch_Verbose (Name : in String) is
   begin
      Registry.Reset_Verb (Key => To_Key (Name));
   end Reset_Branch_Verbose;

   function Effective_Verbose
     (Name         : in String;
      Call_Verbose : in Boolean := False) return Boolean is
   begin
      if Call_Verbose then
         return True;
      end if;
      return Registry.Lookup_Verbose (Key => To_Key (Name));
   end Effective_Verbose;

   procedure Mute_Branch
     (Name        : in  String;
      Newly_Muted : out Boolean) is
   begin
      Registry.Mute (Key => To_Key (Name), Newly_Muted => Newly_Muted);
   end Mute_Branch;

   procedure Unmute_Branch
     (Name      : in  String;
      Was_Muted : out Boolean) is
   begin
      Registry.Unmute (Key => To_Key (Name), Was_Muted => Was_Muted);
   end Unmute_Branch;

   function Is_Muted (Name : in String) return Boolean is
   begin
      return Registry.Check_Muted (Key => To_Key (Name));
   end Is_Muted;

   procedure Set_Focus
     (Name           : in  String;
      Allow_Critical : in  Boolean := True;
      Changed        : out Boolean)
   is
      Clean : constant String := Normalize_Name (Name);
   begin
      if Clean'Length = 0 then
         Registry.Focus_Off (Was_Active => Changed);
      else
         Registry.Focus_On
           (Key            => To_Key (Clean),
            Display_Name   => Clean,
            Allow_Critical => Allow_Critical,
            Changed        => Changed);
      end if;
   end Set_Focus;

   procedure Clear_Focus (Was_Active : out Boolean) is
   begin
      Registry.Focus_Off (Was_Active => Was_Active);
   end Clear_Focus;

   function Is_Focused return Boolean is
   begin
      return Registry.Has_Focus;
   end Is_Focused;

   function Focus_Target return String is
   begin
      return Registry.Current_Focus_Name;
   end Focus_Target;

   function Should_Emit
     (Name  : in String;
      Level : in Level_Type) return Boolean is
   begin
      return Registry.Check_Emit (Key => To_Key (Name), Level => Level);
   end Should_Emit;

end ChronAda.Hierarchy;
