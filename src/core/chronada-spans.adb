--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja spanów RAII z zegarem monotonicznym
--                    Ada.Real_Time oraz bezpiecznym Finalize.
--  ============================================================================
--  PATH:             src/core/chronada-spans.adb
--  CREATED:          2026-12-30
--  ============================================================================

with ChronAda.IO;

package body ChronAda.Spans is
   pragma SPARK_Mode (Off);

   use Ada.Strings.Unbounded;
   use type Ada.Real_Time.Time;

   --  Deklaracje zapowiadające procedur pomocniczych wymagane przez -gnatys.
   function Format_Duration_Ms (Elapsed : in Duration) return String;
   function Pad_2 (Value : in Natural) return String;
   procedure Emit_End
     (Self   : in out Span_Type;
      Fields : in     Field_Array);

   function Pad_2 (Value : in Natural) return String is
      Img : constant String := Natural'Image (Value mod 100);
      Raw : constant String := Img (Img'First + 1 .. Img'Last);
   begin
      if Raw'Length = 1 then
         return "0" & Raw;
      else
         return Raw;
      end if;
   end Pad_2;

   function Format_Duration_Ms (Elapsed : in Duration) return String is
      Safe_Dur : constant Duration := (if Elapsed < 0.0 then 0.0 else Elapsed);
      Ms_Val   : constant Long_Float := Long_Float (Safe_Dur) * 1_000.0;
      Whole_Ms : constant Long_Long_Integer := Long_Long_Integer (Long_Float'Truncation (Ms_Val));
      Frac_Val : constant Natural := Natural (Long_Float'Truncation ((Ms_Val - Long_Float (Whole_Ms)) * 100.0));
      Img      : constant String := Long_Long_Integer'Image (Whole_Ms);
   begin
      return Img (Img'First + 1 .. Img'Last) & "." & Pad_2 (Frac_Val);
   end Format_Duration_Ms;

   procedure Emit_End
     (Self   : in out Span_Type;
      Fields : in     Field_Array)
   is
      Elapsed     : constant Duration := Ada.Real_Time.To_Duration (Ada.Real_Time.Clock - Self.Started_At);
      Span_Name   : constant String   := To_String (Self.Name);
      Base_Fields : constant Field_Array :=
        [KV ("span", Span_Name),
         KV ("duration_ms", Format_Duration_Ms (Elapsed))];
      All_Fields  : Field_Array (1 .. Base_Fields'Length + Fields'Length);
   begin
      Self.Closed := True;
      All_Fields (1 .. Base_Fields'Length) := Base_Fields;
      if Fields'Length > 0 then
         All_Fields (Base_Fields'Length + 1 .. All_Fields'Last) := Fields;
      end if;

      ChronAda.IO.Write_Entry
        (Level       => Self.Level,
         Message     => "Span finished: " & Span_Name,
         Fields      => All_Fields,
         Logger_Name => To_String (Self.Logger_Name));
   end Emit_End;

   function Start_Span
     (Name        : in String;
      Level       : in Level_Type := Level_Debug;
      Log_Start   : in Boolean    := False;
      Logger_Name : in String     := "") return Span_Type is
   begin
      return Result : Span_Type do
         Result.Name        := To_Unbounded_String (Name);
         Result.Logger_Name := To_Unbounded_String (Logger_Name);
         Result.Level       := Level;
         Result.Started_At  := Ada.Real_Time.Clock;
         Result.Closed      := False;

         if Log_Start then
            ChronAda.IO.Write_Entry
              (Level       => Level,
               Message     => "Span started: " & Name,
               Fields      => Field_Array'[1 => KV ("span", Name)],
               Logger_Name => Logger_Name);
         end if;
      end return;
   end Start_Span;

   function Start_Span
     (Logger    : in Logger_Type;
      Name      : in String;
      Level     : in Level_Type := Level_Debug;
      Log_Start : in Boolean    := False) return Span_Type is
   begin
      return Start_Span
        (Name        => Name,
         Level       => Level,
         Log_Start   => Log_Start,
         Logger_Name => Name_Of (Logger));
   end Start_Span;

   procedure Finish
     (Self   : in out Span_Type;
      Fields : in     Field_Array := No_Fields) is
   begin
      if not Self.Closed then
         Emit_End (Self, Fields);
      end if;
   end Finish;

   overriding procedure Finalize (Self : in out Span_Type) is
   begin
      if not Self.Closed then
         Emit_End (Self, No_Fields);
      end if;
   exception
      --  Finalize nigdy nie może zamaskować oryginalnego wyjątku z bloku klienta.
      when others =>
         null;
   end Finalize;

end ChronAda.Spans;
