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
               Use_Console          => True,
               Use_Memory           => False,
               Memory_Max_Entries   => Default_Memory_Max_Entries,
               Time_Fraction        => True,
               Verbose              => False,
               Focus_Allow_Critical => True);
         when Mode_Test =>
            return
              (Mode                 => Mode_Test,
               Min_Level            => Level_Trace,
               Use_Colors           => False,
               Use_Console          => False,
               Use_Memory           => True,
               Memory_Max_Entries   => Default_Memory_Max_Entries,
               Time_Fraction        => False,
               Verbose              => False,
               Focus_Allow_Critical => True);
         when Mode_Prod | Mode_Simulation_Prod =>
            return
              (Mode                 => Mode,
               Min_Level            => Level_Info,
               Use_Colors           => False,
               Use_Console          => True,
               Use_Memory           => False,
               Memory_Max_Entries   => Default_Memory_Max_Entries,
               Time_Fraction        => True,
               Verbose              => False,
               Focus_Allow_Critical => True);
      end case;
   end For_Mode;

end ChronAda.Config.Defaults;
