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
--                    zarządzanie sesją oraz zapis komunikatów do sinków.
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

   --  Pojedyncze pole kontekstowe (klucz -> wartość + flaga wrażliwości).
   type Field_Type is private;

   --  Uporządkowana tablica pól kontekstowych przekazywana do wywołań logowania.
   type Field_Array is array (Positive range <>) of Field_Type;

   --  Pusta lista pól domyślna dla wywołań bez kontekstu.
   No_Fields : constant Field_Array;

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
   --  PUBLICZNY INTERFEJS
   --  =========================================================================

   --  Inicjalizuje sesję loggera, ustawia minimalny poziom oraz kolory ANSI.
   --  Jeśli Log_Dir jest pusty (""), logi trafiają wyłącznie na terminal
   --  i ewentualne dodatkowe zarejestrowane sinki.
   procedure Init
     (Log_Dir    : in String     := "logs";
      Min_Level  : in Level_Type := Level_Info;
      Use_Colors : in Boolean    := True);

   --  Zapisuje znacznik końca sesji i bezpiecznie zamyka plik logu.
   procedure Shutdown;

   --  Zmienia minimalny próg logowania w trakcie działania programu.
   procedure Set_Level (Min_Level : in Level_Type);

   --  Zwraca aktualnie aktywny minimalny poziom logowania.
   function Current_Level return Level_Type
     with Volatile_Function;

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

private
   pragma SPARK_Mode (Off);

   type Field_Type is record
      Key       : Ada.Strings.Unbounded.Unbounded_String;
      Value     : Ada.Strings.Unbounded.Unbounded_String;
      Sensitive : Boolean := False;
   end record;

   No_Fields : constant Field_Array (1 .. 0) := [others => <>];

end ChronAda;
