--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja bezpiecznych ustawień domyślnych dla trybów
--                    Mode_Dev, Mode_Test, Mode_Prod i Mode_Simulation_Prod.
--  ============================================================================
--  PATH:             src/configs/chronada-config-defaults.adb
--  CREATED:          2026-12-29
--  ============================================================================

package body ChronAda.Config.Defaults is
   pragma SPARK_Mode (Off);

   function For_Mode (Mode : in Mode_Type := Default_Mode) return Baseline_Config is
   begin
      case Mode is
         when Mode_Dev =>
            return
              (Mode                 => Mode_Dev,
               Min_Level            => Level_Debug,
               Use_Colors           => True,
               Has_Color_Mode       => True,
               Color_Mode           => Color_Auto,
               Errors_To_Stderr     => False,
               Use_Console          => True,
               Use_Memory           => False,
               Memory_Max_Entries   => Default_Memory_Max_Entries,
               Time_Fraction        => True,
               Verbose              => False,
               Focus_Allow_Critical => True,
               File_Opts            => Default_File_Options);
         when Mode_Test =>
            return
              (Mode                 => Mode_Test,
               Min_Level            => Level_Trace,
               Use_Colors           => False,
               Has_Color_Mode       => False,
               Color_Mode           => Color_Never,
               Errors_To_Stderr     => False,
               Use_Console          => False,
               Use_Memory           => True,
               Memory_Max_Entries   => Default_Memory_Max_Entries,
               Time_Fraction        => False,
               Verbose              => False,
               Focus_Allow_Critical => True,
               File_Opts            => Default_File_Options);
         when Mode_Prod =>
            return
              (Mode                 => Mode_Prod,
               Min_Level            => Level_Info,
               Use_Colors           => False,
               Has_Color_Mode       => False,
               Color_Mode           => Color_Never,
               Errors_To_Stderr     => False,
               Use_Console          => True,
               Use_Memory           => False,
               Memory_Max_Entries   => Default_Memory_Max_Entries,
               Time_Fraction        => True,
               Verbose              => False,
               Focus_Allow_Critical => True,
               File_Opts            =>
                 (Formats             => [ChronAda.Sinks.Format_Json => True, others => False],
                  On_Start            => ChronAda.Sinks.On_Start_Append_Daily,
                  Split_By_Level      => False,
                  Mirror_Errors       => True,
                  Use_Program_Prefix  => True,
                  File_Prefix         => Ada.Strings.Unbounded.Null_Unbounded_String,
                  Max_File_Size_Bytes => 0,
                  Rotate_Daily        => True,
                  Retention_Days      => 0,
                  Flush_Every_N       => 1,
                  Mirror_Levels       => ChronAda.Sinks.No_Mirror_Rules));
         when Mode_Simulation_Prod =>
            return
              (Mode                 => Mode_Simulation_Prod,
               Min_Level            => Level_Info,
               Use_Colors           => False,
               Has_Color_Mode       => False,
               Color_Mode           => Color_Never,
               Errors_To_Stderr     => False,
               Use_Console          => True,
               Use_Memory           => False,
               Memory_Max_Entries   => Default_Memory_Max_Entries,
               Time_Fraction        => True,
               Verbose              => False,
               Focus_Allow_Critical => True,
               File_Opts            =>
                 (Formats             =>
                    [ChronAda.Sinks.Format_Json   => True,
                     ChronAda.Sinks.Format_Logfmt => True,
                     others                       => False],
                  On_Start            => ChronAda.Sinks.On_Start_New_File,
                  Split_By_Level      => False,
                  Mirror_Errors       => True,
                  Use_Program_Prefix  => True,
                  File_Prefix         => Ada.Strings.Unbounded.To_Unbounded_String ("sim"),
                  Max_File_Size_Bytes => 0,
                  Rotate_Daily        => True,
                  Retention_Days      => 0,
                  Flush_Every_N       => 1,
                  Mirror_Levels       => ChronAda.Sinks.No_Mirror_Rules));
      end case;
   end For_Mode;

end ChronAda.Config.Defaults;
