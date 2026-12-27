--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Czysta logika poziomów logowania weryfikowana przez SPARK.
--                    Odpowiada za filtrowanie progowe oraz konwersję poziomów
--                    liczbowych (0 .. 100) na stałowymiarowe etykiety tekstowe
--                    bez alokacji pamięci na stercie.
--  ============================================================================
--  PATH:             src/core/chronada-levels.ads
--  CREATED:          2026-12-16
--  ============================================================================

package ChronAda.Levels is
   pragma SPARK_Mode (On);

   --  =========================================================================
   --  SEKCJA DEFINICJI
   --  =========================================================================

   --  Stała długość etykiety gwarantuje równe kolumny w logach
   --  oraz brak dynamicznych alokacji pamięci na stercie.
   subtype Label_String is String (1 .. 7);

   --  =========================================================================
   --  PUBLICZNY INTERFEJS
   --  =========================================================================

   --  Zwraca wyrównaną etykietę tekstową dla podanego poziomu ważności.
   --  Standardowe stałe mają nazwy tekstowe, a własne poziomy liczbowe
   --  formatowane są jako "[Lxxx ]" (np. "[L025 ]", "[L100 ]").
   function To_Label (Level : in Level_Type) return Label_String
     with
       Post => To_Label'Result (1) = '['
         and then To_Label'Result (7) = ']';

   --  Sprawdza, czy komunikat o poziomie Message_Level powinien zostać zapisany
   --  przy aktywnym progu Min_Level.
   function Should_Log
     (Message_Level : in Level_Type;
      Min_Level     : in Level_Type) return Boolean
     with
       Post => Should_Log'Result = (Message_Level >= Min_Level);

end ChronAda.Levels;
