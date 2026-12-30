--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Bezpieczna archiwizacja .tgz / .tar.zst do logs/backup/
--                    z weryfikacja integralnosci (tar -tzf / zstd -t),
--                    fallbackiem na .tgz przy braku zstd oraz limitem miejsca
--                    na dysku (Enforce_Disk_Quota).
--  =========================================================================
--  PATH:             src/driver/chronada-archive.ads
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Calendar;

package ChronAda.Archive is
   pragma SPARK_Mode (Off);

   type Archive_Format_Type is (Archive_Tgz, Archive_Zst);

   procedure Set_Default_Format (Format : in Archive_Format_Type);

   function Get_Default_Format return Archive_Format_Type;

   procedure Set_Max_Disk_Mb (Max_Mb : in Natural);

   function Get_Max_Disk_Mb return Natural;

   --  Synchroniczna kompresja katalogow z <Log_Dir>/archive/YYYY/MM/DD/
   --  do <Log_Dir>/backup/YYYY-MM-DD.tgz (lub .tar.zst). Pomija dzisiaj.
   procedure Compress_Archive
     (Log_Dir         : in  String;
      Older_Than_Days : in  Natural             := 0;
      Archived_Count  : out Natural;
      Ok              : out Boolean;
      Today           : in  Ada.Calendar.Time   := Ada.Calendar.Clock;
      Format          : in  Archive_Format_Type := Archive_Tgz);

   procedure Compress_Archive_Async
     (Log_Dir         : in String;
      Older_Than_Days : in Natural             := 0;
      Format          : in Archive_Format_Type := Archive_Tgz);

   --  Usuwa najstarsze pliki z <Log_Dir>/archive/ i <Log_Dir>/backup/,
   --  az laczny rozmiar spadnie <= Max_Bytes (0 = wylaczone).
   procedure Enforce_Disk_Quota
     (Log_Dir       : in  String;
      Max_Bytes     : in  Long_Long_Integer;
      Deleted_Count : out Natural);

end ChronAda.Archive;
