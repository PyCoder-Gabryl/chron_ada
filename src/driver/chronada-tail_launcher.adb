--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja bezpiecznego otwierania chron-tail w osobnym
--                    oknie/zakladce terminala (tmux, macOS, Linux).
--  ============================================================================
--  PATH:             src/driver/chronada-tail_launcher.adb
--  CREATED:          2026-12-30
--  ============================================================================

with Ada.Characters.Handling;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with GNAT.OS_Lib;

package body ChronAda.Tail_Launcher is
   pragma SPARK_Mode (Off);

   use Ada.Strings.Unbounded;
   use type GNAT.OS_Lib.String_Access;

   protected State is
      procedure Save (Auto_Open : in Boolean; Terminal : in String);
      function Auto_Open return Boolean;
      function Terminal return String;
   private
      Enabled  : Boolean          := False;
      Term_Cmd : Unbounded_String := Null_Unbounded_String;
   end State;

   function Detect_Terminal (Explicit : in String) return String;
   function Locate_Tail_Exe return String;
   function Run_Cmd (Exe : in String; Args : in GNAT.OS_Lib.Argument_List) return Boolean;
   procedure Free_Args (Args : in out GNAT.OS_Lib.Argument_List);

   protected body State is

      procedure Save (Auto_Open : in Boolean; Terminal : in String) is
      begin
         Enabled  := Auto_Open;
         Term_Cmd := To_Unbounded_String (Terminal);
      end Save;

      function Auto_Open return Boolean is
      begin
         return Enabled;
      end Auto_Open;

      function Terminal return String is
      begin
         return To_String (Term_Cmd);
      end Terminal;

   end State;

   function Detect_Terminal (Explicit : in String) return String is
   begin
      if Explicit'Length > 0 then
         return Ada.Characters.Handling.To_Lower (Explicit);
      end if;

      if Ada.Environment_Variables.Exists ("TMUX") then
         return "tmux";
      end if;

      if Ada.Environment_Variables.Exists ("KITTY_WINDOW_ID") then
         return "kitty";
      end if;

      if Ada.Environment_Variables.Exists ("WEZTERM_PANE") then
         return "wezterm";
      end if;

      if Ada.Environment_Variables.Exists ("TERM_PROGRAM") then
         declare
            TP : constant String :=
              Ada.Characters.Handling.To_Lower (Ada.Environment_Variables.Value ("TERM_PROGRAM"));
         begin
            if TP = "iterm.app" then
               return "iterm2";
            elsif TP = "apple_terminal" then
               return "terminal";
            end if;
         end;
      end if;

      if GNAT.OS_Lib.Locate_Exec_On_Path ("gnome-terminal") /= null then
         return "gnome-terminal";
      end if;

      if GNAT.OS_Lib.Locate_Exec_On_Path ("osascript") /= null then
         return "terminal";
      end if;

      return "";
   end Detect_Terminal;

   function Locate_Tail_Exe return String is
      Found : GNAT.OS_Lib.String_Access := GNAT.OS_Lib.Locate_Exec_On_Path ("chron-tail");
   begin
      if Found /= null then
         declare
            Result : constant String := Found.all;
         begin
            GNAT.OS_Lib.Free (Found);
            return Result;
         end;
      end if;

      if Ada.Directories.Exists ("tools/bin/chron-tail") then
         return Ada.Directories.Full_Name ("tools/bin/chron-tail");
      end if;

      return "chron-tail";
   end Locate_Tail_Exe;

   procedure Free_Args (Args : in out GNAT.OS_Lib.Argument_List) is
   begin
      for Idx in Args'Range loop
         GNAT.OS_Lib.Free (Args (Idx));
      end loop;
   end Free_Args;

   function Run_Cmd (Exe : in String; Args : in GNAT.OS_Lib.Argument_List) return Boolean is
      use type GNAT.OS_Lib.Process_Id;
      Exe_Path : GNAT.OS_Lib.String_Access := GNAT.OS_Lib.Locate_Exec_On_Path (Exe);
      Pid      : GNAT.OS_Lib.Process_Id;
   begin
      if Exe_Path = null then
         return False;
      end if;

      declare
         Resolved : constant String := Exe_Path.all;
      begin
         GNAT.OS_Lib.Free (Exe_Path);
         Pid := GNAT.OS_Lib.Non_Blocking_Spawn (Program_Name => Resolved, Args => Args);
         return Pid /= GNAT.OS_Lib.Invalid_Pid;
      end;
   exception
      when others =>
         return False;
   end Run_Cmd;

   procedure Set_Config
     (Auto_Open : in Boolean;
      Terminal  : in String) is
   begin
      State.Save (Auto_Open, Terminal);
   end Set_Config;

   function Get_Auto_Open return Boolean is
   begin
      return State.Auto_Open;
   end Get_Auto_Open;

   function Get_Terminal return String is
   begin
      return State.Terminal;
   end Get_Terminal;

   procedure Spawn_Tail
     (Log_File   : in  String;
      Terminal   : in  String := "";
      Extra_Args : in  String := "";
      Ok         : out Boolean)
   is
      Tail_Exe : constant String := Locate_Tail_Exe;
      Term     : constant String := Detect_Terminal (Terminal);
      Cmd_Line : constant String :=
        Tail_Exe & " --follow " & Log_File
        & (if Extra_Args'Length > 0 then " " & Extra_Args else "");
   begin
      Ok := False;

      if Term = "tmux" then
         declare
            Args : GNAT.OS_Lib.Argument_List :=
              [new String'("split-window"), new String'("-h"), new String'(Cmd_Line)];
         begin
            Ok := Run_Cmd ("tmux", Args);
            Free_Args (Args);
         end;
      elsif Term = "kitty" then
         declare
            Args : GNAT.OS_Lib.Argument_List :=
              [new String'("@"), new String'("launch"), new String'("--type=tab"),
               new String'("sh"), new String'("-c"), new String'(Cmd_Line)];
         begin
            Ok := Run_Cmd ("kitty", Args);
            Free_Args (Args);
         end;
      elsif Term = "wezterm" then
         declare
            Args : GNAT.OS_Lib.Argument_List :=
              [new String'("cli"), new String'("spawn"), new String'("--"),
               new String'("sh"), new String'("-c"), new String'(Cmd_Line)];
         begin
            Ok := Run_Cmd ("wezterm", Args);
            Free_Args (Args);
         end;
      elsif Term = "gnome-terminal" then
         declare
            Args : GNAT.OS_Lib.Argument_List :=
              [new String'("--"), new String'("sh"), new String'("-c"), new String'(Cmd_Line)];
         begin
            Ok := Run_Cmd ("gnome-terminal", Args);
            Free_Args (Args);
         end;
      elsif Term = "iterm2" then
         declare
            Script : constant String :=
              "tell application ""iTerm2"" to tell current window to "
              & "create tab with default profile command """ & Cmd_Line & """";
            Args   : GNAT.OS_Lib.Argument_List :=
              [new String'("-e"), new String'(Script)];
         begin
            Ok := Run_Cmd ("osascript", Args);
            Free_Args (Args);
         end;
      elsif Term = "terminal" then
         declare
            Script : constant String :=
              "tell application ""Terminal"" to do script """ & Cmd_Line & """";
            Args   : GNAT.OS_Lib.Argument_List :=
              [new String'("-e"), new String'(Script)];
         begin
            Ok := Run_Cmd ("osascript", Args);
            Free_Args (Args);
         end;
      end if;

      if not Ok then
         Ada.Text_IO.Put_Line
           (File => Ada.Text_IO.Standard_Error,
            Item => "[ChronAda] Info: run in another terminal: " & Cmd_Line);
      end if;
   exception
      when others =>
         Ok := False;
   end Spawn_Tail;

end ChronAda.Tail_Launcher;
