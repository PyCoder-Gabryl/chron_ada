--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Lekkie narzedzie CLI dla skryptow bash/zsh/CI.
--                    Dopisuje pojedynczy wpis do <dir>/<prefix>.jsonl oraz
--                    <dir>/<prefix>.log (domyslny prefiks: "shell") bez
--                    zaklocania aktywnej sesji glownej aplikacji.
--  ============================================================================
--  PATH:             tools/chron_log.adb
--  CREATED:          2026-12-30
--  ============================================================================

with Ada.Calendar;
with Ada.Command_Line;
with Ada.Containers.Vectors;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with ChronAda;
with ChronAda.Config;
with ChronAda.Formatters;
with ChronAda.Records;
with ChronAda.Safety;

procedure Chron_Log is
   use Ada.Strings.Unbounded;

   package Field_Vec is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => ChronAda.Field_Type,
      "="          => ChronAda."=");

   procedure Append_Line (Path : in String; Line : in String);
   procedure Print_Usage;

   procedure Append_Line (Path : in String; Line : in String) is
      F : Ada.Text_IO.File_Type;
   begin
      if Ada.Directories.Exists (Path) then
         Ada.Text_IO.Open (F, Ada.Text_IO.Append_File, Path);
      else
         Ada.Text_IO.Create (F, Ada.Text_IO.Out_File, Path);
      end if;
      Ada.Text_IO.Put_Line (F, Line);
      Ada.Text_IO.Close (F);
   end Append_Line;

   procedure Print_Usage is
   begin
      Ada.Text_IO.Put_Line
        ("Usage: chron-log <level> [--logger NAME] [--prefix shell] [--dir logs] "
         & "[--console] ""message"" [key=val ...]");
   end Print_Usage;

   Level_Set   : Boolean := False;
   Level       : ChronAda.Level_Type := ChronAda.Level_Info;
   Logger_Name : Unbounded_String := To_Unbounded_String ("Shell");
   Prefix      : Unbounded_String := To_Unbounded_String ("shell");
   Log_Dir     : Unbounded_String := To_Unbounded_String ("logs");
   Echo_Con    : Boolean := False;
   Message     : Unbounded_String;
   Msg_Set     : Boolean := False;
   Extra       : Field_Vec.Vector;
   Idx         : Positive := 1;
begin
   while Idx <= Ada.Command_Line.Argument_Count loop
      declare
         Arg : constant String := Ada.Command_Line.Argument (Idx);
      begin
         if Arg = "--help" or else Arg = "-h" then
            Print_Usage;
            return;
         elsif Arg = "--logger" and then Idx < Ada.Command_Line.Argument_Count then
            Idx := Idx + 1;
            Logger_Name := To_Unbounded_String (Ada.Command_Line.Argument (Idx));
         elsif Arg = "--prefix" and then Idx < Ada.Command_Line.Argument_Count then
            Idx := Idx + 1;
            Prefix := To_Unbounded_String (Ada.Command_Line.Argument (Idx));
         elsif Arg = "--dir" and then Idx < Ada.Command_Line.Argument_Count then
            Idx := Idx + 1;
            Log_Dir := To_Unbounded_String (Ada.Command_Line.Argument (Idx));
         elsif Arg = "--console" then
            Echo_Con := True;
         elsif not Level_Set then
            declare
               Ok : Boolean := False;
            begin
               Level := ChronAda.Config.Parse_Level (Arg, Ok);
               if not Ok then
                  Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "chron-log: invalid level: " & Arg);
                  Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
                  return;
               end if;
               Level_Set := True;
            end;
         elsif not Msg_Set then
            Message := To_Unbounded_String (Arg);
            Msg_Set := True;
         else
            declare
               Eq : constant Natural := Ada.Strings.Fixed.Index (Arg, "=");
            begin
               if Eq > Arg'First and then Eq < Arg'Last then
                  Extra.Append
                    (ChronAda.KV (Arg (Arg'First .. Eq - 1), Arg (Eq + 1 .. Arg'Last)));
               end if;
            end;
         end if;
      end;
      Idx := Idx + 1;
   end loop;

   if not Level_Set or else not Msg_Set then
      Print_Usage;
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;

   declare
      Fields : ChronAda.Field_Array (1 .. Natural (Extra.Length));
      Pos    : Positive := 1;
   begin
      for F of Extra loop
         Fields (Pos) := F;
         Pos := Pos + 1;
      end loop;

      declare
         Safe_Fields : constant ChronAda.Field_Array := ChronAda.Safety.Sanitize_Fields (Fields);
         Safe_Msg    : constant String :=
           ChronAda.Safety.Truncate_UTF8_Safe
             (To_String (Message), ChronAda.Safety.Get_Max_Message_Length);
         Rec         : constant ChronAda.Records.Log_Record :=
           ChronAda.Records.Make_Record
             (Timestamp   => Ada.Calendar.Clock,
              Level       => Level,
              Message     => Safe_Msg,
              Fields      => Safe_Fields,
              Logger_Name => To_String (Logger_Name));
         Plain_Fmt   : ChronAda.Formatters.Plain_Formatter;
         Json_Fmt    : ChronAda.Formatters.Json_Formatter;
         Plain_Line  : constant String := Plain_Fmt.Format (Rec);
         Json_Line   : constant String := Json_Fmt.Format (Rec);
         Dir         : constant String := To_String (Log_Dir);
         Pfx         : constant String := To_String (Prefix);
      begin
         if Dir'Length > 0 then
            Ada.Directories.Create_Path (Dir);
            Append_Line (Ada.Directories.Compose (Dir, Pfx & ".log"), Plain_Line);
            Append_Line (Ada.Directories.Compose (Dir, Pfx & ".jsonl"), Json_Line);
         end if;

         if Echo_Con then
            Ada.Text_IO.Put_Line (Plain_Line);
         end if;
      end;
   end;
end Chron_Log;
