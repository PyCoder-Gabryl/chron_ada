--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja sterownika I/O dla ChronAda.
--                    Zapewnia przenośne budowanie ścieżek (Ada.Directories),
--                    automatyczne zamykanie pliku przy wyjściu z programu (RAII)
--                    oraz odporność na błędy dysku (fail-safe).
--  ============================================================================
--  PATH:             src/driver/chronada-io.adb
--  CREATED:          2026-12-16
--  ============================================================================

with Ada.Calendar;
with Ada.Calendar.Formatting;
with Ada.Calendar.Time_Zones;
with Ada.Characters.Latin_1;
with Ada.Directories;
with Ada.Exceptions;
with Ada.Finalization;
with Ada.Synchronous_Task_Control;
with Ada.Text_IO;
with ChronAda.Levels;

package body ChronAda.IO is
   pragma SPARK_Mode (Off);

   --  =========================================================================
   --  SEKCJA DEFINICJI
   --  =========================================================================

   --  Format "YYYY-MM-DD HH:MM:SS" zwracany przez Ada.Calendar.Formatting.Image
   --  ma zawsze dokładnie 19 znaków.
   subtype Timestamp_String is String (1 .. 19);

   --  Sekwencje sterujące ANSI (używamy Ada.Characters.Latin_1.ESC zamiast
   --  przestarzałego pakietu Standard.ASCII blokowanego przez chron_ada.adc).
   Esc_Char   : constant Character := Ada.Characters.Latin_1.ESC;
   Ansi_Reset : constant String    := Esc_Char & "[0m";

   --  Strażnik zamka wątkowego oparty o wzorzec RAII (Limited_Controlled).
   --  Gwarantuje zwolnienie zamka nawet w przypadku wystąpienia wyjątku.
   type Lock_Guard_Type is new Ada.Finalization.Limited_Controlled with null record;

   overriding procedure Initialize (Guard : in out Lock_Guard_Type);
   overriding procedure Finalize (Guard : in out Lock_Guard_Type);

   --  Strażnik życia sesji: automatycznie zamyka i spłukuje plik logu
   --  podczas kończenia programu, nawet jeśli użytkownik zapomni o Shutdown.
   type Session_Guard_Type is new Ada.Finalization.Limited_Controlled with null record;

   overriding procedure Finalize (Guard : in out Session_Guard_Type);

   --  Deklaracje zapowiadające procedur pomocniczych wymagane przez flagę -gnatys.
   function Current_Timestamp return Timestamp_String;
   function Build_File_Name (Stamp : in Timestamp_String) return String;
   function Level_Color (Level : in Level_Type) return String;
   procedure Close_File_Internal;

   --  Zamek musi zostać zadeklarowany przed Session_Guard, ponieważ w Adzie
   --  finalizacja obiektów pakietowych zachodzi w odwrotnej kolejności.
   Access_Lock   : Ada.Synchronous_Task_Control.Suspension_Object;
   Session_Guard : Session_Guard_Type;
   pragma Unreferenced (Session_Guard);

   --  Stan wewnętrzny pojedynczej sesji loggera.
   Log_File         : Ada.Text_IO.File_Type;
   File_Opened      : Boolean    := False;
   Active_Min_Level : Level_Type := Level_Info;
   Colors_Enabled   : Boolean    := True;

   --  =========================================================================
   --  POMOCNICZE FUNKCJE WEWNĘTRZNE
   --  =========================================================================

   overriding procedure Initialize (Guard : in out Lock_Guard_Type) is
      pragma Unreferenced (Guard);
   begin
      Ada.Synchronous_Task_Control.Suspend_Until_True (Access_Lock);
   end Initialize;

   overriding procedure Finalize (Guard : in out Lock_Guard_Type) is
      pragma Unreferenced (Guard);
   begin
      Ada.Synchronous_Task_Control.Set_True (Access_Lock);
   end Finalize;

   --  Zwraca aktualny lokalny znacznik czasu w formacie "YYYY-MM-DD HH:MM:SS".
   function Current_Timestamp return Timestamp_String is
      Now    : constant Ada.Calendar.Time := Ada.Calendar.Clock;
      Offset : Ada.Calendar.Time_Zones.Time_Offset := 0;
   begin
      begin
         Offset := Ada.Calendar.Time_Zones.UTC_Time_Offset (Now);
      exception
         when Ada.Calendar.Time_Zones.Unknown_Zone_Error =>
            --  W razie braku informacji o strefie czasowej bezpiecznie używamy UTC.
            Offset := 0;
      end;

      return Ada.Calendar.Formatting.Image
        (Date                  => Now,
         Include_Time_Fraction => False,
         Time_Zone             => Offset);
   end Current_Timestamp;

   --  Buduje nazwę pliku sesyjnego bez dwukropków (bezpieczną także na Windows).
   function Build_File_Name (Stamp : in Timestamp_String) return String is
      Date_Part : constant String := Stamp (1 .. 10);
      Hour_Part : constant String := Stamp (12 .. 13);
      Min_Part  : constant String := Stamp (15 .. 16);
      Sec_Part  : constant String := Stamp (18 .. 19);
   begin
      return "chron-" & Date_Part & "T" & Hour_Part & "-" & Min_Part & "-" & Sec_Part & ".log";
   end Build_File_Name;

   --  Zwraca kod koloru ANSI przypisany do poziomu ważności komunikatu.
   function Level_Color (Level : in Level_Type) return String is
   begin
      case Level is
         when Level_Trace =>
            return Esc_Char & "[90m";
         when Level_Debug =>
            return Esc_Char & "[36m";
         when Level_Info =>
            return Esc_Char & "[32m";
         when Level_Warn =>
            return Esc_Char & "[33m";
         when Level_Error =>
            return Esc_Char & "[31m";
         when Level_Critical =>
            return Esc_Char & "[1;31m";
      end case;
   end Level_Color;

   --  Wewnętrzne zamknięcie pliku wykonywane pod aktywnym zamkiem Access_Lock.
   procedure Close_File_Internal is
      End_Stamp : constant Timestamp_String := Current_Timestamp;
   begin
      if File_Opened and then Ada.Text_IO.Is_Open (Log_File) then
         begin
            Ada.Text_IO.Put_Line
              (File => Log_File,
               Item => "=== SESSION END " & End_Stamp & " (clean) ===");
            Ada.Text_IO.Flush (File => Log_File);
         exception
            when others =>
               null;
         end;

         begin
            Ada.Text_IO.Close (File => Log_File);
         exception
            when others =>
               null;
         end;
      end if;

      File_Opened := False;
   end Close_File_Internal;

   overriding procedure Finalize (Guard : in out Session_Guard_Type) is
      pragma Unreferenced (Guard);
   begin
      Close_Session;
   end Finalize;

   --  =========================================================================
   --  IMPLEMENTACJA PRYWATNA
   --  =========================================================================

   procedure Open_Session
     (Log_Dir    : in String;
      Min_Level  : in Level_Type;
      Use_Colors : in Boolean)
   is
      Lock_Guard : Lock_Guard_Type;
      pragma Unreferenced (Lock_Guard);

      Stamp : constant Timestamp_String := Current_Timestamp;
   begin
      Close_File_Internal;

      Active_Min_Level := Min_Level;
      Colors_Enabled   := Use_Colors;

      if Log_Dir'Length = 0 then
         return;
      end if;

      declare
         Year_Dir  : constant String := Ada.Directories.Compose (Log_Dir, Stamp (1 .. 4));
         Month_Dir : constant String := Ada.Directories.Compose (Year_Dir, Stamp (6 .. 7));
         Day_Dir   : constant String := Ada.Directories.Compose (Month_Dir, Stamp (9 .. 10));
         Full_Path : constant String := Ada.Directories.Compose (Day_Dir, Build_File_Name (Stamp));
      begin
         Ada.Directories.Create_Path (New_Directory => Day_Dir);

         if Ada.Directories.Exists (Full_Path) then
            Ada.Text_IO.Open
              (File => Log_File,
               Mode => Ada.Text_IO.Append_File,
               Name => Full_Path);
         else
            Ada.Text_IO.Create
              (File => Log_File,
               Mode => Ada.Text_IO.Out_File,
               Name => Full_Path);
         end if;

         File_Opened := True;
         Ada.Text_IO.Put_Line
           (File => Log_File,
            Item => "=== SESSION START " & Stamp & " ===");
         Ada.Text_IO.Flush (File => Log_File);
      exception
         when E : others =>
            --  Zasada fail-safe: błąd dysku nie może zatrzymać działania aplikacji klienta.
            File_Opened := False;
            Ada.Text_IO.Put_Line
              (File => Ada.Text_IO.Standard_Error,
               Item => "[ChronAda] Warning: cannot open log file ("
                       & Ada.Exceptions.Exception_Message (E)
                       & "). Falling back to console only.");
      end;
   end Open_Session;

   procedure Close_Session is
      Lock_Guard : Lock_Guard_Type;
      pragma Unreferenced (Lock_Guard);
   begin
      Close_File_Internal;
   end Close_Session;

   procedure Set_Min_Level (Min_Level : in Level_Type) is
      Lock_Guard : Lock_Guard_Type;
      pragma Unreferenced (Lock_Guard);
   begin
      Active_Min_Level := Min_Level;
   end Set_Min_Level;

   function Get_Min_Level return Level_Type is
      Lock_Guard : Lock_Guard_Type;
      pragma Unreferenced (Lock_Guard);
   begin
      return Active_Min_Level;
   end Get_Min_Level;

   procedure Write_Entry
     (Level   : in Level_Type;
      Message : in String)
   is
      Lock_Guard : Lock_Guard_Type;
      pragma Unreferenced (Lock_Guard);
   begin
      if not ChronAda.Levels.Should_Log (Message_Level => Level, Min_Level => Active_Min_Level) then
         return;
      end if;

      declare
         Stamp     : constant Timestamp_String           := Current_Timestamp;
         Tag       : constant ChronAda.Levels.Label_String := ChronAda.Levels.To_Label (Level);
         Plain_Row : constant String                       := Stamp & " " & Tag & " " & Message;
      begin
         if Colors_Enabled then
            Ada.Text_IO.Put_Line
              (File => Ada.Text_IO.Standard_Output,
               Item => Level_Color (Level) & Plain_Row & Ansi_Reset);
         else
            Ada.Text_IO.Put_Line
              (File => Ada.Text_IO.Standard_Output,
               Item => Plain_Row);
         end if;

         if File_Opened and then Ada.Text_IO.Is_Open (Log_File) then
            begin
               Ada.Text_IO.Put_Line (File => Log_File, Item => Plain_Row);
               Ada.Text_IO.Flush (File => Log_File);
            exception
               when E : others =>
                  File_Opened := False;
                  Ada.Text_IO.Put_Line
                    (File => Ada.Text_IO.Standard_Error,
                     Item => "[ChronAda] Warning: log write failed ("
                             & Ada.Exceptions.Exception_Message (E)
                             & "). Disabling file output.");
            end;
         end if;
      end;
   end Write_Entry;

begin
   --  Otwarcie zamka po zakończeniu inicjalizacji zmiennych pakietowych.
   Ada.Synchronous_Task_Control.Set_True (Access_Lock);
end ChronAda.IO;
