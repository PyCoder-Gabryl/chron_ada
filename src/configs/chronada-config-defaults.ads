--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Centralne, bezpieczne ustawienia domyślne (fallback)
--                    używane w sytuacji, gdy plik konfiguracyjny TOML nie
--                    istnieje, jest nieczytelny lub zawiera błędy składni.
--  ============================================================================
--  PATH:             src/configs/chronada-config-defaults.ads
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Strings.Unbounded;
with ChronAda.Sinks;

package ChronAda.Config.Defaults is
   pragma SPARK_Mode (Off);

   Default_Mode                 : constant Mode_Type       := Mode_Dev;
   Default_Log_Dir              : constant String          := "logs";
   Default_Min_Level            : constant Level_Type      := Level_Debug;
   Default_Use_Colors           : constant Boolean         := True;
   Default_Use_Console          : constant Boolean         := True;
   Default_Use_Memory           : constant Boolean         := False;
   Default_Memory_Max_Entries   : constant Memory_Capacity := Default_Memory_Capacity;
   Default_Time_Fraction        : constant Boolean         := True;
   Default_Verbose              : constant Boolean         := False;
   Default_Focus_Allow_Critical : constant Boolean         := True;

   Default_File_Options : constant ChronAda.Sinks.File_Options :=
     (Formats             => ChronAda.Sinks.Default_Formats,
      On_Start            => ChronAda.Sinks.On_Start_New_File,
      Split_By_Level      => False,
      Mirror_Errors       => True,
      Use_Program_Prefix  => True,
      File_Prefix         => Ada.Strings.Unbounded.Null_Unbounded_String,
      Max_File_Size_Bytes => 0,
      Rotate_Daily        => True,
      Retention_Days      => 0,
      Flush_Every_N       => 1,
      Mirror_Levels       => ChronAda.Sinks.No_Mirror_Rules);

   type Baseline_Config is record
      Mode                 : Mode_Type                   := Default_Mode;
      Min_Level            : Level_Type                  := Default_Min_Level;
      Use_Colors           : Boolean                     := Default_Use_Colors;
      Has_Color_Mode       : Boolean                     := False;
      Color_Mode           : Color_Mode_Type             := Color_Auto;
      Errors_To_Stderr     : Boolean                     := False;
      Use_Console          : Boolean                     := Default_Use_Console;
      Use_Memory           : Boolean                     := Default_Use_Memory;
      Memory_Max_Entries   : Memory_Capacity             := Default_Memory_Max_Entries;
      Time_Fraction        : Boolean                     := Default_Time_Fraction;
      Verbose              : Boolean                     := Default_Verbose;
      Focus_Allow_Critical : Boolean                     := Default_Focus_Allow_Critical;
      File_Opts            : ChronAda.Sinks.File_Options := Default_File_Options;
   end record;

   function For_Mode (Mode : in Mode_Type := Default_Mode) return Baseline_Config;

end ChronAda.Config.Defaults;
