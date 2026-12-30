--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Konfiguracja sekcji TOML [tail] oraz bezpieczne
--                    (fail-safe) otwieranie narzedzia chron-tail w osobnym
--                    oknie lub zakladce terminala.
--  ============================================================================
--  PATH:             src/driver/chronada-tail_launcher.ads
--  CREATED:          2026-12-30
--  ============================================================================

package ChronAda.Tail_Launcher is
   pragma SPARK_Mode (Off);

   procedure Set_Config
     (Auto_Open : in Boolean;
      Terminal  : in String);

   function Get_Auto_Open return Boolean;

   function Get_Terminal return String;

   --  Wykrywa biezacy lub wskazany terminal (tmux, iterm2, terminal, kitty,
   --  wezterm, gnome-terminal) i otwiera w nim podglad chron-tail.
   --  Gdy terminal nie jest rozpoznany lub brak narzedzia, wypisuje gotowa
   --  komende do wklejenia i zwraca Ok => False (nigdy nie rzuca wyjatku).
   procedure Spawn_Tail
     (Log_File   : in  String;
      Terminal   : in  String := "";
      Extra_Args : in  String := "";
      Ok         : out Boolean);

end ChronAda.Tail_Launcher;
