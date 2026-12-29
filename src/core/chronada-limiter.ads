--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Twardy rate limiter (N wiadomości / okno czasu) oraz
--                    adaptacyjny throttling powtórzeń (deduplikacja) z
--                    podsumowaniem pominiętych wiadomości i ochroną pamięci.
--  ============================================================================
--  PATH:             src/core/chronada-limiter.ads
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Calendar;

package ChronAda.Limiter is
   pragma SPARK_Mode (Off);

   type Limiter_Options is record
      Max_Per_Window    : Natural    := 0;              --  0 = twardy limit wyłączony
      Window_Ms         : Positive   := 1_000;          --  okno rate limitera (ms)
      Dedup_Window_Ms   : Natural    := 0;              --  0 = deduplikacja wyłączona
      Max_Dedup_Keys    : Positive   := 128;            --  limit pamięci mapy dedup
      Bypass_From_Level : Level_Type := Level_Critical; --  >= tego poziomu bez limitu
   end record;

   type Allow_Decision is record
      Allowed       : Boolean := True;
      Summary_Count : Natural := 0;  --  > 0 gdy zakończono okno z pominiętymi wpisami
   end record;

   procedure Configure (Options : in Limiter_Options);

   function Get_Options return Limiter_Options;

   procedure Reset;

   --  Sprawdza, czy komunikat przechodzi przez rate limiter i deduplikację.
   --  Zero I/O wewnątrz zamka; jeśli Summary_Count > 0, wywołujący wypisuje
   --  podsumowanie poza zamkiem limitera.
   function Allow
     (Logger_Name : in String;
      Level       : in Level_Type;
      Message     : in String;
      Now         : in Ada.Calendar.Time := Ada.Calendar.Clock) return Allow_Decision;

   --  Pobiera i zeruje bieżącą liczbę niewypisanych jeszcze pominięć
   --  (używane przy Flush / Shutdown).
   procedure Drain_Pending_Dropped (Count : out Natural);

   function Total_Dropped return Natural;

end ChronAda.Limiter;
