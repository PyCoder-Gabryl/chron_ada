--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Główny, publiczny interfejs biblioteki ChronAda.
--                    Udostępnia liczbowe poziomy logowania (0 .. 100),
--                    pola kontekstowe klucz-wartość (w tym wrażliwe),
--                    hierarchiczne loggery (Log.Get ("App.Network")),
--                    zarządzanie sesją oraz wbudowany bufor testowy pamięci.
--  ============================================================================
--  PATH:             src/chronada.ads
--  CREATED:          2026-12-16
--  ============================================================================

private with Ada.Strings.Unbounded;

package ChronAda is
   pragma SPARK_Mode (On);

   --  =========================================================================
   --  SEKCJA DEFINICJI
   --  =========================================================================

   --  Liczbowa skala ważności komunikatów (0 .. 100).
   --  Odstępy co 10 pozwalają dodawać własne poziomy pomiędzy standardowymi
   --  (np. AUDIT => 35 między Level_Info i Level_Warn) bez zmiany API.
   type Level_Type is range 0 .. 100;

   Level_Trace    : constant Level_Type := 10;
   Level_Debug    : constant Level_Type := 20;
   Level_Info     : constant Level_Type := 30;
   Level_Warn     : constant Level_Type := 40;
   Level_Error    : constant Level_Type := 50;
   Level_Critical : constant Level_Type := 60;

   --  Alias dla poziomu krytycznego zgodny z konwencją Fatal.
   Level_Fatal : constant Level_Type := Level_Critical;

   --  Ograniczona pojemność bufora Memory_Sink (bezpieczny brak trybu bez limitu).
   subtype Memory_Capacity is Positive range 1 .. 100_000;
   Default_Memory_Capacity : constant Memory_Capacity := 1_000;

   --  Pojedyncze pole kontekstowe (klucz -> wartość + flaga wrażliwości).
   type Field_Type is private;

   --  Uporządkowana tablica pól kontekstowych przekazywana do wywołań logowania.
   type Field_Array is array (Positive range <>) of Field_Type;

   --  Pusta lista pól domyślna dla wywołań bez kontekstu.
   No_Fields : constant Field_Array;

   --  Uchwyt na nazwaną gałąź loggera (np. Log.Get ("App.Network")).
   type Logger_Type is tagged private;

   --  =========================================================================
   --  KONSTRUKTORY I AKCESORY PÓL KONTEKSTOWYCH
   --  =========================================================================

   --  Tworzy zwykłe pole kontekstowe (np. KV ("status", "200")).
   function KV (Key : in String; Value : in String) return Field_Type;

   --  Tworzy pole wrażliwe, które formattery maskują (np. "***").
   function Secret (Key : in String; Value : in String) return Field_Type;

   --  Zwraca nazwę klucza pola kontekstowego.
   function Key_Of (Field : in Field_Type) return String;

   --  Zwraca wartość pola kontekstowego.
   function Value_Of (Field : in Field_Type) return String;

   --  Informuje, czy pole zostało oznaczone jako wrażliwe.
   function Is_Sensitive (Field : in Field_Type) return Boolean;

   --  =========================================================================
   --  ZARZĄDZANIE SESJĄ I KONFIGURACJĄ GLOBALNĄ
   --  =========================================================================

   --  Inicjalizuje sesję loggera, ustawia minimalny poziom oraz aktywne sinki.
   --  Jeśli Log_Dir jest pusty (""), logi nie są zapisywane do pliku.
   --  Use_Console => False wycisza terminal (przydatne w testach z Memory_Sink).
   procedure Init
     (Log_Dir     : in String     := "logs";
      Min_Level   : in Level_Type := Level_Info;
      Use_Colors  : in Boolean    := True;
      Use_Console : in Boolean    := True;
      Use_Memory  : in Boolean    := False);

   --  Zapisuje znacznik końca sesji i bezpiecznie zamyka plik logu.
   procedure Shutdown;

   --  Zmienia globalny minimalny próg logowania (root).
   procedure Set_Level (Min_Level : in Level_Type);

   --  Zwraca aktualnie aktywny globalny minimalny poziom logowania (root).
   function Current_Level return Level_Type
     with Volatile_Function;

   --  Włącza lub wyłącza domyślne wyjście na terminal.
   procedure Set_Console_Enabled (Enabled : in Boolean);

   --  =========================================================================
   --  HIERARCHIA LOGGERÓW (GAŁĘZIE)
   --  =========================================================================

   --  Zwraca uchwyt na gałąź loggera (np. "App.Network").
   --  Dopasowanie gałęzi nie rozróżnia wielkości liter (zgodnie z Adą).
   function Get (Name : in String) return Logger_Type;

   --  Zwraca znormalizowaną nazwę gałęzi ("" dla korzenia).
   function Name_Of (Self : in Logger_Type) return String;

   --  Nadpisuje próg dla tej gałęzi (dzieci bez nadpisania go dziedziczą).
   procedure Set_Level
     (Self      : in Logger_Type;
      Min_Level : in Level_Type);

   --  Usuwa lokalne nadpisanie gałęzi (wraca do dziedziczenia od rodzica).
   procedure Reset_Level (Self : in Logger_Type);

   --  Zwraca efektywny próg gałęzi (własny lub odziedziczony od rodzica/root).
   function Effective_Level (Self : in Logger_Type) return Level_Type
     with Volatile_Function, SPARK_Mode => Off;

   --  Usuwa wszystkie lokalne nadpisania poziomów gałęzi.
   procedure Reset_All_Branch_Levels;

   --  Metody logowania dla konkretnej gałęzi (notacja kropkowa).
   procedure Emit
     (Self    : in Logger_Type;
      Level   : in Level_Type;
      Message : in String;
      Fields  : in Field_Array := No_Fields);

   procedure Trace
     (Self    : in Logger_Type;
      Message : in String;
      Fields  : in Field_Array := No_Fields);

   procedure Debug
     (Self    : in Logger_Type;
      Message : in String;
      Fields  : in Field_Array := No_Fields);

   procedure Info
     (Self    : in Logger_Type;
      Message : in String;
      Fields  : in Field_Array := No_Fields);

   procedure Warn
     (Self    : in Logger_Type;
      Message : in String;
      Fields  : in Field_Array := No_Fields);

   procedure Error
     (Self    : in Logger_Type;
      Message : in String;
      Fields  : in Field_Array := No_Fields);

   procedure Critical
     (Self    : in Logger_Type;
      Message : in String;
      Fields  : in Field_Array := No_Fields);

   procedure Fatal
     (Self    : in Logger_Type;
      Message : in String;
      Fields  : in Field_Array := No_Fields);

   --  =========================================================================
   --  GLOBALNE WYWOŁANIA LOGOWANIA (ROOT)
   --  =========================================================================

   --  Zapisuje komunikat o zadanym poziomie ważności i opcjonalnym kontekście.
   --  Nazwa Emit eliminuje kolizję z gotowym aliasem pakietu Log (log.ads).
   procedure Emit
     (Level   : in Level_Type;
      Message : in String;
      Fields  : in Field_Array := No_Fields);

   --  Skróty wywołań dla standardowych poziomów logowania.
   procedure Trace (Message : in String; Fields : in Field_Array := No_Fields);
   procedure Debug (Message : in String; Fields : in Field_Array := No_Fields);
   procedure Info (Message : in String; Fields : in Field_Array := No_Fields);
   procedure Warn (Message : in String; Fields : in Field_Array := No_Fields);
   procedure Error (Message : in String; Fields : in Field_Array := No_Fields);
   procedure Critical (Message : in String; Fields : in Field_Array := No_Fields);

   --  Alias proceduralny dla Critical — w Adzie bez narzutu wywołania.
   procedure Fatal (Message : in String; Fields : in Field_Array := No_Fields) renames Critical;

   --  =========================================================================
   --  API TESTOWE (WBUDOWANY MEMORY_SINK)
   --  =========================================================================

   --  Włącza/wyłącza wbudowany bufor pamięciowy FIFO o ograniczonej pojemności.
   procedure Set_Memory_Sink
     (Enabled     : in Boolean;
      Max_Entries : in Memory_Capacity := Default_Memory_Capacity);

   --  Czyści wszystkie zapisane wpisy oraz licznik odrzuconych w buforze FIFO.
   procedure Clear;

   --  Zwraca łączną liczbę wpisów aktualnie przechowywanych w Memory_Sink.
   function Count return Natural
     with Volatile_Function;

   --  Zwraca liczbę wpisów o dokładnym poziomie Level.
   function Count (Level : in Level_Type) return Natural
     with Volatile_Function;

   --  Zwraca liczbę najstarszych wpisów usuniętych po przekroczeniu pojemności.
   function Memory_Dropped_Count return Natural
     with Volatile_Function;

   --  Sprawdza, czy którakolwiek sformatowana linia zawiera Substring.
   function Contains (Substring : in String) return Boolean
     with Volatile_Function;

   --  Sprawdza, czy linia o danym poziomie (lub >= przy Exact_Level => False)
   --  zawiera Substring (z zamaskowanymi polami Secret).
   function Contains
     (Level       : in Level_Type;
      Substring   : in String;
      Exact_Level : in Boolean := True) return Boolean
     with Volatile_Function;

private
   pragma SPARK_Mode (Off);

   type Field_Type is record
      Key       : Ada.Strings.Unbounded.Unbounded_String;
      Value     : Ada.Strings.Unbounded.Unbounded_String;
      Sensitive : Boolean := False;
   end record;

   No_Fields : constant Field_Array (1 .. 0) := [others => <>];

   type Logger_Type is tagged record
      Name : Ada.Strings.Unbounded.Unbounded_String;
   end record;

end ChronAda;
