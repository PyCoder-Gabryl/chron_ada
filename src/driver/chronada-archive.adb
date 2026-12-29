--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja weryfikowanej kompresji .tgz (tar -czf
--                    + tar -tzf) oraz leniwego zadania tła.
--  ============================================================================
--  PATH:             src/driver/chronada-archive.adb
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Directories;
with ChronAda.Formatters;
with GNAT.OS_Lib;

package body ChronAda.Archive is
   pragma SPARK_Mode (Off);

   use type Ada.Calendar.Time;
   use type Ada.Directories.File_Kind;
   use type Ada.Directories.File_Size;
   use type GNAT.OS_Lib.String_Access;

   --  Deklaracje zapowiadające procedur pomocniczych wymagane przez -gnatys.
   function Is_Digits (Text : in String; Expected_Len : in Positive) return Boolean;
   function Parse_Folder_Date
     (Year_Str  : in  String;
      Month_Str : in  String;
      Day_Str   : in  String;
      Result    : out Ada.Calendar.Time) return Boolean;
   function Run_Tar
     (Tar_Exe : in String;
      Args    : in GNAT.OS_Lib.Argument_List) return Boolean;
   procedure Free_Args (Args : in out GNAT.OS_Lib.Argument_List);
   function Compress_One_Day
     (Tar_Exe    : in String;
      Month_Dir  : in String;
      Day_Str    : in String;
      Backup_Dir : in String;
      Date_Label : in String) return Boolean;

   task type Archive_Worker_Type
     (Dir_Len : Positive;
      Older   : Natural) is
      entry Start (Log_Dir : in String);
   end Archive_Worker_Type;

   type Archive_Worker_Access is access Archive_Worker_Type;

   --  =========================================================================
   --  POMOCNICZE
   --  =========================================================================

   function Is_Digits (Text : in String; Expected_Len : in Positive) return Boolean is
   begin
      if Text'Length /= Expected_Len then
         return False;
      end if;
      for Ch of Text loop
         if Ch not in '0' .. '9' then
            return False;
         end if;
      end loop;
      return True;
   end Is_Digits;

   function Parse_Folder_Date
     (Year_Str  : in  String;
      Month_Str : in  String;
      Day_Str   : in  String;
      Result    : out Ada.Calendar.Time) return Boolean
   is
      Y : Ada.Calendar.Year_Number;
      M : Ada.Calendar.Month_Number;
      D : Ada.Calendar.Day_Number;
   begin
      Result := Ada.Calendar.Time_Of (2000, 1, 1, 0.0);
      if not Is_Digits (Year_Str, 4)
        or else not Is_Digits (Month_Str, 2)
        or else not Is_Digits (Day_Str, 2)
      then
         return False;
      end if;

      Y      := Ada.Calendar.Year_Number'Value (Year_Str);
      M      := Ada.Calendar.Month_Number'Value (Month_Str);
      D      := Ada.Calendar.Day_Number'Value (Day_Str);
      Result := Ada.Calendar.Time_Of (Y, M, D, 0.0);
      return True;
   exception
      when others =>
         return False;
   end Parse_Folder_Date;

   procedure Free_Args (Args : in out GNAT.OS_Lib.Argument_List) is
   begin
      for Idx in Args'Range loop
         GNAT.OS_Lib.Free (Args (Idx));
      end loop;
   end Free_Args;

   function Run_Tar
     (Tar_Exe : in String;
      Args    : in GNAT.OS_Lib.Argument_List) return Boolean
   is
      Success     : Boolean := False;
      Return_Code : Integer := 1;
   begin
      if Ada.Directories.Exists ("/dev/null") then
         GNAT.OS_Lib.Spawn
           (Program_Name => Tar_Exe,
            Args         => Args,
            Output_File  => "/dev/null",
            Success      => Success,
            Return_Code  => Return_Code,
            Err_To_Out   => True);
         return Success and then Return_Code = 0;
      else
         return GNAT.OS_Lib.Spawn (Tar_Exe, Args) = 0;
      end if;
   end Run_Tar;

   function Compress_One_Day
     (Tar_Exe    : in String;
      Month_Dir  : in String;
      Day_Str    : in String;
      Backup_Dir : in String;
      Date_Label : in String) return Boolean
   is
      Day_Dir  : constant String := Ada.Directories.Compose (Month_Dir, Day_Str);
      Tgz_Path : constant String := Ada.Directories.Compose (Backup_Dir, Date_Label & ".tgz");
      Pack_Ok  : Boolean         := False;
      Test_Ok  : Boolean         := False;
   begin
      Ada.Directories.Create_Path (Backup_Dir);

      declare
         Pack_Args : GNAT.OS_Lib.Argument_List :=
           [new String'("-czf"),
            new String'(Tgz_Path),
            new String'("-C"),
            new String'(Month_Dir),
            new String'(Day_Str)];
      begin
         Pack_Ok := Run_Tar (Tar_Exe, Pack_Args);
         Free_Args (Pack_Args);
      end;

      if not Pack_Ok
        or else not Ada.Directories.Exists (Tgz_Path)
        or else Ada.Directories.Size (Tgz_Path) = 0
      then
         return False;
      end if;

      --  Weryfikacja integralności archiwum przed usunięciem oryginału.
      declare
         Verify_Args : GNAT.OS_Lib.Argument_List :=
           [new String'("-tzf"),
            new String'(Tgz_Path)];
      begin
         Test_Ok := Run_Tar (Tar_Exe, Verify_Args);
         Free_Args (Verify_Args);
      end;

      if not Test_Ok then
         return False;
      end if;

      Ada.Directories.Delete_Tree (Day_Dir);
      return True;
   exception
      when others =>
         return False;
   end Compress_One_Day;

   task body Archive_Worker_Type is
      Target : String (1 .. Dir_Len);
      Count  : Natural := 0;
      Ok     : Boolean := False;
   begin
      accept Start (Log_Dir : in String) do
         Target := Log_Dir;
      end Start;
      ChronAda.Archive.Compress_Archive (Target, Older, Count, Ok);
      pragma Unreferenced (Count, Ok);
   exception
      when others =>
         null;
   end Archive_Worker_Type;

   --  =========================================================================
   --  PUBLICZNE API
   --  =========================================================================

   procedure Compress_Archive
     (Log_Dir         : in  String;
      Older_Than_Days : in  Natural           := 0;
      Archived_Count  : out Natural;
      Ok              : out Boolean;
      Today           : in  Ada.Calendar.Time := Ada.Calendar.Clock)
   is
      Arch_Root  : constant String := Ada.Directories.Compose (Log_Dir, "archive");
      Backup_Dir : constant String := Ada.Directories.Compose (Log_Dir, "backup");
      Today_Text : constant String :=
        ChronAda.Formatters.Format_Timestamp (Today, Include_Fraction => False);
      Today_Date : constant String := Today_Text (Today_Text'First .. Today_Text'First + 9);
      Min_Age    : constant Duration := Duration (Older_Than_Days) * 86_400.0;
      Tar_Path   : GNAT.OS_Lib.String_Access;
      Y_Search   : Ada.Directories.Search_Type;
      Y_Item     : Ada.Directories.Directory_Entry_Type;
   begin
      Archived_Count := 0;
      Ok             := True;

      if Log_Dir'Length = 0 or else not Ada.Directories.Exists (Arch_Root) then
         return;
      end if;

      Tar_Path := GNAT.OS_Lib.Locate_Exec_On_Path ("tar");
      if Tar_Path = null then
         Ok := False;
         return;
      end if;

      declare
         Tar_Exe : constant String := Tar_Path.all;
      begin
         GNAT.OS_Lib.Free (Tar_Path);

         Ada.Directories.Start_Search (Y_Search, Arch_Root, "*");
         while Ada.Directories.More_Entries (Y_Search) loop
            Ada.Directories.Get_Next_Entry (Y_Search, Y_Item);
            declare
               Year_Str : constant String := Ada.Directories.Simple_Name (Y_Item);
               Year_Dir : constant String := Ada.Directories.Full_Name (Y_Item);
            begin
               if Is_Digits (Year_Str, 4)
                 and then Ada.Directories.Kind (Y_Item) = Ada.Directories.Directory
               then
                  declare
                     M_Search : Ada.Directories.Search_Type;
                     M_Item   : Ada.Directories.Directory_Entry_Type;
                  begin
                     Ada.Directories.Start_Search (M_Search, Year_Dir, "*");
                     while Ada.Directories.More_Entries (M_Search) loop
                        Ada.Directories.Get_Next_Entry (M_Search, M_Item);
                        declare
                           Month_Str : constant String := Ada.Directories.Simple_Name (M_Item);
                           Month_Dir : constant String := Ada.Directories.Full_Name (M_Item);
                        begin
                           if Is_Digits (Month_Str, 2)
                             and then Ada.Directories.Kind (M_Item) = Ada.Directories.Directory
                           then
                              declare
                                 D_Search : Ada.Directories.Search_Type;
                                 D_Item   : Ada.Directories.Directory_Entry_Type;
                              begin
                                 Ada.Directories.Start_Search (D_Search, Month_Dir, "*");
                                 while Ada.Directories.More_Entries (D_Search) loop
                                    Ada.Directories.Get_Next_Entry (D_Search, D_Item);
                                    declare
                                       Day_Str    : constant String := Ada.Directories.Simple_Name (D_Item);
                                       Date_Label : constant String :=
                                         Year_Str & "-" & Month_Str & "-" & Day_Str;
                                       Folder_Dt  : Ada.Calendar.Time;
                                    begin
                                       if Ada.Directories.Kind (D_Item) = Ada.Directories.Directory
                                         and then Date_Label < Today_Date
                                         and then Parse_Folder_Date (Year_Str, Month_Str, Day_Str, Folder_Dt)
                                         and then Today - Folder_Dt >= Min_Age
                                       then
                                          if Compress_One_Day (Tar_Exe, Month_Dir, Day_Str, Backup_Dir, Date_Label) then
                                             Archived_Count := Archived_Count + 1;
                                          else
                                             Ok := False;
                                          end if;
                                       end if;
                                    end;
                                 end loop;
                                 Ada.Directories.End_Search (D_Search);
                              end;
                           end if;
                        end;
                     end loop;
                     Ada.Directories.End_Search (M_Search);
                  end;
               end if;
            end;
         end loop;
         Ada.Directories.End_Search (Y_Search);
      end;
   exception
      when others =>
         Ok := False;
   end Compress_Archive;

   procedure Compress_Archive_Async
     (Log_Dir         : in String;
      Older_Than_Days : in Natural := 0)
   is
      Worker : Archive_Worker_Access;
   begin
      if Log_Dir'Length = 0 then
         return;
      end if;
      Worker := new Archive_Worker_Type (Dir_Len => Log_Dir'Length, Older => Older_Than_Days);
      Worker.Start (Log_Dir);
   end Compress_Archive_Async;

end ChronAda.Archive;
