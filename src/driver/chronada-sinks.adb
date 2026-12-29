--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja sinków Console_Sink, File_Sink (plain/json/
--                    logfmt, split_by_level, append_daily, rotacja numerowana
--                    .001 oraz retencja), Null_Sink i Memory_Sink.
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
   use type Ada.Calendar.Time;
   use type Ada.Directories.File_Kind;
   use type Ada.Directories.File_Size;

   subtype Timestamp_String is String (1 .. 19);

   Esc_Char   : constant Character := Ada.Characters.Latin_1.ESC;
   Ansi_Reset : constant String    := Esc_Char & "[0m";

   --  Deklaracje zapowiadające procedur pomocniczych wymagane przez -gnatys.
   function Level_Color (Level : in Level_Type) return String;
   function Format_Extension (Fmt : in File_Format_Type) return String;
   function Bucket_For (Level : in Level_Type; Split : in Boolean) return Level_Bucket_Type;
   function Bucket_Suffix (Bucket : in Level_Bucket_Type) return String;
   function Build_Session_Tag (Stamp : in Timestamp_String) return String;
   function Build_Day_Dir (Log_Dir : in String; Date_Part : in String) return String;
   function Build_Base_Name
     (Options     : in File_Options;
      Date_Part   : in String;
      Session_Tag : in String;
      Bucket      : in Level_Bucket_Type) return String;
   function Build_File_Path
     (Log_Dir     : in String;
      Options     : in File_Options;
      Date_Part   : in String;
      Session_Tag : in String;
      Fmt         : in File_Format_Type;
      Bucket      : in Level_Bucket_Type) return String;
   function Format_Session_Line
     (Fmt    : in File_Format_Type;
      Stamp  : in Ada.Calendar.Time;
      Event  : in String;
      Run_Id : in String := "";
      Status : in String := "clean";
      Reason : in String := "") return String;
   function Zero_Pad_3 (Num : in Positive) return String;
   function Next_Rotated_Path
     (Base_Path : in String;
      Ext       : in String) return String;
   procedure Open_Slot
     (Self   : in out File_Sink;
      Fmt    : in     File_Format_Type;
      Bucket : in     Level_Bucket_Type;
      Stamp  : in     Ada.Calendar.Time);
   procedure Close_Slot
     (Self   : in out File_Sink;
      Fmt    : in     File_Format_Type;
      Bucket : in     Level_Bucket_Type;
      Stamp  : in     Ada.Calendar.Time);
   procedure Close_All_Slots
     (Self  : in out File_Sink;
      Stamp : in     Ada.Calendar.Time);
   procedure Rotate_Slot
     (Self   : in out File_Sink;
      Fmt    : in     File_Format_Type;
      Bucket : in     Level_Bucket_Type;
      Stamp  : in     Ada.Calendar.Time);
   procedure Write_To_Format
     (Self   : in out File_Sink;
      Fmt    : in     File_Format_Type;
      Bucket : in     Level_Bucket_Type;
      Stamp  : in     Ada.Calendar.Time;
      Line   : in     String);
   procedure Run_Retention
     (Self : in File_Sink;
      Dir  : in String;
      Now  : in Ada.Calendar.Time);
   function Matches_Text (Line : in Unbounded_String; Substring : in String) return Boolean;

   --  =========================================================================
   --  POMOCNICZE FUNKCJE WEWNĘTRZNE
   --  =========================================================================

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

   function Format_Extension (Fmt : in File_Format_Type) return String is
   begin
      case Fmt is
         when Format_Plain  => return ".log";
         when Format_Json   => return ".jsonl";
         when Format_Logfmt => return ".logfmt";
      end case;
   end Format_Extension;

   function Bucket_For (Level : in Level_Type; Split : in Boolean) return Level_Bucket_Type is
   begin
      if not Split then
         return Bucket_All;
      end if;

      case Level is
         when Level_Trace    => return Bucket_Trace;
         when Level_Debug    => return Bucket_Debug;
         when Level_Info     => return Bucket_Info;
         when Level_Warn     => return Bucket_Warn;
         when Level_Error    => return Bucket_Error;
         when Level_Critical => return Bucket_Critical;
         when others         => return Bucket_Custom;
      end case;
   end Bucket_For;

   function Bucket_Suffix (Bucket : in Level_Bucket_Type) return String is
   begin
      case Bucket is
         when Bucket_All      => return "";
         when Bucket_Trace    => return "-trace";
         when Bucket_Debug    => return "-debug";
         when Bucket_Info     => return "-info";
         when Bucket_Warn     => return "-warn";
         when Bucket_Error    => return "-error";
         when Bucket_Critical => return "-critical";
         when Bucket_Custom   => return "-custom";
      end case;
   end Bucket_Suffix;

   function Build_Session_Tag (Stamp : in Timestamp_String) return String is
      Date_Part : constant String := Stamp (1 .. 10);
      Hour_Part : constant String := Stamp (12 .. 13);
      Min_Part  : constant String := Stamp (15 .. 16);
      Sec_Part  : constant String := Stamp (18 .. 19);
   begin
      return Date_Part & "T" & Hour_Part & "-" & Min_Part & "-" & Sec_Part;
   end Build_Session_Tag;

   function Build_Day_Dir (Log_Dir : in String; Date_Part : in String) return String is
      F         : constant Positive := Date_Part'First;
      Year_Dir  : constant String   := Ada.Directories.Compose (Log_Dir, Date_Part (F .. F + 3));
      Month_Dir : constant String   := Ada.Directories.Compose (Year_Dir, Date_Part (F + 5 .. F + 6));
   begin
      return Ada.Directories.Compose (Month_Dir, Date_Part (F + 8 .. F + 9));
   end Build_Day_Dir;

   function Build_Base_Name
     (Options     : in File_Options;
      Date_Part   : in String;
      Session_Tag : in String;
      Bucket      : in Level_Bucket_Type) return String is
   begin
      case Options.On_Start is
         when On_Start_New_File =>
            return "chron-" & Session_Tag & Bucket_Suffix (Bucket);
         when On_Start_Append_Daily =>
            return "chron-" & Date_Part & Bucket_Suffix (Bucket);
      end case;
   end Build_Base_Name;

   function Build_File_Path
     (Log_Dir     : in String;
      Options     : in File_Options;
      Date_Part   : in String;
      Session_Tag : in String;
      Fmt         : in File_Format_Type;
      Bucket      : in Level_Bucket_Type) return String
   is
      Day_Dir : constant String := Build_Day_Dir (Log_Dir, Date_Part);
      Name    : constant String :=
        Build_Base_Name (Options, Date_Part, Session_Tag, Bucket) & Format_Extension (Fmt);
   begin
      return Ada.Directories.Compose (Day_Dir, Name);
   end Build_File_Path;

   function Format_Session_Line
     (Fmt    : in File_Format_Type;
      Stamp  : in Ada.Calendar.Time;
      Event  : in String;
      Run_Id : in String := "";
      Status : in String := "clean";
      Reason : in String := "") return String
   is
      Id_Plain : constant String := (if Run_Id'Length > 0 then " run_id=" & Run_Id else "");
      Id_Json  : constant String :=
        (if Run_Id'Length > 0
         then ",""run_id"":""" & ChronAda.Formatters.Escape_Json (Run_Id) & """"
         else "");
      Id_Fmt   : constant String :=
        (if Run_Id'Length > 0
         then " run_id=" & ChronAda.Formatters.Format_Logfmt_Value (Run_Id)
         else "");
   begin
      case Fmt is
         when Format_Plain =>
            if Event = "session_start" then
               return "=== SESSION START "
                 & ChronAda.Formatters.Format_Timestamp (Stamp, Include_Fraction => False)
                 & Id_Plain
                 & " ===";
            elsif Reason'Length > 0 then
               return "=== SESSION END "
                 & ChronAda.Formatters.Format_Timestamp (Stamp, Include_Fraction => False)
                 & " (" & Status & ": " & Reason & ") ===";
            else
               return "=== SESSION END "
                 & ChronAda.Formatters.Format_Timestamp (Stamp, Include_Fraction => False)
                 & " (" & Status & ") ===";
            end if;
         when Format_Json =>
            if Event = "session_start" then
               return
                 "{""ts"":"""
                 & ChronAda.Formatters.Format_ISO_Timestamp (Stamp, Include_Fraction => False)
                 & """,""event"":""" & Event & """" & Id_Json & "}";
            elsif Reason'Length > 0 then
               return
                 "{""ts"":"""
                 & ChronAda.Formatters.Format_ISO_Timestamp (Stamp, Include_Fraction => False)
                 & """,""event"":""" & Event & """,""status"":"""
                 & ChronAda.Formatters.Escape_Json (Status)
                 & """,""reason"":"""
                 & ChronAda.Formatters.Escape_Json (Reason) & """" & Id_Json & "}";
            else
               return
                 "{""ts"":"""
                 & ChronAda.Formatters.Format_ISO_Timestamp (Stamp, Include_Fraction => False)
                 & """,""event"":""" & Event & """,""status"":"""
                 & ChronAda.Formatters.Escape_Json (Status) & """" & Id_Json & "}";
            end if;
         when Format_Logfmt =>
            if Event = "session_start" then
               return
                 "ts="
                 & ChronAda.Formatters.Format_ISO_Timestamp (Stamp, Include_Fraction => False)
                 & " event=" & Event & Id_Fmt;
            elsif Reason'Length > 0 then
               return
                 "ts="
                 & ChronAda.Formatters.Format_ISO_Timestamp (Stamp, Include_Fraction => False)
                 & " event=" & Event
                 & " status=" & Status
                 & " reason=" & ChronAda.Formatters.Format_Logfmt_Value (Reason)
                 & Id_Fmt;
            else
               return
                 "ts="
                 & ChronAda.Formatters.Format_ISO_Timestamp (Stamp, Include_Fraction => False)
                 & " event=" & Event
                 & " status=" & Status
                 & Id_Fmt;
            end if;
      end case;
   end Format_Session_Line;

   function Zero_Pad_3 (Num : in Positive) return String is
      Img : constant String := Positive'Image (Num);
      Raw : constant String := Img (Img'First + 1 .. Img'Last);
   begin
      if Raw'Length = 1 then
         return "00" & Raw;
      elsif Raw'Length = 2 then
         return "0" & Raw;
      else
         return Raw;
      end if;
   end Zero_Pad_3;

   function Next_Rotated_Path
     (Base_Path : in String;
      Ext       : in String) return String
   is
      Stem : constant String :=
        Base_Path (Base_Path'First .. Base_Path'Last - Ext'Length);
      Idx  : Positive := 1;
   begin
      loop
         declare
            Candidate : constant String := Stem & "." & Zero_Pad_3 (Idx) & Ext;
         begin
            if not Ada.Directories.Exists (Candidate) then
               return Candidate;
            end if;
         end;
         Idx := Idx + 1;
      end loop;
   end Next_Rotated_Path;

   function Matches_Text (Line : in Unbounded_String; Substring : in String) return Boolean is
   begin
      if Substring'Length = 0 then
         return True;
      end if;
      return Ada.Strings.Fixed.Index (To_String (Line), Substring) > 0;
   end Matches_Text;

   procedure Open_Slot
     (Self   : in out File_Sink;
      Fmt    : in     File_Format_Type;
      Bucket : in     Level_Bucket_Type;
      Stamp  : in     Ada.Calendar.Time)
   is
      Dir_Root  : constant String := To_String (Self.Log_Dir);
      Day_Dir   : constant String := Build_Day_Dir (Dir_Root, Self.Active_Date);
      Full_Path : constant String :=
        Build_File_Path (Dir_Root, Self.Options, Self.Active_Date, Self.Session_Tag, Fmt, Bucket);
      Header    : constant String := Format_Session_Line (Fmt, Stamp, "session_start", To_String (Self.Run_Id));
   begin
      if Dir_Root'Length = 0 then
         return;
      end if;

      Ada.Directories.Create_Path (New_Directory => Day_Dir);

      if Ada.Directories.Exists (Full_Path) then
         declare
            Existing_Size : constant Ada.Directories.File_Size := Ada.Directories.Size (Full_Path);
         begin
            if Existing_Size > Ada.Directories.File_Size (Natural'Last) then
               Self.Slots (Fmt, Bucket).Bytes_Written := Natural'Last;
            else
               Self.Slots (Fmt, Bucket).Bytes_Written := Natural (Existing_Size);
            end if;
         end;

         Ada.Text_IO.Open
           (File => Self.Slots (Fmt, Bucket).File,
            Mode => Ada.Text_IO.Append_File,
            Name => Full_Path);
      else
         Self.Slots (Fmt, Bucket).Bytes_Written := 0;
         Ada.Text_IO.Create
           (File => Self.Slots (Fmt, Bucket).File,
            Mode => Ada.Text_IO.Out_File,
            Name => Full_Path);
      end if;

      Self.Slots (Fmt, Bucket).Opened    := True;
      Self.Slots (Fmt, Bucket).File_Path := To_Unbounded_String (Full_Path);

      if Length (Self.Primary_Path) = 0 then
         Self.Primary_Path := To_Unbounded_String (Full_Path);
      end if;

      Ada.Text_IO.Put_Line (File => Self.Slots (Fmt, Bucket).File, Item => Header);
      Ada.Text_IO.Flush (File => Self.Slots (Fmt, Bucket).File);
      Self.Slots (Fmt, Bucket).Bytes_Written :=
        Self.Slots (Fmt, Bucket).Bytes_Written + Header'Length + 1;
   exception
      when E : others =>
         Self.Slots (Fmt, Bucket).Opened    := False;
         Self.Slots (Fmt, Bucket).File_Path := Null_Unbounded_String;
         Ada.Text_IO.Put_Line
           (File => Ada.Text_IO.Standard_Error,
            Item => "[ChronAda] Warning: cannot open log file ("
                    & Ada.Exceptions.Exception_Message (E)
                    & ").");
   end Open_Slot;

   procedure Close_Slot
     (Self   : in out File_Sink;
      Fmt    : in     File_Format_Type;
      Bucket : in     Level_Bucket_Type;
      Stamp  : in     Ada.Calendar.Time) is
   begin
      if Self.Slots (Fmt, Bucket).Opened
        and then Ada.Text_IO.Is_Open (Self.Slots (Fmt, Bucket).File)
      then
         begin
            Ada.Text_IO.Put_Line
              (File => Self.Slots (Fmt, Bucket).File,
               Item => Format_Session_Line (Fmt, Stamp, "session_end", To_String (Self.Run_Id), "clean"));
            Ada.Text_IO.Flush (File => Self.Slots (Fmt, Bucket).File);
         exception
            when others =>
               null;
         end;

         begin
            Ada.Text_IO.Close (File => Self.Slots (Fmt, Bucket).File);
         exception
            when others =>
               null;
         end;
      end if;

      Self.Slots (Fmt, Bucket).Opened        := False;
      Self.Slots (Fmt, Bucket).Bytes_Written := 0;
   end Close_Slot;

   procedure Close_All_Slots
     (Self  : in out File_Sink;
      Stamp : in     Ada.Calendar.Time) is
   begin
      for Fmt in File_Format_Type loop
         for Bucket in Level_Bucket_Type loop
            Close_Slot (Self, Fmt, Bucket, Stamp);
         end loop;
      end loop;
   end Close_All_Slots;

   procedure Rotate_Slot
     (Self   : in out File_Sink;
      Fmt    : in     File_Format_Type;
      Bucket : in     Level_Bucket_Type;
      Stamp  : in     Ada.Calendar.Time)
   is
      Current : constant String := To_String (Self.Slots (Fmt, Bucket).File_Path);
      Ext     : constant String := Format_Extension (Fmt);
   begin
      if not Self.Slots (Fmt, Bucket).Opened then
         return;
      end if;

      if Ada.Text_IO.Is_Open (Self.Slots (Fmt, Bucket).File) then
         begin
            Ada.Text_IO.Flush (Self.Slots (Fmt, Bucket).File);
            Ada.Text_IO.Close (Self.Slots (Fmt, Bucket).File);
         exception
            when others =>
               null;
         end;
      end if;

      Self.Slots (Fmt, Bucket).Opened        := False;
      Self.Slots (Fmt, Bucket).Bytes_Written := 0;

      if Current'Length > 0 and then Ada.Directories.Exists (Current) then
         declare
            Target : constant String := Next_Rotated_Path (Current, Ext);
         begin
            Ada.Directories.Rename (Old_Name => Current, New_Name => Target);
         exception
            when others =>
               null;
         end;
      end if;

      Open_Slot (Self, Fmt, Bucket, Stamp);
   end Rotate_Slot;

   procedure Write_To_Format
     (Self   : in out File_Sink;
      Fmt    : in     File_Format_Type;
      Bucket : in     Level_Bucket_Type;
      Stamp  : in     Ada.Calendar.Time;
      Line   : in     String)
   is
      Line_Bytes : constant Natural := Line'Length + 1;
   begin
      if not Self.Slots (Fmt, Bucket).Opened then
         Open_Slot (Self, Fmt, Bucket, Stamp);
      end if;

      if not Self.Slots (Fmt, Bucket).Opened
        or else not Ada.Text_IO.Is_Open (Self.Slots (Fmt, Bucket).File)
      then
         return;
      end if;

      if Self.Options.Max_File_Size_Bytes > 0
        and then Self.Slots (Fmt, Bucket).Bytes_Written > 0
        and then Self.Slots (Fmt, Bucket).Bytes_Written + Line_Bytes > Self.Options.Max_File_Size_Bytes
      then
         Rotate_Slot (Self, Fmt, Bucket, Stamp);
      end if;

      if not Self.Slots (Fmt, Bucket).Opened
        or else not Ada.Text_IO.Is_Open (Self.Slots (Fmt, Bucket).File)
      then
         return;
      end if;

      begin
         Ada.Text_IO.Put_Line (File => Self.Slots (Fmt, Bucket).File, Item => Line);
         Ada.Text_IO.Flush (File => Self.Slots (Fmt, Bucket).File);
         Self.Slots (Fmt, Bucket).Bytes_Written :=
           Self.Slots (Fmt, Bucket).Bytes_Written + Line_Bytes;
      exception
         when E : others =>
            Self.Slots (Fmt, Bucket).Opened := False;
            Ada.Text_IO.Put_Line
              (File => Ada.Text_IO.Standard_Error,
               Item => "[ChronAda] Warning: log write failed ("
                       & Ada.Exceptions.Exception_Message (E)
                       & ").");
      end;
   end Write_To_Format;

   procedure Run_Retention
     (Self : in File_Sink;
      Dir  : in String;
      Now  : in Ada.Calendar.Time)
   is
      Max_Age : constant Duration := Duration (Self.Options.Retention_Days) * 86_400.0;
      Search  : Ada.Directories.Search_Type;
      Item    : Ada.Directories.Directory_Entry_Type;
   begin
      if Self.Options.Retention_Days = 0
        or else Dir'Length = 0
        or else not Ada.Directories.Exists (Dir)
      then
         return;
      end if;

      Ada.Directories.Start_Search (Search => Search, Directory => Dir, Pattern => "*");
      while Ada.Directories.More_Entries (Search) loop
         Ada.Directories.Get_Next_Entry (Search, Item);
         declare
            Simple : constant String := Ada.Directories.Simple_Name (Item);
            Full   : constant String := Ada.Directories.Full_Name (Item);
         begin
            if Simple /= "." and then Simple /= ".." then
               if Ada.Directories.Kind (Item) = Ada.Directories.Directory then
                  Run_Retention (Self, Full, Now);
               elsif Ada.Directories.Kind (Item) = Ada.Directories.Ordinary_File then
                  declare
                     Ext    : constant String := Ada.Directories.Extension (Full);
                     Is_Log : constant Boolean :=
                       Simple'Length >= 6
                       and then Simple (Simple'First .. Simple'First + 5) = "chron-"
                       and then (Ext = "log" or else Ext = "jsonl" or else Ext = "logfmt");
                  begin
                     if Is_Log then
                        declare
                           Is_Active : Boolean := False;
                        begin
                           for Fmt in File_Format_Type loop
                              for Bucket in Level_Bucket_Type loop
                                 if Self.Slots (Fmt, Bucket).Opened
                                   and then To_String (Self.Slots (Fmt, Bucket).File_Path) = Full
                                 then
                                    Is_Active := True;
                                 end if;
                              end loop;
                           end loop;

                           if not Is_Active then
                              begin
                                 if Now - Ada.Directories.Modification_Time (Item) > Max_Age then
                                    Ada.Directories.Delete_File (Full);
                                 end if;
                              exception
                                 when others =>
                                    null;
                              end;
                           end if;
                        end;
                     end if;
                  end;
               end if;
            end if;
         end;
      end loop;
      Ada.Directories.End_Search (Search);
   exception
      when others =>
         null;
   end Run_Retention;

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

   procedure Set_Options
     (Self    : in out File_Sink;
      Options : in     File_Options) is
   begin
      Self.Options := Options;
   end Set_Options;

   function Get_Options (Self : in File_Sink) return File_Options is
   begin
      return Self.Options;
   end Get_Options;

   procedure Set_Run_Id
     (Self   : in out File_Sink;
      Run_Id : in     String) is
   begin
      Self.Run_Id := To_Unbounded_String (Run_Id);
   end Set_Run_Id;

   function Get_Run_Id (Self : in File_Sink) return String is
   begin
      return To_String (Self.Run_Id);
   end Get_Run_Id;

   procedure Close_Crashed
     (Self   : in out File_Sink;
      Reason : in     String := "")
   is
      Stamp : constant Ada.Calendar.Time := Ada.Calendar.Clock;
   begin
      for Fmt in File_Format_Type loop
         for Bucket in Level_Bucket_Type loop
            if Self.Slots (Fmt, Bucket).Opened
              and then Ada.Text_IO.Is_Open (Self.Slots (Fmt, Bucket).File)
            then
               begin
                  Ada.Text_IO.Put_Line
                    (File => Self.Slots (Fmt, Bucket).File,
                     Item => Format_Session_Line
                       (Fmt    => Fmt,
                        Stamp  => Stamp,
                        Event  => "session_end",
                        Run_Id => To_String (Self.Run_Id),
                        Status => "crashed",
                        Reason => Reason));
                  Ada.Text_IO.Flush (File => Self.Slots (Fmt, Bucket).File);
               exception
                  when others =>
                     null;
               end;

               begin
                  Ada.Text_IO.Close (File => Self.Slots (Fmt, Bucket).File);
               exception
                  when others =>
                     null;
               end;
            end if;

            Self.Slots (Fmt, Bucket).Opened        := False;
            Self.Slots (Fmt, Bucket).Bytes_Written := 0;
         end loop;
      end loop;
      Self.Session_Active := False;
   end Close_Crashed;

   procedure Open
     (Self    : in out File_Sink;
      Log_Dir : in     String;
      Stamp   : in     Ada.Calendar.Time := Ada.Calendar.Clock)
   is
      Stamp_Text : constant String :=
        ChronAda.Formatters.Format_Timestamp (Stamp, Include_Fraction => False);
   begin
      Self.Close;

      Self.Log_Dir      := To_Unbounded_String (Log_Dir);
      Self.Primary_Path := Null_Unbounded_String;
      Self.Active_Date  := Stamp_Text (1 .. 10);
      Self.Session_Tag  := Build_Session_Tag (Stamp_Text);

      if Log_Dir'Length = 0 then
         Self.Session_Active := False;
         return;
      end if;

      Self.Session_Active := True;
      Run_Retention (Self, Log_Dir, Stamp);

      if not Self.Options.Split_By_Level then
         for Fmt in File_Format_Type loop
            if Self.Options.Formats (Fmt) then
               Open_Slot (Self, Fmt, Bucket_All, Stamp);
            end if;
         end loop;
      end if;
   end Open;

   function Is_Open (Self : in File_Sink) return Boolean is
   begin
      for Fmt in File_Format_Type loop
         for Bucket in Level_Bucket_Type loop
            if Self.Slots (Fmt, Bucket).Opened
              and then Ada.Text_IO.Is_Open (Self.Slots (Fmt, Bucket).File)
            then
               return True;
            end if;
         end loop;
      end loop;
      return False;
   end Is_Open;

   function Current_Path (Self : in File_Sink) return String is
   begin
      return To_String (Self.Primary_Path);
   end Current_Path;

   procedure Set_Time_Fraction
     (Self    : in out File_Sink;
      Enabled : in     Boolean) is
   begin
      Self.Plain_Fmt.Include_Time_Fraction  := Enabled;
      Self.Json_Fmt.Include_Time_Fraction   := Enabled;
      Self.Logfmt_Fmt.Include_Time_Fraction := Enabled;
   end Set_Time_Fraction;

   overriding procedure Write
     (Self : in out File_Sink;
      Rec  : in     ChronAda.Records.Log_Record)
   is
      Rec_Stamp  : constant String :=
        ChronAda.Formatters.Format_Timestamp (Rec.Timestamp, Include_Fraction => False);
      Rec_Date   : constant String := Rec_Stamp (1 .. 10);
      Bucket     : constant Level_Bucket_Type := Bucket_For (Rec.Level, Self.Options.Split_By_Level);
   begin
      if not Self.Session_Active or else Length (Self.Log_Dir) = 0 then
         return;
      end if;

      if Self.Options.Rotate_Daily and then Rec_Date /= Self.Active_Date then
         Close_All_Slots (Self, Rec.Timestamp);
         Self.Active_Date  := Rec_Date;
         Self.Session_Tag  := Build_Session_Tag (Rec_Stamp);
         Self.Primary_Path := Null_Unbounded_String;
         Run_Retention (Self, To_String (Self.Log_Dir), Rec.Timestamp);
      end if;

      if Self.Options.Formats (Format_Plain) then
         Write_To_Format (Self, Format_Plain, Bucket, Rec.Timestamp, Self.Plain_Fmt.Format (Rec));
      end if;

      if Self.Options.Formats (Format_Json) then
         Write_To_Format (Self, Format_Json, Bucket, Rec.Timestamp, Self.Json_Fmt.Format (Rec));
      end if;

      if Self.Options.Formats (Format_Logfmt) then
         Write_To_Format (Self, Format_Logfmt, Bucket, Rec.Timestamp, Self.Logfmt_Fmt.Format (Rec));
      end if;
   end Write;

   overriding procedure Flush (Self : in out File_Sink) is
   begin
      for Fmt in File_Format_Type loop
         for Bucket in Level_Bucket_Type loop
            if Self.Slots (Fmt, Bucket).Opened
              and then Ada.Text_IO.Is_Open (Self.Slots (Fmt, Bucket).File)
            then
               begin
                  Ada.Text_IO.Flush (File => Self.Slots (Fmt, Bucket).File);
               exception
                  when others =>
                     null;
               end;
            end if;
         end loop;
      end loop;
   end Flush;

   overriding procedure Close (Self : in out File_Sink) is
   begin
      Close_All_Slots (Self, Ada.Calendar.Clock);
      Self.Session_Active := False;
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
