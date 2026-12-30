--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja weryfikowanej kompresji .tgz / .tar.zst
--                    (z bezpiecznym fallbackiem gdy brak zstd), zadania tla
--                    oraz twardego limitu miejsca na dysku (Disk Quota).
--  ============================================================================
--  PATH:             src/driver/chronada-archive.adb
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Containers.Vectors;
with Ada.Directories;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with ChronAda.Formatters;
with GNAT.OS_Lib;

package body ChronAda.Archive is
   pragma SPARK_Mode (Off);

   use Ada.Strings.Unbounded;
   use type Ada.Calendar.Time;
   use type Ada.Directories.File_Kind;
   use type Ada.Directories.File_Size;
   use type GNAT.OS_Lib.String_Access;

   type Quota_Item is record
      Path  : Unbounded_String;
      Mtime : Ada.Calendar.Time := Ada.Calendar.Time_Of (2000, 1, 1, 0.0);
      Size  : Long_Long_Integer := 0;
   end record;

   package Quota_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Quota_Item);

   protected Settings is
      procedure Set_Fmt (Fmt : in Archive_Format_Type);
      function Get_Fmt return Archive_Format_Type;
      procedure Set_Mb (Mb : in Natural);
      function Get_Mb return Natural;
   private
      Default_Fmt : Archive_Format_Type := Archive_Tgz;
      Max_Disk_Mb : Natural             := 0;
   end Settings;

   --  Deklaracje zapowiadające procedur pomocniczych wymagane przez -gnatys.
   function Is_Digits (Text : in String; Expected_Len : in Positive) return Boolean;
   function Parse_Folder_Date
     (Year_Str  : in  String;
      Month_Str : in  String;
      Day_Str   : in  String;
      Result    : out Ada.Calendar.Time) return Boolean;
   function Run_Tool
     (Exe  : in String;
      Args : in GNAT.OS_Lib.Argument_List) return Boolean;
   procedure Free_Args (Args : in out GNAT.OS_Lib.Argument_List);
   function Compress_One_Day
     (Tar_Exe    : in String;
      Zstd_Exe   : in String;
      Use_Zst    : in Boolean;
      Month_Dir  : in String;
      Day_Str    : in String;
      Backup_Dir : in String;
      Date_Label : in String) return Boolean;
   procedure Collect_Files
     (Dir   : in     String;
      Items : in out Quota_Vectors.Vector);

   task type Archive_Worker_Type
     (Dir_Len : Positive;
      Older   : Natural;
      Fmt     : Archive_Format_Type) is
      entry Start (Log_Dir : in String);
   end Archive_Worker_Type;

   type Archive_Worker_Access is access Archive_Worker_Type;

   protected body Settings is

      procedure Set_Fmt (Fmt : in Archive_Format_Type) is
      begin
         Default_Fmt := Fmt;
      end Set_Fmt;

      function Get_Fmt return Archive_Format_Type is
      begin
         return Default_Fmt;
      end Get_Fmt;

      procedure Set_Mb (Mb : in Natural) is
      begin
         Max_Disk_Mb := Mb;
      end Set_Mb;

      function Get_Mb return Natural is
      begin
         return Max_Disk_Mb;
      end Get_Mb;

   end Settings;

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

   function Run_Tool
     (Exe  : in String;
      Args : in GNAT.OS_Lib.Argument_List) return Boolean
   is
      Success     : Boolean := False;
      Return_Code : Integer := 1;
   begin
      if Ada.Directories.Exists ("/dev/null") then
         GNAT.OS_Lib.Spawn
           (Program_Name => Exe,
            Args         => Args,
            Output_File  => "/dev/null",
            Success      => Success,
            Return_Code  => Return_Code,
            Err_To_Out   => True);
         return Success and then Return_Code = 0;
      else
         return GNAT.OS_Lib.Spawn (Exe, Args) = 0;
      end if;
   end Run_Tool;

   function Compress_One_Day
     (Tar_Exe    : in String;
      Zstd_Exe   : in String;
      Use_Zst    : in Boolean;
      Month_Dir  : in String;
      Day_Str    : in String;
      Backup_Dir : in String;
      Date_Label : in String) return Boolean
   is
      Day_Dir : constant String := Ada.Directories.Compose (Month_Dir, Day_Str);
      Pack_Ok : Boolean         := False;
      Test_Ok : Boolean         := False;
   begin
      Ada.Directories.Create_Path (Backup_Dir);

      if Use_Zst then
         declare
            Tar_Tmp  : constant String := Ada.Directories.Compose (Backup_Dir, Date_Label & ".tar");
            Zst_Path : constant String := Ada.Directories.Compose (Backup_Dir, Date_Label & ".tar.zst");
            Zst_Ok   : Boolean         := False;
         begin
            declare
               Tar_Args : GNAT.OS_Lib.Argument_List :=
                 [new String'("-cf"),
                  new String'(Tar_Tmp),
                  new String'("-C"),
                  new String'(Month_Dir),
                  new String'(Day_Str)];
            begin
               Pack_Ok := Run_Tool (Tar_Exe, Tar_Args);
               Free_Args (Tar_Args);
            end;

            if not Pack_Ok or else not Ada.Directories.Exists (Tar_Tmp) then
               return False;
            end if;

            declare
               Zstd_Args : GNAT.OS_Lib.Argument_List :=
                 [new String'("-q"),
                  new String'("-f"),
                  new String'("--rm"),
                  new String'(Tar_Tmp),
                  new String'("-o"),
                  new String'(Zst_Path)];
            begin
               Zst_Ok := Run_Tool (Zstd_Exe, Zstd_Args);
               Free_Args (Zstd_Args);
            end;

            if not Zst_Ok
              or else not Ada.Directories.Exists (Zst_Path)
              or else Ada.Directories.Size (Zst_Path) = 0
            then
               return False;
            end if;

            declare
               Verify_Args : GNAT.OS_Lib.Argument_List :=
                 [new String'("-t"),
                  new String'(Zst_Path)];
            begin
               Test_Ok := Run_Tool (Zstd_Exe, Verify_Args);
               Free_Args (Verify_Args);
            end;

            if not Test_Ok then
               return False;
            end if;

            Ada.Directories.Delete_Tree (Day_Dir);
            return True;
         end;
      else
         declare
            Tgz_Path : constant String := Ada.Directories.Compose (Backup_Dir, Date_Label & ".tgz");
         begin
            declare
               Pack_Args : GNAT.OS_Lib.Argument_List :=
                 [new String'("-czf"),
                  new String'(Tgz_Path),
                  new String'("-C"),
                  new String'(Month_Dir),
                  new String'(Day_Str)];
            begin
               Pack_Ok := Run_Tool (Tar_Exe, Pack_Args);
               Free_Args (Pack_Args);
            end;

            if not Pack_Ok
              or else not Ada.Directories.Exists (Tgz_Path)
              or else Ada.Directories.Size (Tgz_Path) = 0
            then
               return False;
            end if;

            declare
               Verify_Args : GNAT.OS_Lib.Argument_List :=
                 [new String'("-tzf"),
                  new String'(Tgz_Path)];
            begin
               Test_Ok := Run_Tool (Tar_Exe, Verify_Args);
               Free_Args (Verify_Args);
            end;

            if not Test_Ok then
               return False;
            end if;

            Ada.Directories.Delete_Tree (Day_Dir);
            return True;
         end;
      end if;
   exception
      when others =>
         return False;
   end Compress_One_Day;

   procedure Collect_Files
     (Dir   : in     String;
      Items : in out Quota_Vectors.Vector)
   is
      Search : Ada.Directories.Search_Type;
      Item   : Ada.Directories.Directory_Entry_Type;
   begin
      if Dir'Length = 0 or else not Ada.Directories.Exists (Dir) then
         return;
      end if;

      Ada.Directories.Start_Search (Search, Dir, "*");
      while Ada.Directories.More_Entries (Search) loop
         Ada.Directories.Get_Next_Entry (Search, Item);
         declare
            Simple : constant String := Ada.Directories.Simple_Name (Item);
            Full   : constant String := Ada.Directories.Full_Name (Item);
         begin
            if Simple /= "." and then Simple /= ".." then
               if Ada.Directories.Kind (Item) = Ada.Directories.Directory then
                  Collect_Files (Full, Items);
               elsif Ada.Directories.Kind (Item) = Ada.Directories.Ordinary_File then
                  declare
                     Ext : constant String := Ada.Directories.Extension (Full);
                  begin
                     if Ext = "log"
                       or else Ext = "jsonl"
                       or else Ext = "logfmt"
                       or else Ext = "tgz"
                       or else Ext = "zst"
                     then
                        Items.Append
                          (Quota_Item'
                             (Path  => To_Unbounded_String (Full),
                              Mtime => Ada.Directories.Modification_Time (Item),
                              Size  => Long_Long_Integer (Ada.Directories.Size (Item))));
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
   end Collect_Files;

   task body Archive_Worker_Type is
      Target : String (1 .. Dir_Len);
      Count  : Natural := 0;
      Ok     : Boolean := False;
   begin
      accept Start (Log_Dir : in String) do
         Target := Log_Dir;
      end Start;
      ChronAda.Archive.Compress_Archive (Target, Older, Count, Ok, Format => Fmt);
      pragma Unreferenced (Count, Ok);
   exception
      when others =>
         null;
   end Archive_Worker_Type;

   --  =========================================================================
   --  PUBLICZNE API
   --  =========================================================================

   procedure Set_Default_Format (Format : in Archive_Format_Type) is
   begin
      Settings.Set_Fmt (Format);
   end Set_Default_Format;

   function Get_Default_Format return Archive_Format_Type is
   begin
      return Settings.Get_Fmt;
   end Get_Default_Format;

   procedure Set_Max_Disk_Mb (Max_Mb : in Natural) is
   begin
      Settings.Set_Mb (Max_Mb);
   end Set_Max_Disk_Mb;

   function Get_Max_Disk_Mb return Natural is
   begin
      return Settings.Get_Mb;
   end Get_Max_Disk_Mb;

   procedure Compress_Archive
     (Log_Dir         : in  String;
      Older_Than_Days : in  Natural             := 0;
      Archived_Count  : out Natural;
      Ok              : out Boolean;
      Today           : in  Ada.Calendar.Time   := Ada.Calendar.Clock;
      Format          : in  Archive_Format_Type := Archive_Tgz)
   is
      Arch_Root  : constant String := Ada.Directories.Compose (Log_Dir, "archive");
      Backup_Dir : constant String := Ada.Directories.Compose (Log_Dir, "backup");
      Today_Text : constant String :=
        ChronAda.Formatters.Format_Timestamp (Today, Include_Fraction => False);
      Today_Date : constant String   := Today_Text (Today_Text'First .. Today_Text'First + 9);
      Min_Age    : constant Duration := Duration (Older_Than_Days) * 86_400.0;
      Tar_Path   : GNAT.OS_Lib.String_Access;
      Zstd_Path  : GNAT.OS_Lib.String_Access;
      Use_Zst    : Boolean := False;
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

      if Format = Archive_Zst then
         Zstd_Path := GNAT.OS_Lib.Locate_Exec_On_Path ("zstd");
         if Zstd_Path /= null then
            Use_Zst := True;
         else
            Ada.Text_IO.Put_Line
              (File => Ada.Text_IO.Standard_Error,
               Item => "[ChronAda] Warning: 'zstd' not found in PATH "
                       & "(install via: brew install zstd / apt install zstd). "
                       & "Falling back to .tgz.");
         end if;
      end if;

      declare
         Tar_Exe  : constant String := Tar_Path.all;
         Zstd_Exe : constant String := (if Zstd_Path /= null then Zstd_Path.all else "");
      begin
         GNAT.OS_Lib.Free (Tar_Path);
         if Zstd_Path /= null then
            GNAT.OS_Lib.Free (Zstd_Path);
         end if;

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
                                          if Compress_One_Day
                                               (Tar_Exe, Zstd_Exe, Use_Zst, Month_Dir,
                                                Day_Str, Backup_Dir, Date_Label)
                                          then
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
      Older_Than_Days : in Natural             := 0;
      Format          : in Archive_Format_Type := Archive_Tgz)
   is
      Worker : Archive_Worker_Access;
   begin
      if Log_Dir'Length = 0 then
         return;
      end if;
      Worker := new Archive_Worker_Type
        (Dir_Len => Log_Dir'Length,
         Older   => Older_Than_Days,
         Fmt     => Format);
      Worker.Start (Log_Dir);
   end Compress_Archive_Async;

   procedure Enforce_Disk_Quota
     (Log_Dir       : in  String;
      Max_Bytes     : in  Long_Long_Integer;
      Deleted_Count : out Natural)
   is
      Items : Quota_Vectors.Vector;
      Total : Long_Long_Integer := 0;
   begin
      Deleted_Count := 0;
      if Max_Bytes <= 0 or else Log_Dir'Length = 0 then
         return;
      end if;

      Collect_Files (Ada.Directories.Compose (Log_Dir, "archive"), Items);
      Collect_Files (Ada.Directories.Compose (Log_Dir, "backup"), Items);

      for Item of Items loop
         Total := Total + Item.Size;
      end loop;

      while Total > Max_Bytes and then not Items.Is_Empty loop
         declare
            Oldest_Idx : Positive := Items.First_Index;
         begin
            for Idx in Items.First_Index + 1 .. Items.Last_Index loop
               if Items.Element (Idx).Mtime < Items.Element (Oldest_Idx).Mtime then
                  Oldest_Idx := Idx;
               end if;
            end loop;

            declare
               Victim : constant Quota_Item := Items.Element (Oldest_Idx);
            begin
               begin
                  if Ada.Directories.Exists (To_String (Victim.Path)) then
                     Ada.Directories.Delete_File (To_String (Victim.Path));
                  end if;
                  Total         := Total - Victim.Size;
                  Deleted_Count := Deleted_Count + 1;
               exception
                  when others =>
                     null;
               end;
               Items.Delete (Oldest_Idx);
            end;
         end;
      end loop;
   end Enforce_Disk_Quota;

end ChronAda.Archive;
