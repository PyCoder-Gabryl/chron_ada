--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Centralne, bezpieczne ustawienia domyślne (fallback)
--                    używane w sytuacji, gdy plik konfiguracyjny TOML nie
--                    istnieje, jest nieczytelny lub zawiera błędy składni.
--                    Stanowi jedyne źródło prawdy dla wartości startowych.
--  ============================================================================
--  PATH:             src/configs/chronada-config-defaults.ads
--  CREATED:          2026-12-29
--  ============================================================================

package ChronAda.Config.Defaults is
   pragma SPARK_Mode (Off);

   --  =========================================================================
   --  DOMYŚLNE WARTOŚCI GLOBALNE (BEZPIECZNY FALLBACK)
   --  =========================================================================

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

   --  Wartości przygotowane pod Paczkę 5 (formaty plików i strategia startu).
   Default_File_Format          : constant String          := "plain";
   Default_On_Start             : constant String          := "new_file";

   --  =========================================================================
   --  STRUKTURA BAZOWEJ KONFIGURACJI
   --  =========================================================================

   type Baseline_Config is record
      Mode                 : Mode_Type       := Default_Mode;
      Min_Level            : Level_Type      := Default_Min_Level;
      Use_Colors           : Boolean         := Default_Use_Colors;
      Use_Console          : Boolean         := Default_Use_Console;
      Use_Memory           : Boolean         := Default_Use_Memory;
      Memory_Max_Entries   : Memory_Capacity := Default_Memory_Max_Entries;
      Time_Fraction        : Boolean         := Default_Time_Fraction;
      Verbose              : Boolean         := Default_Verbose;
      Focus_Allow_Critical : Boolean         := Default_Focus_Allow_Critical;
   end record;

   --  Zwraca spójny zestaw ustawień domyślnych dla wskazanego trybu pracy.
   function For_Mode (Mode : in Mode_Type := Default_Mode) return Baseline_Config;

end ChronAda.Config.Defaults;
