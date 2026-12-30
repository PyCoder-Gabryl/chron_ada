--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja demonstracji konfiguracji TOML i fallbacku.
--  ============================================================================
--  PATH:             example/src/app/demo_config_toml.adb
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Directories;
with Ada.Text_IO;
with Log;

package body Demo_Config_Toml is

   procedure Run is
      Ok       : Boolean := False;
      Dev_Path : constant String :=
        (if Ada.Directories.Exists ("data/configs/templates/dev.toml")
         then "data/configs/templates/dev.toml"
         else "../data/configs/templates/dev.toml");
   begin
      Ada.Text_IO.New_Line;
      Ada.Text_IO.Put_Line ("========== [FILE: example/src/app/demo_config_toml.adb] ==========");

      --  1. Poprawne wczytanie szablonu dev.toml.
      Log.Load_Config (Dev_Path, Ok => Ok);
      Log.Info
        ("Zaladowano szablon dev.toml",
         [Log.KV ("ok", Boolean'Image (Ok)),
          Log.KV ("mode", Log.Mode_Type'Image (Log.Current_Mode)),
          Log.KV ("level", Log.Level_Type'Image (Log.Current_Level))]);

      --  2. Symulacja brakującego pliku — aplikacja nie przerywa pracy (fallback).
      Log.Load_Config ("data/configs/templates/nie_istnieje.toml", Ok => Ok);
      Log.Warn
        ("Fallback po braku pliku TOML zadzialal poprawnie",
         [Log.KV ("ok", Boolean'Image (Ok)),
          Log.KV ("mode", Log.Mode_Type'Image (Log.Current_Mode))]);
   end Run;

end Demo_Config_Toml;
