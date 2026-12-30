--  ============================================================================
--  PROJECT:          ChronAda Logger Examples
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Lekki launcher demonstracyjny dla ChronAda.
--                    Aby skupić się na jednym zestawie funkcji, wystarczy
--                    zakomentować pozostałe wywołania Demo_*.Run.
--  ============================================================================
--  PATH:             example/src/main.adb
--  CREATED:          2026-12-27
--  ============================================================================

with Demo_Basics;
with Demo_Config_Toml;
with Demo_Console_Env_Perf;
with Demo_Diagnostics;
with Demo_Ergonomics;
with Demo_Extensions_V1;
with Demo_Formats_And_Files;
with Demo_Hierarchy;
with Demo_Output_Control;
with Demo_Safety_And_Sessions;
with Demo_Spans;
with Demo_Throttling_And_Async;
with Log;

procedure Main is
begin
   Log.Init
     (Log_Dir     => "logs",
      Min_Level   => Log.Level_Info,
      Use_Colors  => True,
      Use_Console => True,
      Use_Memory  => True);
   Log.Set_Memory_Sink (Enabled => True, Max_Entries => 50);

   Demo_Basics.Run;
   Demo_Hierarchy.Run;
   Demo_Output_Control.Run;
   Demo_Config_Toml.Run;
   Demo_Formats_And_Files.Run;
   Demo_Safety_And_Sessions.Run;
   Demo_Throttling_And_Async.Run;
   Demo_Extensions_V1.Run;
   Demo_Spans.Run;
   Demo_Ergonomics.Run;
   Demo_Console_Env_Perf.Run;
   Demo_Diagnostics.Run;

   Log.Shutdown;
end Main;
