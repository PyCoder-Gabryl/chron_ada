--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja loadera TOML (ada_toml) z pełnym wsparciem
--                    dla bezpiecznego fallbacku do ChronAda.Config.Defaults.
--  ============================================================================
--  PATH:             src/configs/chronada-config.adb
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Characters.Handling;
with Ada.Directories;
with Ada.Text_IO;
with ChronAda.Config.Defaults;
with ChronAda.Extensions;
with ChronAda.Hierarchy;
with ChronAda.IO;
with ChronAda.Limiter;
with ChronAda.Safety;
with ChronAda.Sinks;
with TOML;
with TOML.File_IO;

package body ChronAda.Config is
   pragma SPARK_Mode (Off);

   use Ada.Strings.Unbounded;
   use type TOML.Any_Integer;
   use type TOML.Any_Value_Kind;

   --  Deklaracje zapowiadające procedur pomocniczych wymagane przez -gnatys.
   procedure Warn_Fallback (Message : in String);
   procedure Apply_Baseline
     (Cfg     : in Defaults.Baseline_Config;
      Log_Dir : in String);
   procedure Read_Bool
     (Table  : in     TOML.TOML_Value;
      Key    : in     String;
      Target : in out Boolean);
   procedure Apply_Branches (Branches_Table : in TOML.TOML_Value);
   procedure Apply_Focus (Focus_Table : in TOML.TOML_Value);
   procedure Read_File_Section
     (File_Tbl  : in     TOML.TOML_Value;
      Log_Dir   : in out Unbounded_String;
      File_Opts : in out ChronAda.Sinks.File_Options);

   --  =========================================================================
   --  POMOCNICZE PROCEDURY WEWNĘTRZNE
   --  =========================================================================

   procedure Warn_Fallback (Message : in String) is
   begin
      Ada.Text_IO.Put_Line
        (File => Ada.Text_IO.Standard_Error,
         Item => "[ChronAda] Warning: " & Message & " Falling back to defaults.");
   end Warn_Fallback;

   procedure Apply_Baseline
     (Cfg     : in Defaults.Baseline_Config;
      Log_Dir : in String) is
   begin
      ChronAda.Hierarchy.Clear_Branches;
      ChronAda.IO.Set_Mode (Cfg.Mode);
      ChronAda.IO.Set_File_Options (Cfg.File_Opts);
      ChronAda.IO.Open_Session
        (Log_Dir     => Log_Dir,
         Min_Level   => Cfg.Min_Level,
         Use_Colors  => Cfg.Use_Colors,
         Use_Console => Cfg.Use_Console,
         Use_Memory  => Cfg.Use_Memory);
      ChronAda.IO.Set_Memory_Sink
        (Enabled     => Cfg.Use_Memory,
         Max_Entries => Cfg.Memory_Max_Entries);
      ChronAda.IO.Set_Time_Fraction (Cfg.Time_Fraction);
      ChronAda.IO.Set_Root_Verbose (Cfg.Verbose);
   end Apply_Baseline;

   procedure Read_Bool
     (Table  : in     TOML.TOML_Value;
      Key    : in     String;
      Target : in out Boolean) is
   begin
      if Table.Has (Key) and then Table.Get (Key).Kind = TOML.TOML_Boolean then
         Target := Table.Get (Key).As_Boolean;
      end if;
   end Read_Bool;

   procedure Apply_Branches (Branches_Table : in TOML.TOML_Value) is
   begin
      if Branches_Table.Kind /= TOML.TOML_Table then
         return;
      end if;

      for Key of Branches_Table.Keys loop
         declare
            Branch_Name : constant String          := To_String (Key);
            Entry_Val   : constant TOML.TOML_Value := Branches_Table.Get (Branch_Name);
         begin
            if Entry_Val.Kind = TOML.TOML_Table then
               if Entry_Val.Has ("level") then
                  declare
                     Lv_Val : constant TOML.TOML_Value := Entry_Val.Get ("level");
                     Valid  : Boolean                  := False;
                     Parsed : Level_Type               := Level_Info;
                  begin
                     if Lv_Val.Kind = TOML.TOML_String then
                        Parsed := Parse_Level (Lv_Val.As_String, Valid);
                        if Valid then
                           ChronAda.Hierarchy.Set_Branch_Level (Branch_Name, Parsed);
                        end if;
                     elsif Lv_Val.Kind = TOML.TOML_Integer then
                        if Lv_Val.As_Integer >= 0 and then Lv_Val.As_Integer <= 100 then
                           ChronAda.Hierarchy.Set_Branch_Level
                             (Branch_Name, Level_Type (Lv_Val.As_Integer));
                        end if;
                     end if;
                  end;
               end if;

               if Entry_Val.Has ("verbose") and then Entry_Val.Get ("verbose").Kind = TOML.TOML_Boolean then
                  ChronAda.IO.Set_Branch_Verbose
                    (Branch_Name, Entry_Val.Get ("verbose").As_Boolean);
               end if;

               if Entry_Val.Has ("muted")
                 and then Entry_Val.Get ("muted").Kind = TOML.TOML_Boolean
                 and then Entry_Val.Get ("muted").As_Boolean
               then
                  ChronAda.IO.Mute_Branch (Branch_Name);
               end if;
            end if;
         end;
      end loop;
   end Apply_Branches;

   procedure Read_File_Section
     (File_Tbl  : in     TOML.TOML_Value;
      Log_Dir   : in out Unbounded_String;
      File_Opts : in out ChronAda.Sinks.File_Options) is
   begin
      if File_Tbl.Has ("log_dir") and then File_Tbl.Get ("log_dir").Kind = TOML.TOML_String then
         Log_Dir := File_Tbl.Get ("log_dir").As_Unbounded_String;
      end if;

      if File_Tbl.Has ("formats") and then File_Tbl.Get ("formats").Kind = TOML.TOML_Array then
         declare
            Arr     : constant TOML.TOML_Value     := File_Tbl.Get ("formats");
            Parsed  : ChronAda.Sinks.Format_Flags  := [others => False];
            Any_Set : Boolean                      := False;
         begin
            for Idx in 1 .. Arr.Length loop
               declare
                  Item : constant TOML.TOML_Value := Arr.Item (Idx);
               begin
                  if Item.Kind = TOML.TOML_String then
                     declare
                        Name : constant String := Ada.Characters.Handling.To_Lower (Item.As_String);
                     begin
                        if Name = "plain" then
                           Parsed (ChronAda.Sinks.Format_Plain) := True;
                           Any_Set := True;
                        elsif Name = "json" or else Name = "jsonl" then
                           Parsed (ChronAda.Sinks.Format_Json) := True;
                           Any_Set := True;
                        elsif Name = "logfmt" or else Name = "fmt" then
                           Parsed (ChronAda.Sinks.Format_Logfmt) := True;
                           Any_Set := True;
                        end if;
                     end;
                  end if;
               end;
            end loop;

            if Any_Set then
               File_Opts.Formats := Parsed;
            end if;
         end;
      end if;

      if File_Tbl.Has ("on_start") and then File_Tbl.Get ("on_start").Kind = TOML.TOML_String then
         declare
            Mode_Name : constant String :=
              Ada.Characters.Handling.To_Lower (File_Tbl.Get ("on_start").As_String);
         begin
            if Mode_Name = "new_file" then
               File_Opts.On_Start := ChronAda.Sinks.On_Start_New_File;
            elsif Mode_Name = "append_daily" then
               File_Opts.On_Start := ChronAda.Sinks.On_Start_Append_Daily;
            end if;
         end;
      end if;

      Read_Bool (File_Tbl, "split_by_level", File_Opts.Split_By_Level);
      Read_Bool (File_Tbl, "mirror_errors", File_Opts.Mirror_Errors);
      Read_Bool (File_Tbl, "use_program_prefix", File_Opts.Use_Program_Prefix);
      if File_Tbl.Has ("file_prefix") and then File_Tbl.Get ("file_prefix").Kind = TOML.TOML_String then
         File_Opts.File_Prefix := File_Tbl.Get ("file_prefix").As_Unbounded_String;
      end if;
      Read_Bool (File_Tbl, "rotate_daily", File_Opts.Rotate_Daily);

      if File_Tbl.Has ("max_file_size_bytes")
        and then File_Tbl.Get ("max_file_size_bytes").Kind = TOML.TOML_Integer
      then
         declare
            Raw : constant TOML.Any_Integer := File_Tbl.Get ("max_file_size_bytes").As_Integer;
         begin
            if Raw >= 0 and then Raw <= TOML.Any_Integer (Natural'Last) then
               File_Opts.Max_File_Size_Bytes := Natural (Raw);
            end if;
         end;
      end if;

      if File_Tbl.Has ("retention_days")
        and then File_Tbl.Get ("retention_days").Kind = TOML.TOML_Integer
      then
         declare
            Raw : constant TOML.Any_Integer := File_Tbl.Get ("retention_days").As_Integer;
         begin
            if Raw >= 0 and then Raw <= TOML.Any_Integer (Natural'Last) then
               File_Opts.Retention_Days := Natural (Raw);
            end if;
         end;
      end if;
   end Read_File_Section;

   procedure Apply_Focus (Focus_Table : in TOML.TOML_Value) is
      Target         : Unbounded_String;
      Allow_Critical : Boolean := Defaults.Default_Focus_Allow_Critical;
   begin
      if Focus_Table.Kind /= TOML.TOML_Table then
         return;
      end if;

      if Focus_Table.Has ("target") and then Focus_Table.Get ("target").Kind = TOML.TOML_String then
         Target := Focus_Table.Get ("target").As_Unbounded_String;
      end if;

      Read_Bool (Focus_Table, "allow_critical", Allow_Critical);

      if Length (Target) > 0 then
         ChronAda.IO.Set_Focus
           (Name           => To_String (Target),
            Allow_Critical => Allow_Critical);
      end if;
   end Apply_Focus;

   --  =========================================================================
   --  PUBLICZNE FUNKCJE PARSUJĄCE
   --  =========================================================================

   function Parse_Level
     (Text  : in  String;
      Valid : out Boolean) return Level_Type
   is
      Lower : constant String := Ada.Characters.Handling.To_Lower (Text);
   begin
      Valid := True;
      if Lower = "trace" then
         return Level_Trace;
      elsif Lower = "debug" then
         return Level_Debug;
      elsif Lower = "info" then
         return Level_Info;
      elsif Lower = "warn" or else Lower = "warning" then
         return Level_Warn;
      elsif Lower = "error" then
         return Level_Error;
      elsif Lower = "critical" or else Lower = "fatal" then
         return Level_Critical;
      else
         declare
            Custom_Found : Boolean    := False;
            Custom_Level : constant Level_Type := ChronAda.Extensions.Lookup_Level_By_Name (Text, Custom_Found);
         begin
            if Custom_Found then
               return Custom_Level;
            end if;
         end;

         declare
            Num : Natural;
         begin
            Num := Natural'Value (Lower);
            if Num <= Natural (Level_Type'Last) then
               return Level_Type (Num);
            else
               Valid := False;
               return Defaults.Default_Min_Level;
            end if;
         exception
            when others =>
               Valid := False;
               return Defaults.Default_Min_Level;
         end;
      end if;
   end Parse_Level;

   function Parse_Mode
     (Text  : in  String;
      Valid : out Boolean) return Mode_Type
   is
      Lower : constant String := Ada.Characters.Handling.To_Lower (Text);
   begin
      Valid := True;
      if Lower = "dev" then
         return Mode_Dev;
      elsif Lower = "test" then
         return Mode_Test;
      elsif Lower = "prod" then
         return Mode_Prod;
      elsif Lower = "simulation_prod" then
         return Mode_Simulation_Prod;
      else
         Valid := False;
         return Defaults.Default_Mode;
      end if;
   end Parse_Mode;

   --  =========================================================================
   --  ŁADOWANIE KONFIGURACJI TOML
   --  =========================================================================

   procedure Apply_Defaults (Mode : in Mode_Type := Mode_Dev) is
      Cfg : constant Defaults.Baseline_Config := Defaults.For_Mode (Mode);
   begin
      Apply_Baseline (Cfg => Cfg, Log_Dir => Defaults.Default_Log_Dir);
   end Apply_Defaults;

   procedure Load_File
     (Path          : in  String;
      Ok            : out Boolean;
      Error_Message : out Ada.Strings.Unbounded.Unbounded_String)
   is
      Result : TOML.Read_Result;
   begin
      Ok            := False;
      Error_Message := Null_Unbounded_String;

      if Path'Length = 0 or else not Ada.Directories.Exists (Path) then
         Error_Message := To_Unbounded_String ("Config file not found: " & Path);
         Apply_Defaults (Defaults.Default_Mode);
         Warn_Fallback (To_String (Error_Message));
         return;
      end if;

      Result := TOML.File_IO.Load_File (Path);
      if not Result.Success then
         Error_Message := To_Unbounded_String (TOML.Format_Error (Result));
         Apply_Defaults (Defaults.Default_Mode);
         Warn_Fallback ("Invalid TOML in " & Path & " (" & To_String (Error_Message) & ").");
         return;
      end if;

      if Result.Value.Kind /= TOML.TOML_Table then
         Error_Message := To_Unbounded_String ("Root TOML value must be a table.");
         Apply_Defaults (Defaults.Default_Mode);
         Warn_Fallback (To_String (Error_Message));
         return;
      end if;

      declare
         Root    : constant TOML.TOML_Value := Result.Value;
         Cfg     : Defaults.Baseline_Config := Defaults.For_Mode (Defaults.Default_Mode);
         Log_Dir : Unbounded_String         := To_Unbounded_String (Defaults.Default_Log_Dir);
      begin
         --  1. Najpierw preset mode (baza), potem jawne nadpisania z kolejnych sekcji.
         if Root.Has ("logger") and then Root.Get ("logger").Kind = TOML.TOML_Table then
            declare
               Logger_Tbl : constant TOML.TOML_Value := Root.Get ("logger");
            begin
               if Logger_Tbl.Has ("mode") and then Logger_Tbl.Get ("mode").Kind = TOML.TOML_String then
                  declare
                     Mode_Ok : Boolean   := False;
                     Parsed  : Mode_Type := Defaults.Default_Mode;
                  begin
                     Parsed := Parse_Mode (Logger_Tbl.Get ("mode").As_String, Mode_Ok);
                     if Mode_Ok then
                        Cfg := Defaults.For_Mode (Parsed);
                     end if;
                  end;
               end if;

               if Logger_Tbl.Has ("min_level") then
                  declare
                     Lv_Val : constant TOML.TOML_Value := Logger_Tbl.Get ("min_level");
                     Lv_Ok  : Boolean                  := False;
                     Parsed : Level_Type               := Cfg.Min_Level;
                  begin
                     if Lv_Val.Kind = TOML.TOML_String then
                        Parsed := Parse_Level (Lv_Val.As_String, Lv_Ok);
                        if Lv_Ok then
                           Cfg.Min_Level := Parsed;
                        end if;
                     elsif Lv_Val.Kind = TOML.TOML_Integer then
                        if Lv_Val.As_Integer >= 0 and then Lv_Val.As_Integer <= 100 then
                           Cfg.Min_Level := Level_Type (Lv_Val.As_Integer);
                        end if;
                     end if;
                  end;
               end if;

               Read_Bool (Logger_Tbl, "verbose", Cfg.Verbose);
               Read_Bool (Logger_Tbl, "time_fraction", Cfg.Time_Fraction);
            end;
         end if;

         --  2. Konsola.
         if Root.Has ("console") and then Root.Get ("console").Kind = TOML.TOML_Table then
            declare
               Console_Tbl : constant TOML.TOML_Value := Root.Get ("console");
            begin
               Read_Bool (Console_Tbl, "enabled", Cfg.Use_Console);
               Read_Bool (Console_Tbl, "colors", Cfg.Use_Colors);
            end;
         end if;

         --  3. Bufor testowy Memory_Sink.
         if Root.Has ("memory") and then Root.Get ("memory").Kind = TOML.TOML_Table then
            declare
               Mem_Tbl : constant TOML.TOML_Value := Root.Get ("memory");
            begin
               Read_Bool (Mem_Tbl, "enabled", Cfg.Use_Memory);
               if Mem_Tbl.Has ("max_entries") and then Mem_Tbl.Get ("max_entries").Kind = TOML.TOML_Integer then
                  declare
                     Raw : constant TOML.Any_Integer := Mem_Tbl.Get ("max_entries").As_Integer;
                  begin
                     if Raw >= TOML.Any_Integer (Memory_Capacity'First)
                       and then Raw <= TOML.Any_Integer (Memory_Capacity'Last)
                     then
                        Cfg.Memory_Max_Entries := Memory_Capacity (Raw);
                     end if;
                  end;
               end if;
            end;
         end if;

         --  4. Plik sesyjny (wieloformat, split_by_level, on_start, rotacja, retencja).
         if Root.Has ("file") and then Root.Get ("file").Kind = TOML.TOML_Table then
            Read_File_Section
              (File_Tbl  => Root.Get ("file"),
               Log_Dir   => Log_Dir,
               File_Opts => Cfg.File_Opts);
         end if;

         --  4b. Bezpieczeństwo danych ([security]: auto_mask_keys, max_message_length, sensitive_keys).
         ChronAda.Safety.Reset_Sensitive_Keys;
         ChronAda.Safety.Set_Auto_Mask (True);
         ChronAda.Safety.Set_Max_Message_Length (ChronAda.Safety.Default_Max_Message_Length);

         if Root.Has ("security") and then Root.Get ("security").Kind = TOML.TOML_Table then
            declare
               Sec_Tbl : constant TOML.TOML_Value := Root.Get ("security");
               Mask_On : Boolean                  := True;
            begin
               Read_Bool (Sec_Tbl, "auto_mask_keys", Mask_On);
               ChronAda.Safety.Set_Auto_Mask (Mask_On);

               if Sec_Tbl.Has ("max_message_length")
                 and then Sec_Tbl.Get ("max_message_length").Kind = TOML.TOML_Integer
               then
                  declare
                     Raw : constant TOML.Any_Integer := Sec_Tbl.Get ("max_message_length").As_Integer;
                  begin
                     if Raw >= 0 and then Raw <= TOML.Any_Integer (Natural'Last) then
                        ChronAda.Safety.Set_Max_Message_Length (Natural (Raw));
                     end if;
                  end;
               end if;

               if Sec_Tbl.Has ("sensitive_keys")
                 and then Sec_Tbl.Get ("sensitive_keys").Kind = TOML.TOML_Array
               then
                  declare
                     Arr : constant TOML.TOML_Value := Sec_Tbl.Get ("sensitive_keys");
                  begin
                     for Idx in 1 .. Arr.Length loop
                        if Arr.Item (Idx).Kind = TOML.TOML_String then
                           ChronAda.Safety.Add_Sensitive_Key (Arr.Item (Idx).As_String);
                        end if;
                     end loop;
                  end;
               end if;
            end;
         end if;

         --  4c. Throttling i tryb asynchroniczny ([throttling]).
         ChronAda.Limiter.Reset;
         if Root.Has ("throttling") and then Root.Get ("throttling").Kind = TOML.TOML_Table then
            declare
               T_Tbl    : constant TOML.TOML_Value     := Root.Get ("throttling");
               Opts     : ChronAda.Limiter.Limiter_Options;
               Async_On : Boolean                      := False;
            begin
               if T_Tbl.Has ("max_per_window") and then T_Tbl.Get ("max_per_window").Kind = TOML.TOML_Integer then
                  declare
                     Raw : constant TOML.Any_Integer := T_Tbl.Get ("max_per_window").As_Integer;
                  begin
                     if Raw >= 0 and then Raw <= TOML.Any_Integer (Natural'Last) then
                        Opts.Max_Per_Window := Natural (Raw);
                     end if;
                  end;
               end if;

               if T_Tbl.Has ("window_ms") and then T_Tbl.Get ("window_ms").Kind = TOML.TOML_Integer then
                  declare
                     Raw : constant TOML.Any_Integer := T_Tbl.Get ("window_ms").As_Integer;
                  begin
                     if Raw >= 1 and then Raw <= TOML.Any_Integer (Positive'Last) then
                        Opts.Window_Ms := Positive (Raw);
                     end if;
                  end;
               end if;

               if T_Tbl.Has ("dedup_window_ms") and then T_Tbl.Get ("dedup_window_ms").Kind = TOML.TOML_Integer then
                  declare
                     Raw : constant TOML.Any_Integer := T_Tbl.Get ("dedup_window_ms").As_Integer;
                  begin
                     if Raw >= 0 and then Raw <= TOML.Any_Integer (Natural'Last) then
                        Opts.Dedup_Window_Ms := Natural (Raw);
                     end if;
                  end;
               end if;

               ChronAda.Limiter.Configure (Opts);
               Read_Bool (T_Tbl, "async_mode", Async_On);
               ChronAda.IO.Set_Async_Mode (Async_On);
            end;
         end if;

         --  5. Zastosowanie bazy, potem gałęzi i Focus (żeby nie zostały nadpisane).
         Apply_Baseline (Cfg => Cfg, Log_Dir => To_String (Log_Dir));

         if Root.Has ("branches") then
            Apply_Branches (Root.Get ("branches"));
         end if;

         if Root.Has ("focus") then
            Apply_Focus (Root.Get ("focus"));
         end if;

         Ok := True;
      end;
   exception
      when others =>
         Error_Message := To_Unbounded_String ("Unexpected error while reading config: " & Path);
         Apply_Defaults (Defaults.Default_Mode);
         Warn_Fallback (To_String (Error_Message));
   end Load_File;

   procedure Load_File
     (Path : in  String;
      Ok   : out Boolean)
   is
      Ignored : Unbounded_String;
   begin
      Load_File (Path => Path, Ok => Ok, Error_Message => Ignored);
   end Load_File;

   procedure Load_File (Path : in String) is
      Ignored_Ok : Boolean := False;
   begin
      Load_File (Path => Path, Ok => Ignored_Ok);
   end Load_File;

end ChronAda.Config;
