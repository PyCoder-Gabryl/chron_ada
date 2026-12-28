--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Hierarchia nazwanych loggerów (np. App.Network.HTTP)
--                    z dziedziczeniem poziomów i Verbose, wyciszaniem gałęzi
--                    (Mute/Unmute), trybem Focus oraz dopasowaniem nazw
--                    bez rozróżniania wielkości liter (zgodnie z Adą).
--  ============================================================================
--  PATH:             src/core/chronada-hierarchy.ads
--  CREATED:          2026-12-27
--  ============================================================================

package ChronAda.Hierarchy is
   pragma SPARK_Mode (Off);

   --  =========================================================================
   --  FUNKCJE NORMALIZACJI NAZW GAŁĘZI
   --  =========================================================================

   --  Czyści skrajne spacje i kropki oraz redukuje podwójne kropki ("App..Net").
   --  Pusty ciąg oraz "root" (niezależnie od wielkości liter) zwracają "".
   function Normalize_Name (Raw : in String) return String;

   --  Zwraca znormalizowany klucz wyszukiwania w małych literach (Ada-style).
   function To_Key (Name : in String) return String;

   --  Zwraca nazwę gałęzi nadrzędnej (np. "App.Net.HTTP" -> "App.Net").
   --  Dla gałęzi najwyższego poziomu oraz korzenia zwraca "".
   function Parent_Name (Name : in String) return String;

   --  =========================================================================
   --  REJESTR PROGÓW HIERARCHICZNYCH (THREAD-SAFE)
   --  =========================================================================

   procedure Set_Root_Level (Level : in Level_Type);

   function Get_Root_Level return Level_Type;

   procedure Set_Branch_Level
     (Name  : in String;
      Level : in Level_Type);

   procedure Reset_Branch_Level (Name : in String);

   function Effective_Level (Name : in String) return Level_Type;

   procedure Clear_Branches;

   --  =========================================================================
   --  VERBOSE (GLOBALNIE / PER GAŁĄŹ / PER KOMUNIKAT)
   --  =========================================================================

   procedure Set_Root_Verbose (Enabled : in Boolean);

   function Get_Root_Verbose return Boolean;

   procedure Set_Branch_Verbose
     (Name    : in String;
      Enabled : in Boolean);

   procedure Reset_Branch_Verbose (Name : in String);

   function Effective_Verbose
     (Name         : in String;
      Call_Verbose : in Boolean := False) return Boolean;

   --  =========================================================================
   --  MUTE / UNMUTE ORAZ FOCUS
   --  =========================================================================

   --  Wycisza gałąź. Newly_Muted = True tylko przy pierwszym przejściu w stan
   --  wyciszenia (gwarantuje jednorazowe powiadomienie bez duplikatów).
   procedure Mute_Branch
     (Name        : in  String;
      Newly_Muted : out Boolean);

   --  Cofa wyciszenie gałęzi. Was_Muted = True jeśli była wcześniej wyciszona.
   procedure Unmute_Branch
     (Name      : in  String;
      Was_Muted : out Boolean);

   function Is_Muted (Name : in String) return Boolean;

   --  Aktywuje tryb Focus na wskazanej gałęzi i jej potomkach.
   --  Changed = True gdy stan Focus uległ zmianie (dla jednorazowego komunikatu).
   procedure Set_Focus
     (Name           : in  String;
      Allow_Critical : in  Boolean := True;
      Changed        : out Boolean);

   procedure Clear_Focus (Was_Active : out Boolean);

   function Is_Focused return Boolean;

   function Focus_Target return String;

   --  Zbiorczy filtr wykonywany przed założeniem zamka I/O:
   --  1) Focus (z opcjonalnym przepuszczaniem >= Level_Critical)
   --  2) Mute (dziedziczone z rodzica)
   --  3) Effective_Level
   function Should_Emit
     (Name  : in String;
      Level : in Level_Type) return Boolean;

end ChronAda.Hierarchy;
