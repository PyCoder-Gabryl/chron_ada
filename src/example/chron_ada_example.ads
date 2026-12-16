--  ============================================================================
--  PROJECT:          Chron_ada
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Przykładowy moduł startowy dla projektu Chron_ada.
--                    Demonstruje poprawną strukturę pakietu Ada 2022 ze SPARK
--                    oraz kontraktem weryfikowanym przez gnatprove.
--  ============================================================================
--  PATH:             src/example/chron_ada_example.ads
--  CREATED:          2026-12-16
--  ============================================================================

package Chron_ada_Example is
   pragma SPARK_Mode (On);

   --  Procedura startowa wypisująca metadane projektu oraz strukturę src/.
   procedure Run;

   --  Funkcja demonstracyjna z formalnym kontraktem SPARK (weryfikowana w teście AUnit).
   function Add_Positive (A, B : in Natural) return Natural
     with
       Pre  => A <= 100_000 and then B <= 100_000,
       Post => Add_Positive'Result = A + B;

end Chron_ada_Example;
