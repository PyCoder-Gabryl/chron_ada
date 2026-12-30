--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Czysta, bezstanowa logika krytyczna weryfikowana formalnie
--                    w SPARK (poziom L1 i L2 AoRTE): reguły filtrowania,
--                    ograniczanie poziomów oraz bezpieczne wyznaczanie punktu
--                    cięcia wielobajtowego ciągu UTF-8.
--  ============================================================================
--  PATH:             src/core/chronada-pure.ads
--  CREATED:          2026-12-30
--  ============================================================================

package ChronAda.Pure is
   pragma SPARK_Mode (On);

   --  Ogranicza dowolną wartość całkowitą do zakresu Level_Type (0 .. 100).
   function Clamp_Level (Value : in Integer) return Level_Type
     with
       Post =>
         (if Value < Integer (Level_Type'First) then Clamp_Level'Result = Level_Type'First
          elsif Value > Integer (Level_Type'Last) then Clamp_Level'Result = Level_Type'Last
          else Integer (Clamp_Level'Result) = Value);

   --  Formalna reguła kolejności filtrowania: Focus -> Mute -> Effective_Level.
   function Should_Emit_Basic
     (Focused          : in Boolean;
      In_Focus_Subtree : in Boolean;
      Allow_Critical   : in Boolean;
      Muted            : in Boolean;
      Level            : in Level_Type;
      Min_Level        : in Level_Type) return Boolean
     with
       Post =>
         (if Focused and then not In_Focus_Subtree
            and then not (Allow_Critical and then Level >= Level_Critical)
          then not Should_Emit_Basic'Result)
         and then
         (if Muted then not Should_Emit_Basic'Result);

   --  Sprawdza, czy bajt jest bajtem kontynuacji UTF-8 (10xxxxxx: 128 .. 191).
   function Is_UTF8_Continuation (Ch : in Character) return Boolean
     with
       Post => Is_UTF8_Continuation'Result = (Character'Pos (Ch) in 128 .. 191);

   --  Zwraca bezpieczny indeks końcowy nieprzecinający znaku UTF-8 w połowie.
   --  Działa dla dowolnej dolnej granicy tablicy (Text'First >= 1).
   function Safe_UTF8_Cut
     (Text     : in String;
      Last_Idx : in Natural) return Natural
     with
       Pre  => Text'Length > 0
         and then Last_Idx >= Text'First
         and then Last_Idx <= Text'Last,
       Post => Safe_UTF8_Cut'Result >= Text'First - 1
         and then Safe_UTF8_Cut'Result <= Last_Idx;

end ChronAda.Pure;
