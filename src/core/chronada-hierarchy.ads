--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Hierarchia nazwanych loggerów (np. App.Network.HTTP)
--                    z dziedziczeniem poziomów w dół od korzenia (root)
--                    oraz porównywaniem nazw bez rozróżniania wielkości liter
--                    (zgodnie z konwencją języka Ada).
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

   --  Ustawia globalny poziom korzenia (root).
   procedure Set_Root_Level (Level : in Level_Type);

   --  Zwraca globalny poziom korzenia (root).
   function Get_Root_Level return Level_Type;

   --  Nadpisuje próg dla wskazanej gałęzi ("" / "root" zmienia root).
   procedure Set_Branch_Level
     (Name  : in String;
      Level : in Level_Type);

   --  Usuwa lokalne nadpisanie gałęzi, przywracając dziedziczenie od rodzica.
   --  Dla korzenia przywraca domyślny próg Level_Info.
   procedure Reset_Branch_Level (Name : in String);

   --  Wyznacza efektywny próg dla gałęzi idąc w górę po kropkach aż do root.
   function Effective_Level (Name : in String) return Level_Type;

   --  Usuwa wszystkie lokalne nadpisania gałęzi (zachowując poziom root).
   procedure Clear_Branches;

end ChronAda.Hierarchy;
