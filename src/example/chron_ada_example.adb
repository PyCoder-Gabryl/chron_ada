--  ============================================================================
--  PROJECT:          Chron_ada
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja modułu startowego Chron_ada_Example.
--  ============================================================================
--  PATH:             src/example/chron_ada_example.adb
--  CREATED:          2026-12-16
--  ============================================================================

with Ada.Text_IO;

package body Chron_ada_Example is

   procedure Run
     with SPARK_Mode => Off
   is
   begin
      Ada.Text_IO.Put_Line ("================================================================================");
      Ada.Text_IO.Put_Line ("  Projekt : Chron_ada (chron_ada)");
      Ada.Text_IO.Put_Line ("  Autor   : PyCoder Gabryl <pycoder.gabryl@gmail.com>");
      Ada.Text_IO.Put_Line ("  GitHub  : https://github.com/PyCoder-Gabryl/chron_ada");
      Ada.Text_IO.Put_Line ("================================================================================");
      Ada.Text_IO.Put_Line ("Aplikacja uruchomiona pomyslnie ze szkieletu Ada Makefile Utils Framework (AMU).");
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("Domyslna architektura katalogow w src/:");
      Ada.Text_IO.Put_Line ("  - src/app      - orkiestracja i punkty wejscia procesow");
      Ada.Text_IO.Put_Line ("  - src/configs  - konfiguracja kodu i odczyt TOML z fallbackiem");
      Ada.Text_IO.Put_Line ("  - src/core     - czysta logika dziedzinowa (SPARK, zero I/O)");
      Ada.Text_IO.Put_Line ("  - src/dbase    - repozytoria i bazy danych (SQLite, schematy)");
      Ada.Text_IO.Put_Line ("  - src/driver   - sterowniki systemowe i komunikacja zewnetrzna");
      Ada.Text_IO.Put_Line ("  - src/example  - przykladowy kod demonstracyjny (mozna usunac)");
      Ada.Text_IO.Put_Line ("  - src/i18n     - warstwa internacjonalizacji i tekstow");
      Ada.Text_IO.Put_Line ("================================================================================");
   end Run;

   function Add_Positive (A, B : in Natural) return Natural is
   begin
      return A + B;
   end Add_Positive;

end Chron_ada_Example;
