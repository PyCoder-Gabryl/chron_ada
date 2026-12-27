--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja rejestru hierarchii loggerów z ochroną
--                    wielowątkową (protected object). Wewnętrzny rekord
--                    Branch_Config jest gotowy na rozbudowę w Paczce 3
--                    (Muted, Verbose, Mute_Notified).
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

   --  Konfiguracja pojedynczego węzła gałęzi (gotowa na Paczkę 3).
   type Branch_Config is record
      Has_Level : Boolean    := False;
      Level     : Level_Type := Level_Info;
   end record;

   package Branch_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type        => String,
      Element_Type    => Branch_Config,
      Hash            => Ada.Strings.Hash,
      Equivalent_Keys => "=");

   --  Chroniony rejestr progów — zero I/O, bezpieczny do odczytu przed zamkiem.
   protected Registry is
      procedure Set_Root (Level : in Level_Type);
      function Get_Root return Level_Type;
      procedure Set_Level (Key : in String; Level : in Level_Type);
      procedure Reset_Level (Key : in String);
      function Lookup_Effective (Key : in String) return Level_Type;
      procedure Clear;
   private
      Root_Level : Level_Type := Level_Info;
      Branches   : Branch_Maps.Map;
   end Registry;

   --  =========================================================================
   --  FUNKCJE NORMALIZACJI
   --  =========================================================================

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
      begin
         if Key'Length = 0 then
            Root_Level := Level_Info;
            return;
         end if;

         if Branches.Contains (Key) then
            Branches.Delete (Key);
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

            --  Przejdź do rodzica bez alokacji Unbounded_String (szukanie ostatniej kropki).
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

      procedure Clear is
      begin
         Branches.Clear;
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

end ChronAda.Hierarchy;
