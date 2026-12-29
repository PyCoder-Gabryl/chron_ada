--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Bezpieczna archiwizacja .tgz do logs/backup/ z weryfikacją
--                    integralności (tar -tzf) i pomijaniem dzisiejszego dnia.
--                    Usuwa wyłącznie te podkatalogi z archive/YYYY/MM/DD/,
--                    które zostały poprawnie skompresowane i zweryfikowane.
--                    Udostępnia także wersję współbieżną (task w tle).
--  ============================================================================
--  PATH:             src/driver/chronada-archive.ads
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Calendar;

package ChronAda.Archive is
   pragma SPARK_Mode (Off);

   --  Synchroniczna kompresja katalogów z <Log_Dir>/archive/YYYY/MM/DD/
   --  do <Log_Dir>/backup/YYYY-MM-DD.tgz. Zawsze pomija dzisiejszy dzień.
   procedure Compress_Archive
     (Log_Dir         : in  String;
      Older_Than_Days : in  Natural           := 0;
      Archived_Count  : out Natural;
      Ok              : out Boolean;
      Today           : in  Ada.Calendar.Time := Ada.Calendar.Clock);

   --  Uruchamia kompresję współbieżnie w tle (leniwe zadanie).
   procedure Compress_Archive_Async
     (Log_Dir         : in String;
      Older_Than_Days : in Natural := 0);

end ChronAda.Archive;
