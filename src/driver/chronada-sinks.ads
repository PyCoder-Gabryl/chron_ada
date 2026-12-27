--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Interfejs sinków docelowych (Sink_Interface) oraz gotowe
--                    implementacje Console_Sink (ANSI) i File_Sink (sesyjny
--                    zapis do struktury katalogów logs/YYYY/MM/DD/).
--                    Zasada bezpieczeństwa: wewnątrz Write/Flush/Close nie
--                    wolno wywoływać procedur ChronAda.* (ryzyko deadlocka).
--  ============================================================================
--  PATH:             src/driver/chronada-sinks.ads
--  CREATED:          2026-12-27
--  ============================================================================

with Ada.Calendar;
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

   overriding procedure Write
     (Self : in out File_Sink;
      Rec  : in     ChronAda.Records.Log_Record);

   overriding procedure Flush (Self : in out File_Sink);

   overriding procedure Close (Self : in out File_Sink);

private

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

end ChronAda.Sinks;
