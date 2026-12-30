--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Kolorowa przegladarka i filtr plikow .jsonl na zywo.
--                    Obsluguje --follow (z wykrywaniem rotacji), --level,
--                    --logger, --req, --grep, --no-color, --spawn, --terminal.
--  ============================================================================
--  PATH:             tools/chron_tail.adb
--  CREATED:          2026-12-30
--  ============================================================================

with Ada.Characters.Handling;
with Ada.Characters.Latin_1;
with Ada.Command_Line;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with ChronAda;
with ChronAda.Config;
with ChronAda.Tail_Launcher;
with GNAT.OS_Lib;
with Interfaces.C;

procedure Chron_Tail is
   use Ada.Strings.Unbounded;
   use type ChronAda.Level_Type;
   use type GNAT.OS_Lib.File_Descriptor;
   use type Interfaces.C.int;

   package Latin_1 renames Ada.Characters.Latin_1;

   function C_Isatty (Fd : in Interfaces.C.int) return Interfaces.C.int
     with Import, Convention => C, External_Name => "isatty";

   function Unescape_Json (Raw : in String) return String;
   function Extract_Json_String (Line : in String; Key : in String) return String;
   function Color_For (Level_Name : in String; Use_Colors : in Boolean) return String;
   function Reset_Code (Use_Colors : in Boolean) return String;
   function Matches_Filters (Line : in String) return Boolean;
   procedure Print_Json_Line (Line : in String; Use_Colors : in Boolean);
   procedure Print_Usage;

   File_Path   : Unbounded_String;
   Follow      : Boolean := False;
   Spawn_Mode  : Boolean := False;
   Term_Name   : Unbounded_String;
   Min_Level   : ChronAda.Level_Type := 0;
   Filter_Log  : Unbounded_String;
   Filter_Req  : Unbounded_String;
   Filter_Grep : Unbounded_String;
   No_Color    : Boolean := False;

   function Unescape_Json (Raw : in String) return String is
      Out_Buf : Unbounded_String;
      Idx     : Positive := Raw'First;
   begin
      while Idx <= Raw'Last loop
         if Raw (Idx) = '\' and then Idx < Raw'Last then
            Idx := Idx + 1;
            case Raw (Idx) is
               when '"'  => Append (Out_Buf, '"');
               when '\'  => Append (Out_Buf, '\');
               when 'n'  => Append (Out_Buf, Latin_1.LF);
               when 'r'  => Append (Out_Buf, Latin_1.CR);
               when 't'  => Append (Out_Buf, Latin_1.HT);
               when 'b'  => Append (Out_Buf, Latin_1.BS);
               when 'f'  => Append (Out_Buf, Latin_1.FF);
               when others => Append (Out_Buf, Raw (Idx));
            end case;
         else
            Append (Out_Buf, Raw (Idx));
         end if;
         Idx := Idx + 1;
      end loop;
      return To_String (Out_Buf);
   end Unescape_Json;

   function Extract_Json_String (Line : in String; Key : in String) return String is
      Needle : constant String  := """" & Key & """:""";
      Pos    : constant Natural := Ada.Strings.Fixed.Index (Line, Needle);
      Idx    : Positive;
      Start  : Positive;
   begin
      if Pos = 0 then
         return "";
      end if;
      Start := Pos + Needle'Length;
      Idx   := Start;
      while Idx <= Line'Last loop
         if Line (Idx) = '\' and then Idx < Line'Last then
            Idx := Idx + 2;
         elsif Line (Idx) = '"' then
            if Idx = Start then
               return "";
            end if;
            return Unescape_Json (Line (Start .. Idx - 1));
         else
            Idx := Idx + 1;
         end if;
      end loop;
      return "";
   end Extract_Json_String;

   function Color_For (Level_Name : in String; Use_Colors : in Boolean) return String is
      Up : constant String := Ada.Characters.Handling.To_Upper (Level_Name);
   begin
      if not Use_Colors then
         return "";
      elsif Up = "TRACE" then
         return Latin_1.ESC & "[90m";
      elsif Up = "DEBUG" then
         return Latin_1.ESC & "[36m";
      elsif Up = "INFO" then
         return Latin_1.ESC & "[32m";
      elsif Up = "WARN" then
         return Latin_1.ESC & "[33m";
      elsif Up = "ERROR" then
         return Latin_1.ESC & "[31m";
      elsif Up = "CRITICAL" or else Up = "FATAL" then
         return Latin_1.ESC & "[1;31m";
      else
         return Latin_1.ESC & "[35m";
      end if;
   end Color_For;

   function Reset_Code (Use_Colors : in Boolean) return String is
   begin
      return (if Use_Colors then Latin_1.ESC & "[0m" else "");
   end Reset_Code;

   function Matches_Filters (Line : in String) return Boolean is
      Lv_Str : constant String := Extract_Json_String (Line, "level");
      Logger : constant String := Extract_Json_String (Line, "logger");
      Req    : constant String := Extract_Json_String (Line, "request_id");
      Ok     : Boolean := False;
      Lv     : ChronAda.Level_Type := 0;
   begin
      if Line'Length = 0 then
         return False;
      end if;

      if Min_Level > 0 and then Lv_Str'Length > 0 then
         Lv := ChronAda.Config.Parse_Level (Lv_Str, Ok);
         if Ok and then Lv < Min_Level then
            return False;
         end if;
      end if;

      if Length (Filter_Log) > 0 then
         if Ada.Strings.Fixed.Index
              (Ada.Characters.Handling.To_Lower (Logger),
               Ada.Characters.Handling.To_Lower (To_String (Filter_Log))) = 0
         then
            return False;
         end if;
      end if;

      if Length (Filter_Req) > 0 and then Req /= To_String (Filter_Req) then
         return False;
      end if;

      if Length (Filter_Grep) > 0
        and then Ada.Strings.Fixed.Index (Line, To_String (Filter_Grep)) = 0
      then
         return False;
      end if;

      return True;
   end Matches_Filters;

   procedure Print_Json_Line (Line : in String; Use_Colors : in Boolean) is
      Ts     : constant String := Extract_Json_String (Line, "ts");
      Lv     : constant String := Extract_Json_String (Line, "level");
      Ev     : constant String := Extract_Json_String (Line, "event");
      Logger : constant String := Extract_Json_String (Line, "logger");
      Msg    : constant String := Extract_Json_String (Line, "msg");
      Exc    : constant String := Extract_Json_String (Line, "exc_info");
      Dim    : constant String := (if Use_Colors then Latin_1.ESC & "[90m" else "");
      Blue   : constant String := (if Use_Colors then Latin_1.ESC & "[34m" else "");
      Rst    : constant String := Reset_Code (Use_Colors);
   begin
      if Ev'Length > 0 and then Lv'Length = 0 then
         Ada.Text_IO.Put_Line (Dim & Ts & " [SESSION] " & Ev & Rst);
         return;
      end if;

      if Lv'Length = 0 and then Msg'Length = 0 then
         Ada.Text_IO.Put_Line (Line);
         return;
      end if;

      Ada.Text_IO.Put (Dim & Ts & Rst & " ");
      Ada.Text_IO.Put (Color_For (Lv, Use_Colors) & "[" & Lv & "]" & Rst);
      if Logger'Length > 0 then
         Ada.Text_IO.Put (" " & Blue & "[" & Logger & "]" & Rst);
      end if;
      Ada.Text_IO.Put_Line (" " & Msg);

      if Exc'Length > 0 then
         Ada.Text_IO.Put_Line (Dim & "    exc_info:" & Rst);
         declare
            Start : Positive := Exc'First;
            LF_P  : Natural  := 0;
         begin
            while Start <= Exc'Last loop
               LF_P := Ada.Strings.Fixed.Index (Exc (Start .. Exc'Last), [1 => Latin_1.LF]);
               if LF_P = 0 then
                  Ada.Text_IO.Put_Line ("      " & Exc (Start .. Exc'Last));
                  exit;
               else
                  Ada.Text_IO.Put_Line ("      " & Exc (Start .. LF_P - 1));
                  Start := LF_P + 1;
               end if;
            end loop;
         end;
      end if;
   end Print_Json_Line;

   procedure Print_Usage is
   begin
      Ada.Text_IO.Put_Line
        ("Usage: chron-tail <file.jsonl> [--follow|-f] [--level LVL] "
         & "[--logger NAME] [--req ID] [--grep TEXT] [--no-color] "
         & "[--spawn] [--terminal TERM]");
   end Print_Usage;

   Arg_Idx    : Positive := 1;
   Use_Colors : Boolean  := False;
begin
   while Arg_Idx <= Ada.Command_Line.Argument_Count loop
      declare
         Arg : constant String := Ada.Command_Line.Argument (Arg_Idx);
      begin
         if Arg = "--help" or else Arg = "-h" then
            Print_Usage;
            return;
         elsif Arg = "--follow" or else Arg = "-f" then
            Follow := True;
         elsif Arg = "--no-color" then
            No_Color := True;
         elsif Arg = "--spawn" then
            Spawn_Mode := True;
         elsif Arg = "--terminal" and then Arg_Idx < Ada.Command_Line.Argument_Count then
            Arg_Idx   := Arg_Idx + 1;
            Term_Name := To_Unbounded_String (Ada.Command_Line.Argument (Arg_Idx));
         elsif Arg = "--level" and then Arg_Idx < Ada.Command_Line.Argument_Count then
            Arg_Idx := Arg_Idx + 1;
            declare
               Ok : Boolean := False;
               Lv : constant ChronAda.Level_Type :=
                 ChronAda.Config.Parse_Level (Ada.Command_Line.Argument (Arg_Idx), Ok);
            begin
               if Ok then
                  Min_Level := Lv;
               end if;
            end;
         elsif Arg = "--logger" and then Arg_Idx < Ada.Command_Line.Argument_Count then
            Arg_Idx    := Arg_Idx + 1;
            Filter_Log := To_Unbounded_String (Ada.Command_Line.Argument (Arg_Idx));
         elsif Arg = "--req" and then Arg_Idx < Ada.Command_Line.Argument_Count then
            Arg_Idx    := Arg_Idx + 1;
            Filter_Req := To_Unbounded_String (Ada.Command_Line.Argument (Arg_Idx));
         elsif Arg = "--grep" and then Arg_Idx < Ada.Command_Line.Argument_Count then
            Arg_Idx     := Arg_Idx + 1;
            Filter_Grep := To_Unbounded_String (Ada.Command_Line.Argument (Arg_Idx));
         elsif Length (File_Path) = 0 then
            File_Path := To_Unbounded_String (Arg);
         end if;
      end;
      Arg_Idx := Arg_Idx + 1;
   end loop;

   if Length (File_Path) = 0 then
      Print_Usage;
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;

   if Spawn_Mode then
      declare
         Extra : Unbounded_String;
         Ok    : Boolean := False;
      begin
         if Length (Filter_Log) > 0 then
            Append (Extra, " --logger " & To_String (Filter_Log));
         end if;
         if Length (Filter_Req) > 0 then
            Append (Extra, " --req " & To_String (Filter_Req));
         end if;
         if Length (Filter_Grep) > 0 then
            Append (Extra, " --grep " & To_String (Filter_Grep));
         end if;
         ChronAda.Tail_Launcher.Spawn_Tail
           (Log_File   => To_String (File_Path),
            Terminal   => To_String (Term_Name),
            Extra_Args => To_String (Extra),
            Ok         => Ok);
         pragma Unreferenced (Ok);
         return;
      end;
   end if;

   if not Ada.Directories.Exists (To_String (File_Path)) then
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Standard_Error, "chron-tail: file not found: " & To_String (File_Path));
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;

   Use_Colors := (not No_Color) and then (C_Isatty (1) /= 0);

   declare
      Path    : constant String := To_String (File_Path);
      Offset  : Long_Long_Integer := 0;
      Pending : Unbounded_String;
      Buf     : String (1 .. 4_096);
   begin
      loop
         if Ada.Directories.Exists (Path) then
            declare
               Cur_Size : constant Long_Long_Integer :=
                 Long_Long_Integer (Ada.Directories.Size (Path));
            begin
               if Cur_Size < Offset then
                  Offset  := 0;
                  Pending := Null_Unbounded_String;
               end if;

               if Cur_Size > Offset then
                  declare
                     Fd  : constant GNAT.OS_Lib.File_Descriptor :=
                       GNAT.OS_Lib.Open_Read (Path, GNAT.OS_Lib.Binary);
                     Got : Integer := 0;
                  begin
                     if Fd /= GNAT.OS_Lib.Invalid_FD then
                        GNAT.OS_Lib.Lseek (Fd, Long_Integer (Offset), GNAT.OS_Lib.Seek_Set);
                        loop
                           Got := GNAT.OS_Lib.Read (Fd, Buf'Address, Buf'Length);
                           exit when Got <= 0;
                           Offset := Offset + Long_Long_Integer (Got);
                           for Idx in 1 .. Got loop
                              if Buf (Idx) = Latin_1.LF then
                                 declare
                                    Line : constant String := To_String (Pending);
                                 begin
                                    Pending := Null_Unbounded_String;
                                    if Matches_Filters (Line) then
                                       Print_Json_Line (Line, Use_Colors);
                                    end if;
                                 end;
                              elsif Buf (Idx) /= Latin_1.CR then
                                 Append (Pending, Buf (Idx));
                              end if;
                           end loop;
                        end loop;
                        GNAT.OS_Lib.Close (Fd);
                     end if;
                  end;
               end if;
            end;
         end if;

         exit when not Follow;
         Ada.Text_IO.Flush (Ada.Text_IO.Standard_Output);
         delay 0.15;
      end loop;

      if Length (Pending) > 0 and then Matches_Filters (To_String (Pending)) then
         Print_Json_Line (To_String (Pending), Use_Colors);
      end if;
   end;
end Chron_Tail;
