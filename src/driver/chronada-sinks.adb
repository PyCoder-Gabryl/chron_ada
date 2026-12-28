--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja sinków Console_Sink, File_Sink, Null_Sink
--                    oraz chronionego bufora FIFO Memory_Sink.
--  ============================================================================
--  PATH:             src/driver/chronada-sinks.adb
--  CREATED:          2026-12-27
--  ============================================================================

with Ada.Characters.Latin_1;
with Ada.Directories;
with Ada.Exceptions;
with Ada.Strings.Fixed;

package body ChronAda.Sinks is
   pragma SPARK_Mode (Off);

   use Ada.Strings.Unbounded;

   subtype Timestamp_String is String (1 .. 19);

   --  Sekwencje sterujące ANSI (używamy Ada.Characters.Latin_1.ESC zamiast
   --  przestarzałego pakietu Standard.ASCII blokowanego przez chron_ada.adc).
   Esc_Char   : constant Character := Ada.Characters.Latin_1.ESC;
   Ansi_Reset : constant String    := Esc_Char & "[0m";

   --  Deklaracje zapowiadające procedur pomocniczych wymagane przez -gnatys.
   function Level_Color (Level : in Level_Type) return String;
   function Build_File_Name (Stamp : in Timestamp_String) return String;
   function Matches_Text (Line : in Unbounded_String; Substring : in String) return Boolean;

   --  =========================================================================
   --  POMOCNICZE FUNKCJE WEWNĘTRZNE
   --  =========================================================================

   --  Progi kolorów obsługują zarówno stałe standardowe, jak i własne poziomy.
   function Level_Color (Level : in Level_Type) return String is
   begin
      if Level < Level_Debug then
         return Esc_Char & "[90m";
      elsif Level < Level_Info then
         return Esc_Char & "[36m";
      elsif Level < Level_Warn then
         return Esc_Char & "[32m";
      elsif Level < Level_Error then
         return Esc_Char & "[33m";
      elsif Level < Level_Critical then
         return Esc_Char & "[31m";
      else
         return Esc_Char & "[1;31m";
      end if;
   end Level_Color;

   --  Buduje nazwę pliku sesyjnego bez dwukropków (bezpieczną także na Windows).
   function Build_File_Name (Stamp : in Timestamp_String) return String is
      Date_Part : constant String := Stamp (1 .. 10);
      Hour_Part : constant String := Stamp (12 .. 13);
      Min_Part  : constant String := Stamp (15 .. 16);
      Sec_Part  : constant String := Stamp (18 .. 19);
   begin
      return "chron-" & Date_Part & "T" & Hour_Part & "-" & Min_Part & "-" & Sec_Part & ".log";
   end Build_File_Name;

   function Matches_Text (Line : in Unbounded_String; Substring : in String) return Boolean is
   begin
      if Substring'Length = 0 then
         return True;
      end if;
      return Ada.Strings.Fixed.Index (To_String (Line), Substring) > 0;
   end Matches_Text;

   --  =========================================================================
   --  CONSOLE_SINK
   --  =========================================================================

   procedure Set_Colors
     (Self       : in out Console_Sink;
      Use_Colors : in     Boolean) is
   begin
      Self.Colors_Enabled := Use_Colors;
   end Set_Colors;

   procedure Set_Time_Fraction
     (Self    : in out Console_Sink;
      Enabled : in     Boolean) is
   begin
      Self.Formatter.Include_Time_Fraction := Enabled;
   end Set_Time_Fraction;

   overriding procedure Write
     (Self : in out Console_Sink;
      Rec  : in     ChronAda.Records.Log_Record)
   is
      Line : constant String := Self.Formatter.Format (Rec);
   begin
      if Self.Colors_Enabled then
         Ada.Text_IO.Put_Line
           (File => Ada.Text_IO.Standard_Output,
            Item => Level_Color (Rec.Level) & Line & Ansi_Reset);
      else
         Ada.Text_IO.Put_Line
           (File => Ada.Text_IO.Standard_Output,
            Item => Line);
      end if;
   end Write;

   overriding procedure Flush (Self : in out Console_Sink) is
      pragma Unreferenced (Self);
   begin
      Ada.Text_IO.Flush (File => Ada.Text_IO.Standard_Output);
   exception
      when others =>
         null;
   end Flush;

   overriding procedure Close (Self : in out Console_Sink) is
      pragma Unreferenced (Self);
   begin
      null;
   end Close;

   --  =========================================================================
   --  FILE_SINK
   --  =========================================================================

   procedure Open
     (Self    : in out File_Sink;
      Log_Dir : in     String;
      Stamp   : in     Ada.Calendar.Time := Ada.Calendar.Clock)
   is
      Stamp_Text : constant String :=
        ChronAda.Formatters.Format_Timestamp (Stamp, Include_Fraction => False);
   begin
      Self.Close;

      if Log_Dir'Length = 0 then
         return;
      end if;

      declare
         Year_Dir  : constant String := Ada.Directories.Compose (Log_Dir, Stamp_Text (1 .. 4));
         Month_Dir : constant String := Ada.Directories.Compose (Year_Dir, Stamp_Text (6 .. 7));
         Day_Dir   : constant String := Ada.Directories.Compose (Month_Dir, Stamp_Text (9 .. 10));
         Full_Path : constant String := Ada.Directories.Compose (Day_Dir, Build_File_Name (Stamp_Text));
      begin
         Ada.Directories.Create_Path (New_Directory => Day_Dir);

         if Ada.Directories.Exists (Full_Path) then
            Ada.Text_IO.Open
              (File => Self.File,
               Mode => Ada.Text_IO.Append_File,
               Name => Full_Path);
         else
            Ada.Text_IO.Create
              (File => Self.File,
               Mode => Ada.Text_IO.Out_File,
               Name => Full_Path);
         end if;

         Self.Opened    := True;
         Self.File_Path := To_Unbounded_String (Full_Path);
         Ada.Text_IO.Put_Line
           (File => Self.File,
            Item => "=== SESSION START " & Stamp_Text & " ===");
         Ada.Text_IO.Flush (File => Self.File);
      exception
         when E : others =>
            --  Zasada fail-safe: błąd dysku nie może zatrzymać aplikacji klienta.
            Self.Opened    := False;
            Self.File_Path := Null_Unbounded_String;
            Ada.Text_IO.Put_Line
              (File => Ada.Text_IO.Standard_Error,
               Item => "[ChronAda] Warning: cannot open log file ("
                       & Ada.Exceptions.Exception_Message (E)
                       & "). Falling back to console only.");
      end;
   end Open;

   function Is_Open (Self : in File_Sink) return Boolean is
   begin
      return Self.Opened and then Ada.Text_IO.Is_Open (Self.File);
   end Is_Open;

   function Current_Path (Self : in File_Sink) return String is
   begin
      return To_String (Self.File_Path);
   end Current_Path;

   procedure Set_Time_Fraction
     (Self    : in out File_Sink;
      Enabled : in     Boolean) is
   begin
      Self.Formatter.Include_Time_Fraction := Enabled;
   end Set_Time_Fraction;

   overriding procedure Write
     (Self : in out File_Sink;
      Rec  : in     ChronAda.Records.Log_Record) is
   begin
      if not Self.Is_Open then
         return;
      end if;

      begin
         Ada.Text_IO.Put_Line
           (File => Self.File,
            Item => Self.Formatter.Format (Rec));
         Ada.Text_IO.Flush (File => Self.File);
      exception
         when E : others =>
            Self.Opened := False;
            Ada.Text_IO.Put_Line
              (File => Ada.Text_IO.Standard_Error,
               Item => "[ChronAda] Warning: log write failed ("
                       & Ada.Exceptions.Exception_Message (E)
                       & "). Disabling file output.");
      end;
   end Write;

   overriding procedure Flush (Self : in out File_Sink) is
   begin
      if Self.Is_Open then
         begin
            Ada.Text_IO.Flush (File => Self.File);
         exception
            when others =>
               null;
         end;
      end if;
   end Flush;

   overriding procedure Close (Self : in out File_Sink) is
      End_Stamp : constant String :=
        ChronAda.Formatters.Format_Timestamp (Ada.Calendar.Clock, Include_Fraction => False);
   begin
      if Self.Is_Open then
         begin
            Ada.Text_IO.Put_Line
              (File => Self.File,
               Item => "=== SESSION END " & End_Stamp & " (clean) ===");
            Ada.Text_IO.Flush (File => Self.File);
         exception
            when others =>
               null;
         end;

         begin
            Ada.Text_IO.Close (File => Self.File);
         exception
            when others =>
               null;
         end;
      end if;

      Self.Opened := False;
   end Close;

   --  =========================================================================
   --  NULL_SINK
   --  =========================================================================

   overriding procedure Write
     (Self : in out Null_Sink;
      Rec  : in     ChronAda.Records.Log_Record)
   is
      pragma Unreferenced (Self, Rec);
   begin
      null;
   end Write;

   overriding procedure Flush (Self : in out Null_Sink) is
      pragma Unreferenced (Self);
   begin
      null;
   end Flush;

   overriding procedure Close (Self : in out Null_Sink) is
      pragma Unreferenced (Self);
   begin
      null;
   end Close;

   --  =========================================================================
   --  MEMORY_SINK
   --  =========================================================================

   protected body Memory_Buffer is

      procedure Configure (Max_Entries : in Memory_Capacity) is
      begin
         Capacity := Max_Entries;
         while Natural (Items.Length) > Capacity loop
            Items.Delete_First;
            Evicted := Evicted + 1;
         end loop;
      end Configure;

      procedure Push (Level : in Level_Type; Line : in String) is
      begin
         while Natural (Items.Length) >= Capacity loop
            Items.Delete_First;
            Evicted := Evicted + 1;
         end loop;

         Items.Append
           ((Level => Level,
             Line  => To_Unbounded_String (Line)));
      end Push;

      procedure Reset is
      begin
         Items.Clear;
         Evicted := 0;
      end Reset;

      function Total return Natural is
      begin
         return Natural (Items.Length);
      end Total;

      function Count_Level (Level : in Level_Type) return Natural is
         Result : Natural := 0;
      begin
         for Item of Items loop
            if Item.Level = Level then
               Result := Result + 1;
            end if;
         end loop;
         return Result;
      end Count_Level;

      function Dropped return Natural is
      begin
         return Evicted;
      end Dropped;

      function Has_Text (Substring : in String) return Boolean is
      begin
         for Item of Items loop
            if Matches_Text (Item.Line, Substring) then
               return True;
            end if;
         end loop;
         return False;
      end Has_Text;

      function Has_Level_Text
        (Level       : in Level_Type;
         Substring   : in String;
         Exact_Level : in Boolean) return Boolean is
      begin
         for Item of Items loop
            if (if Exact_Level then Item.Level = Level else Item.Level >= Level)
              and then Matches_Text (Item.Line, Substring)
            then
               return True;
            end if;
         end loop;
         return False;
      end Has_Level_Text;

   end Memory_Buffer;

   procedure Set_Capacity
     (Self        : in out Memory_Sink;
      Max_Entries : in     Memory_Capacity) is
   begin
      Self.Buffer.Configure (Max_Entries);
   end Set_Capacity;

   procedure Set_Time_Fraction
     (Self    : in out Memory_Sink;
      Enabled : in     Boolean) is
   begin
      Self.Formatter.Include_Time_Fraction := Enabled;
   end Set_Time_Fraction;

   procedure Clear (Self : in out Memory_Sink) is
   begin
      Self.Buffer.Reset;
   end Clear;

   function Count (Self : in Memory_Sink) return Natural is
   begin
      return Self.Buffer.Total;
   end Count;

   function Count
     (Self  : in Memory_Sink;
      Level : in Level_Type) return Natural is
   begin
      return Self.Buffer.Count_Level (Level);
   end Count;

   function Dropped_Count (Self : in Memory_Sink) return Natural is
   begin
      return Self.Buffer.Dropped;
   end Dropped_Count;

   function Contains
     (Self      : in Memory_Sink;
      Substring : in String) return Boolean is
   begin
      return Self.Buffer.Has_Text (Substring);
   end Contains;

   function Contains
     (Self        : in Memory_Sink;
      Level       : in Level_Type;
      Substring   : in String;
      Exact_Level : in Boolean := True) return Boolean is
   begin
      return Self.Buffer.Has_Level_Text (Level, Substring, Exact_Level);
   end Contains;

   overriding procedure Write
     (Self : in out Memory_Sink;
      Rec  : in     ChronAda.Records.Log_Record) is
   begin
      --  Formatujemy już na wejściu, więc wartości Secret nigdy nie trafiają
      --  do bufora pamięciowego w postaci jawnej.
      Self.Buffer.Push
        (Level => Rec.Level,
         Line  => Self.Formatter.Format (Rec));
   end Write;

   overriding procedure Flush (Self : in out Memory_Sink) is
      pragma Unreferenced (Self);
   begin
      null;
   end Flush;

   overriding procedure Close (Self : in out Memory_Sink) is
      pragma Unreferenced (Self);
   begin
      null;
   end Close;

end ChronAda.Sinks;
