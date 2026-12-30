--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja loadera TOML (ada_toml) z bezpiecznym
--                    fallbackiem do ChronAda.Config.Defaults oraz hot-reloadem
--                    bez restartu aplikacji.
--  ============================================================================
--  PATH:             src/configs/chronada-config.adb
--  CREATED:          2026-12-29
--  ============================================================================

with Ada.Calendar;
with Ada.Characters.Handling;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Strings;
with Ada.Strings.Fixed;
with Ada.Text_IO;
with ChronAda.Archive;
with ChronAda.Config.Defaults;
with ChronAda.Diagnostics;
with ChronAda.Extensions;
with ChronAda.Hierarchy;
with ChronAda.IO;
with ChronAda.Limiter;
with ChronAda.Safety;
with ChronAda.Sinks;
with ChronAda.Tail_Launcher;
with TOML;
with TOML.File_IO;

package body ChronAda.Config is
   pragma SPARK_Mode (Off);

   use Ada.Strings.Unbounded;
   use type Ada.Calendar.Time;
   use type Ada.Directories.File_Size;
   use type TOML.Any_Integer;
   use type TOML.Any_Value_Kind;

   --  Chroniony stan śledzonego pliku dla bezpiecznego hot-reloadu.
   protected Watch_State is
      procedure Save
        (Path  : in String;
         Mtime : in Ada.Calendar.Time;
         Size  : in Ada.Directories.File_Size);
      function Get_Path return String;
      function Is_Tracked return Boolean;
      function Has_Changed
        (Mtime : in Ada.Calendar.Time;
         Size  : in Ada.Directories.File_Size) return Boolean;
   private
      Tracked_Path : Unbounded_String          := Null_Unbounded_String;
      Has_Snapshot : Boolean                   := False;
      Last_Mtime   : Ada.Calendar.Time         := Ada.Calendar.Time_Of (2000, 1, 1, 0.0);
      Last_Size    : Ada.Directories.File_Size := 0;
   end Watch_State;

   --  Deklaracje zapowiadające procedur pomocniczych wymagane przez -gnatys.
   procedure Warn_Message (Message : in String);
   procedure Warn_Fallback (Message : in String);
   procedure Apply_Baseline
     (Cfg     : in Defaults.Baseline_Config;
      Log_Dir : in String);
   procedure Read_Bool
     (Table  : in     TOML.TOML_Value;
      Key    : in     String;
      Target : in out Boolean);
   procedure Read_File_Section
     (File_Tbl  : in     TOML.TOML_Value;
      Log_Dir   : in out Unbounded_String;
      File_Opts : in out ChronAda.Sinks.File_Options);
   procedure Apply_Branches (Branches_Table : in TOML.TOML_Value);
   procedure Apply_Focus (Focus_Table : in TOML.TOML_Value);
   procedure Apply_Parsed_Root (Root : in TOML.TOML_Value);
   procedure Snapshot_File (Path : in String);

   --  =========================================================================
   --  OBIEKT CHRONIONY (STAN HOT-RELOADU)
   --  =========================================================================

   protected body Watch_State is

      procedure Save
        (Path  : in String;
         Mtime : in Ada.Calendar.Time;
         Size  : in Ada.Directories.File_Size) is
      begin
         Tracked_Path := To_Unbounded_String (Path);
         Last_Mtime   := Mtime;
         Last_Size    := Size;
         Has_Snapshot := True;
      end Save;

      function Get_Path return String is
      begin
         return To_String (Tracked_Path);
      end Get_Path;

      function Is_Tracked return Boolean is
      begin
         return Has_Snapshot and then Length (Tracked_Path) > 0;
      end Is_Tracked;

      function Has_Changed
        (Mtime : in Ada.Calendar.Time;
         Size  : in Ada.Directories.File_Size) return Boolean is
      begin
         return not Has_Snapshot or else Mtime /= Last_Mtime or else Size /= Last_Size;
      end Has_Changed;

   end Watch_State;

   --  =========================================================================
   --  POMOCNICZE PROCEDURY WEWNĘTRZNE
   --  =========================================================================

   procedure Warn_Message (Message : in String) is
   begin
      Ada.Text_IO.Put_Line
        (File => Ada.Text_IO.Standard_Error,
         Item => "[ChronAda] Warning: " & Message);
   end Warn_Message;

   procedure Warn_Fallback (Message : in String) is
   begin
      Warn_Message (Message & " Falling back to defaults.");
   end Warn_Fallback;

   procedure Snapshot_File (Path : in String) is
   begin
      if Path'Length > 0 and then Ada.Directories.Exists (Path) then
         Watch_State.Save
           (Path  => Path,
            Mtime => Ada.Directories.Modification_Time (Path),
            Size  => Ada.Directories.Size (Path));
      end if;
   exception
      when others =>
         null;
   end Snapshot_File;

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
      if Cfg.Has_Color_Mode then
         ChronAda.IO.Set_Color_Mode (Cfg.Color_Mode);
      end if;
      ChronAda.IO.Set_Errors_To_Stderr (Cfg.Errors_To_Stderr);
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
            Arr     : constant TOML.TOML_Value    := File_Tbl.Get ("formats");
            Parsed  : ChronAda.Sinks.Format_Flags := [others => False];
            Any_Set : Boolean                     := False;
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
      if File_Tbl.Has ("flush_every_n") and then File_Tbl.Get ("flush_every_n").Kind = TOML.TOML_Integer then
         declare
            Raw : constant TOML.Any_Integer := File_Tbl.Get ("flush_every_n").As_Integer;
         begin
            if Raw >= 1 and then Raw <= TOML.Any_Integer (Positive'Last) then
               File_Opts.Flush_Every_N := Positive (Raw);
            end if;
         end;
      end if;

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
      if File_Tbl.Has ("archive_format") and then File_Tbl.Get ("archive_format").Kind = TOML.TOML_String then
         declare
            Af : constant String := Ada.Characters.Handling.To_Lower
              (File_Tbl.Get ("archive_format").As_String);
         begin
            if Af = "zst" or else Af = "zstd" then
               ChronAda.Archive.Set_Default_Format (ChronAda.Archive.Archive_Zst);
            elsif Af = "tgz" then
               ChronAda.Archive.Set_Default_Format (ChronAda.Archive.Archive_Tgz);
            end if;
         end;
      end if;

      if File_Tbl.Has ("max_total_disk_mb")
        and then File_Tbl.Get ("max_total_disk_mb").Kind = TOML.TOML_Integer
      then
         declare
            Raw : constant TOML.Any_Integer := File_Tbl.Get ("max_total_disk_mb").As_Integer;
         begin
            if Raw >= 0 and then Raw <= TOML.Any_Integer (Natural'Last) then
               ChronAda.Archive.Set_Max_Disk_Mb (Natural (Raw));
            end if;
         end;
      end if;

      if File_Tbl.Has ("mirror_levels") and then File_Tbl.Get ("mirror_levels").Kind = TOML.TOML_Table then
         declare
            MTbl : constant TOML.TOML_Value := File_Tbl.Get ("mirror_levels");
            Slot : Natural := 0;
         begin
            File_Opts.Mirror_Levels := ChronAda.Sinks.No_Mirror_Rules;
            for Key of MTbl.Keys loop
               exit when Slot >= ChronAda.Sinks.Max_Mirror_Rules;
               declare
                  Suffix : constant String := To_String (Key);
                  Val    : constant TOML.TOML_Value := MTbl.Get (Suffix);
                  Valid  : Boolean := False;
                  Lv     : Level_Type := Level_Info;
               begin
                  if Val.Kind = TOML.TOML_Integer
                    and then Val.As_Integer >= 0
                    and then Val.As_Integer <= 100
                  then
                     Slot := Slot + 1;
                     File_Opts.Mirror_Levels (Slot) :=
                       (Active => True,
                        Level  => Level_Type (Val.As_Integer),
                        Suffix => To_Unbounded_String (Ada.Characters.Handling.To_Lower (Suffix)));
                  elsif Val.Kind = TOML.TOML_String then
                     Lv := Parse_Level (Val.As_String, Valid);
                     if Valid then
                        Slot := Slot + 1;
                        File_Opts.Mirror_Levels (Slot) :=
                          (Active => True,
                           Level  => Lv,
                           Suffix => To_Unbounded_String (Ada.Characters.Handling.To_Lower (Suffix)));
                     end if;
                  end if;
               end;
            end loop;
         end;
      end if;
   end Read_File_Section;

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

   procedure Apply_Parsed_Root (Root : in TOML.TOML_Value) is
      Cfg     : Defaults.Baseline_Config := Defaults.For_Mode (Defaults.Default_Mode);
      Log_Dir : Unbounded_String         := To_Unbounded_String (Defaults.Default_Log_Dir);
   begin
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

      if Root.Has ("console") and then Root.Get ("console").Kind = TOML.TOML_Table then
         declare
            Console_Tbl : constant TOML.TOML_Value := Root.Get ("console");
         begin
            Read_Bool (Console_Tbl, "enabled", Cfg.Use_Console);
            Read_Bool (Console_Tbl, "errors_to_stderr", Cfg.Errors_To_Stderr);
            if Console_Tbl.Has ("colors") then
               declare
                  Cv : constant TOML.TOML_Value := Console_Tbl.Get ("colors");
               begin
                  if Cv.Kind = TOML.TOML_Boolean then
                     Cfg.Use_Colors     := Cv.As_Boolean;
                     Cfg.Has_Color_Mode := False;
                  elsif Cv.Kind = TOML.TOML_String then
                     declare
                        Mode_Str : constant String := Ada.Characters.Handling.To_Lower (Cv.As_String);
                     begin
                        if Mode_Str = "auto" then
                           Cfg.Color_Mode     := Color_Auto;
                           Cfg.Has_Color_Mode := True;
                        elsif Mode_Str = "always" then
                           Cfg.Color_Mode     := Color_Always;
                           Cfg.Has_Color_Mode := True;
                           Cfg.Use_Colors     := True;
                        elsif Mode_Str = "never" then
                           Cfg.Color_Mode     := Color_Never;
                           Cfg.Has_Color_Mode := True;
                           Cfg.Use_Colors     := False;
                        end if;
                     end;
                  end if;
               end;
            end if;
         end;
      end if;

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

      ChronAda.Archive.Set_Default_Format (ChronAda.Archive.Archive_Tgz);
      ChronAda.Archive.Set_Max_Disk_Mb (0);

      if Root.Has ("file") and then Root.Get ("file").Kind = TOML.TOML_Table then
         Read_File_Section
           (File_Tbl  => Root.Get ("file"),
            Log_Dir   => Log_Dir,
            File_Opts => Cfg.File_Opts);
      end if;

      ChronAda.Safety.Reset_Sensitive_Keys;
      ChronAda.Safety.Set_Auto_Mask (True);
      ChronAda.Safety.Set_Max_Message_Length (ChronAda.Safety.Default_Max_Message_Length);
      ChronAda.Safety.Set_Max_Field_Value_Length (ChronAda.Safety.Default_Max_Field_Value_Length);
      ChronAda.Diagnostics.Set_Hash_Chaining (False);

      if Root.Has ("security") and then Root.Get ("security").Kind = TOML.TOML_Table then
         declare
            Sec_Tbl : constant TOML.TOML_Value := Root.Get ("security");
            Mask_On : Boolean                  := True;
         begin
            Read_Bool (Sec_Tbl, "auto_mask_keys", Mask_On);
            declare
               Hc_On : Boolean := False;
            begin
               Read_Bool (Sec_Tbl, "hash_chaining", Hc_On);
               ChronAda.Diagnostics.Set_Hash_Chaining (Hc_On);
            end;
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

            if Sec_Tbl.Has ("max_field_value_length")
              and then Sec_Tbl.Get ("max_field_value_length").Kind = TOML.TOML_Integer
            then
               declare
                  Raw : constant TOML.Any_Integer := Sec_Tbl.Get ("max_field_value_length").As_Integer;
               begin
                  if Raw >= 0 and then Raw <= TOML.Any_Integer (Natural'Last) then
                     ChronAda.Safety.Set_Max_Field_Value_Length (Natural (Raw));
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

      ChronAda.Limiter.Reset;
      if Root.Has ("throttling") and then Root.Get ("throttling").Kind = TOML.TOML_Table then
         declare
            T_Tbl    : constant TOML.TOML_Value := Root.Get ("throttling");
            Opts     : ChronAda.Limiter.Limiter_Options;
            Async_On : Boolean := False;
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
            if T_Tbl.Has ("async_overflow") and then T_Tbl.Get ("async_overflow").Kind = TOML.TOML_String then
               declare
                  Pol : constant String := Ada.Characters.Handling.To_Lower
                    (T_Tbl.Get ("async_overflow").As_String);
               begin
                  if Pol = "block" then
                     ChronAda.IO.Set_Async_Overflow_Policy (Overflow_Block);
                  elsif Pol = "drop_newest" then
                     ChronAda.IO.Set_Async_Overflow_Policy (Overflow_Drop_Newest);
                  end if;
               end;
            end if;
            if T_Tbl.Has ("flush_interval_ms") and then T_Tbl.Get ("flush_interval_ms").Kind = TOML.TOML_Integer then
               declare
                  Raw : constant TOML.Any_Integer := T_Tbl.Get ("flush_interval_ms").As_Integer;
               begin
                  if Raw >= 0 and then Raw <= TOML.Any_Integer (Natural'Last) then
                     ChronAda.IO.Set_Flush_Interval_Ms (Natural (Raw));
                  end if;
               end;
            end if;
            Read_Bool (T_Tbl, "async_mode", Async_On);
            ChronAda.IO.Set_Async_Mode (Async_On);
         end;
      end if;

      Apply_Baseline (Cfg => Cfg, Log_Dir => To_String (Log_Dir));

      if Root.Has ("branches") then
         Apply_Branches (Root.Get ("branches"));
      end if;

      if Root.Has ("focus") then
         Apply_Focus (Root.Get ("focus"));
      end if;

      if Root.Has ("diagnostics") and then Root.Get ("diagnostics").Kind = TOML.TOML_Table then
         declare
            D_Tbl  : constant TOML.TOML_Value := Root.Get ("diagnostics");
            FR_Cap : Natural  := 0;
            A_Thr  : Natural  := 0;
            A_Win  : Positive := 10_000;
         begin
            if D_Tbl.Has ("flight_recorder_size")
              and then D_Tbl.Get ("flight_recorder_size").Kind = TOML.TOML_Integer
            then
               declare
                  Raw : constant TOML.Any_Integer := D_Tbl.Get ("flight_recorder_size").As_Integer;
               begin
                  if Raw >= 0 and then Raw <= TOML.Any_Integer (Natural'Last) then
                     FR_Cap := Natural (Raw);
                  end if;
               end;
            end if;
            ChronAda.Diagnostics.Configure_Flight_Recorder (FR_Cap);

            if D_Tbl.Has ("alert_threshold")
              and then D_Tbl.Get ("alert_threshold").Kind = TOML.TOML_Integer
            then
               declare
                  Raw : constant TOML.Any_Integer := D_Tbl.Get ("alert_threshold").As_Integer;
               begin
                  if Raw >= 0 and then Raw <= TOML.Any_Integer (Natural'Last) then
                     A_Thr := Natural (Raw);
                  end if;
               end;
            end if;
            if D_Tbl.Has ("alert_window_ms")
              and then D_Tbl.Get ("alert_window_ms").Kind = TOML.TOML_Integer
            then
               declare
                  Raw : constant TOML.Any_Integer := D_Tbl.Get ("alert_window_ms").As_Integer;
               begin
                  if Raw >= 1 and then Raw <= TOML.Any_Integer (Positive'Last) then
                     A_Win := Positive (Raw);
                  end if;
               end;
            end if;
            ChronAda.Diagnostics.Configure_Alert (Threshold => A_Thr, Window_Ms => A_Win);
         end;
      end if;

      ChronAda.Tail_Launcher.Set_Config (Auto_Open => False, Terminal => "");
      if Root.Has ("tail") and then Root.Get ("tail").Kind = TOML.TOML_Table then
         declare
            Tail_Tbl  : constant TOML.TOML_Value := Root.Get ("tail");
            Auto_Open : Boolean          := False;
            Term_Name : Unbounded_String := Null_Unbounded_String;
         begin
            Read_Bool (Tail_Tbl, "auto_open", Auto_Open);
            if Tail_Tbl.Has ("terminal") and then Tail_Tbl.Get ("terminal").Kind = TOML.TOML_String then
               Term_Name := Tail_Tbl.Get ("terminal").As_Unbounded_String;
            end if;
            ChronAda.Tail_Launcher.Set_Config (Auto_Open, To_String (Term_Name));
         end;
      end if;

      Apply_Env_Level;
   end Apply_Parsed_Root;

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
            Custom_Found : Boolean             := False;
            Custom_Level : constant Level_Type :=
              ChronAda.Extensions.Lookup_Level_By_Name (Text, Custom_Found);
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
   --  ŁADOWANIE KONFIGURACJI TOML I HOT-RELOAD
   --  =========================================================================

   procedure Apply_Level_Spec (Spec : in String) is
      Start : Positive := Spec'First;
      Comma : Natural  := 0;
      Stop  : Natural  := 0;
   begin
      if Spec'Length = 0 then
         return;
      end if;

      while Start <= Spec'Last loop
         Comma := Ada.Strings.Fixed.Index (Spec (Start .. Spec'Last), ",");
         Stop  := (if Comma = 0 then Spec'Last else Comma - 1);

         if Stop >= Start then
            declare
               Token : constant String := Ada.Strings.Fixed.Trim (Spec (Start .. Stop), Ada.Strings.Both);
               Eq    : constant Natural := Ada.Strings.Fixed.Index (Token, "=");
               Ok    : Boolean := False;
               Lv    : Level_Type := Level_Info;
            begin
               if Token'Length > 0 then
                  if Eq = 0 then
                     Lv := Parse_Level (Token, Ok);
                     if Ok then
                        ChronAda.Hierarchy.Set_Root_Level (Lv);
                     end if;
                  elsif Eq > Token'First and then Eq < Token'Last then
                     declare
                        Branch : constant String := Ada.Strings.Fixed.Trim
                          (Token (Token'First .. Eq - 1), Ada.Strings.Both);
                        Lv_Str : constant String := Ada.Strings.Fixed.Trim
                          (Token (Eq + 1 .. Token'Last), Ada.Strings.Both);
                     begin
                        Lv := Parse_Level (Lv_Str, Ok);
                        if Ok and then Branch'Length > 0 then
                           ChronAda.Hierarchy.Set_Branch_Level (Branch, Lv);
                        end if;
                     end;
                  end if;
               end if;
            end;
         end if;

         exit when Comma = 0;
         Start := Comma + 1;
      end loop;
   end Apply_Level_Spec;

   procedure Apply_Env_Level is
   begin
      if Ada.Environment_Variables.Exists ("CHRON_LOG_LEVEL") then
         Apply_Level_Spec (Ada.Environment_Variables.Value ("CHRON_LOG_LEVEL"));
      end if;
   exception
      when others =>
         null;
   end Apply_Env_Level;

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

      Apply_Parsed_Root (Result.Value);
      Snapshot_File (Path);
      if ChronAda.Tail_Launcher.Get_Auto_Open
        and then ChronAda.IO.Get_Mode /= Mode_Test
        and then ChronAda.IO.Current_Log_Path'Length > 0
      then
         declare
            Tail_Ok : Boolean := False;
         begin
            ChronAda.Tail_Launcher.Spawn_Tail
              (Log_File => ChronAda.IO.Current_Log_Path,
               Terminal => ChronAda.Tail_Launcher.Get_Terminal,
               Ok       => Tail_Ok);
            pragma Unreferenced (Tail_Ok);
         end;
      end if;
      Ok := True;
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

   function Current_Config_Path return String is
   begin
      return Watch_State.Get_Path;
   end Current_Config_Path;

   procedure Reload_If_Changed
     (Reloaded      : out Boolean;
      Ok            : out Boolean;
      Error_Message : out Ada.Strings.Unbounded.Unbounded_String)
   is
      Path   : constant String := Watch_State.Get_Path;
      Mtime  : Ada.Calendar.Time;
      Size   : Ada.Directories.File_Size;
      Result : TOML.Read_Result;
   begin
      Reloaded      := False;
      Ok            := False;
      Error_Message := Null_Unbounded_String;

      if not Watch_State.Is_Tracked or else Path'Length = 0 then
         Error_Message := To_Unbounded_String ("No config file is currently tracked.");
         return;
      end if;

      if not Ada.Directories.Exists (Path) then
         Error_Message := To_Unbounded_String ("Config file disappeared during hot-reload: " & Path);
         Warn_Message (To_String (Error_Message) & " Keeping active config.");
         return;
      end if;

      Mtime := Ada.Directories.Modification_Time (Path);
      Size  := Ada.Directories.Size (Path);

      if not Watch_State.Has_Changed (Mtime, Size) then
         Ok := True;
         return;
      end if;

      --  Walidacja PRZED podmianą: błąd składni nie psuje działającej konfiguracji.
      Result := TOML.File_IO.Load_File (Path);
      if not Result.Success then
         Error_Message := To_Unbounded_String (TOML.Format_Error (Result));
         Warn_Message
           ("Hot-reload failed for " & Path & " (" & To_String (Error_Message)
            & "). Keeping active config.");
         return;
      end if;

      if Result.Value.Kind /= TOML.TOML_Table then
         Error_Message := To_Unbounded_String ("Root TOML value must be a table.");
         Warn_Message (To_String (Error_Message) & " Keeping active config.");
         return;
      end if;

      Apply_Parsed_Root (Result.Value);
      Watch_State.Save (Path => Path, Mtime => Mtime, Size => Size);
      Reloaded := True;
      Ok       := True;
   exception
      when others =>
         Error_Message := To_Unbounded_String ("Unexpected error during hot-reload: " & Path);
         Warn_Message (To_String (Error_Message) & " Keeping active config.");
   end Reload_If_Changed;

   procedure Reload_If_Changed
     (Reloaded : out Boolean;
      Ok       : out Boolean)
   is
      Ignored : Unbounded_String;
   begin
      Reload_If_Changed (Reloaded => Reloaded, Ok => Ok, Error_Message => Ignored);
   end Reload_If_Changed;

end ChronAda.Config;
