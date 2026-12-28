--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Interfejs sinków docelowych (Sink_Interface) oraz gotowe
--                    implementacje Console_Sink (ANSI), File_Sink (sesyjny
--                    zapis do logs/YYYY/MM/DD/), Null_Sink (wyciszenie)
--                    oraz Memory_Sink (ograniczony bufor FIFO thread-safe
--                    do testów AUnit i okien GUI).
--                    Zasada bezpieczeństwa: wewnątrz Write/Flush/Close nie
--                    wolno wywoływać procedur ChronAda.* (ryzyko deadlocka).
--  ============================================================================
--  PATH:             src/driver/chronada-sinks.ads
--  CREATED:          2026-12-27
--  ============================================================================

with Ada.Calendar;
with Ada.Containers.Doubly_Linked_Lists;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with ChronAda.Formatters;
with ChronAda.Records;

package ChronAda.Sinks is
   pragma SPARK_Mode (Off);

   --  =========================================================================
   --  INTERFEJS BAZOWY
   --  =========================================================================

   type Sink_Interface is limited interface;

   procedure Write
     (Self : in out Sink_Interface;
      Rec  : in     ChronAda.Records.Log_Record) is abstract;

   procedure Flush (Self : in out Sink_Interface) is abstract;

   procedure Close (Self : in out Sink_Interface) is abstract;

   type Sink_Access is access all Sink_Interface'Class;

   --  =========================================================================
   --  CONSOLE_SINK (kolorowy wypis ANSI na stdout)
   --  =========================================================================

   type Console_Sink is limited new Sink_Interface with private;

   procedure Set_Colors
     (Self       : in out Console_Sink;
      Use_Colors : in     Boolean);

   procedure Set_Time_Fraction
     (Self    : in out Console_Sink;
      Enabled : in     Boolean);

   overriding procedure Write
     (Self : in out Console_Sink;
      Rec  : in     ChronAda.Records.Log_Record);

   overriding procedure Flush (Self : in out Console_Sink);

   overriding procedure Close (Self : in out Console_Sink);

   --  =========================================================================
   --  FILE_SINK (zapis sesji do logs/YYYY/MM/DD/chron-*.log)
   --  =========================================================================

   type File_Sink is limited new Sink_Interface with private;

   --  Otwiera plik sesyjny (zamykając ewentualny poprzedni).
   --  Błędy dysku wypisywane są na stderr (zasada fail-safe).
   procedure Open
     (Self    : in out File_Sink;
      Log_Dir : in     String;
      Stamp   : in     Ada.Calendar.Time := Ada.Calendar.Clock);

   function Is_Open (Self : in File_Sink) return Boolean;

   function Current_Path (Self : in File_Sink) return String;

   procedure Set_Time_Fraction
     (Self    : in out File_Sink;
      Enabled : in     Boolean);

   overriding procedure Write
     (Self : in out File_Sink;
      Rec  : in     ChronAda.Records.Log_Record);

   overriding procedure Flush (Self : in out File_Sink);

   overriding procedure Close (Self : in out File_Sink);

   --  =========================================================================
   --  NULL_SINK (całkowite wyciszenie, zero I/O i alokacji)
   --  =========================================================================

   type Null_Sink is limited new Sink_Interface with null record;

   overriding procedure Write
     (Self : in out Null_Sink;
      Rec  : in     ChronAda.Records.Log_Record);

   overriding procedure Flush (Self : in out Null_Sink);

   overriding procedure Close (Self : in out Null_Sink);

   --  =========================================================================
   --  MEMORY_SINK (chroniony bufor FIFO o ograniczonym rozmiarze)
   --  =========================================================================

   type Memory_Sink is limited new Sink_Interface with private;

   procedure Set_Capacity
     (Self        : in out Memory_Sink;
      Max_Entries : in     Memory_Capacity);

   procedure Set_Time_Fraction
     (Self    : in out Memory_Sink;
      Enabled : in     Boolean);

   procedure Clear (Self : in out Memory_Sink);

   function Count (Self : in Memory_Sink) return Natural;

   function Count
     (Self  : in Memory_Sink;
      Level : in Level_Type) return Natural;

   function Dropped_Count (Self : in Memory_Sink) return Natural;

   --  Przeszukuje sformatowane linie (z zamaskowanymi polami Secret).
   function Contains
     (Self      : in Memory_Sink;
      Substring : in String) return Boolean;

   function Contains
     (Self        : in Memory_Sink;
      Level       : in Level_Type;
      Substring   : in String;
      Exact_Level : in Boolean := True) return Boolean;

   overriding procedure Write
     (Self : in out Memory_Sink;
      Rec  : in     ChronAda.Records.Log_Record);

   overriding procedure Flush (Self : in out Memory_Sink);

   overriding procedure Close (Self : in out Memory_Sink);

private

   type Stored_Entry is record
      Level : Level_Type := Level_Info;
      Line  : Ada.Strings.Unbounded.Unbounded_String;
   end record;

   package Entry_Lists is new Ada.Containers.Doubly_Linked_Lists
     (Element_Type => Stored_Entry);

   --  Chroniony bufor kołowy FIFO (O(1) przy usuwaniu najstarszego wpisu).
   protected type Memory_Buffer is
      procedure Configure (Max_Entries : in Memory_Capacity);
      procedure Push (Level : in Level_Type; Line : in String);
      procedure Reset;
      function Total return Natural;
      function Count_Level (Level : in Level_Type) return Natural;
      function Dropped return Natural;
      function Has_Text (Substring : in String) return Boolean;
      function Has_Level_Text
        (Level       : in Level_Type;
         Substring   : in String;
         Exact_Level : in Boolean) return Boolean;
   private
      Capacity : Memory_Capacity := Default_Memory_Capacity;
      Evicted  : Natural         := 0;
      Items    : Entry_Lists.List;
   end Memory_Buffer;

   type Console_Sink is limited new Sink_Interface with record
      Colors_Enabled : Boolean := True;
      Formatter      : ChronAda.Formatters.Plain_Formatter;
   end record;

   type File_Sink is limited new Sink_Interface with record
      File      : Ada.Text_IO.File_Type;
      Opened    : Boolean := False;
      File_Path : Ada.Strings.Unbounded.Unbounded_String;
      Formatter : ChronAda.Formatters.Plain_Formatter;
   end record;

   type Memory_Sink is limited new Sink_Interface with record
      Buffer    : Memory_Buffer;
      Formatter : ChronAda.Formatters.Plain_Formatter;
   end record;

end ChronAda.Sinks;
