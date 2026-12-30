--  ============================================================================
--  PROJECT:          chron_ada
--  AUTHOR:           PyCoder Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Implementacja czystej logiki krytycznej weryfikowanej
--                    przez GNATprove na poziomach L1 i L2 (AoRTE).
--  ============================================================================
--  PATH:             src/core/chronada-pure.adb
--  CREATED:          2026-12-30
--  ============================================================================

package body ChronAda.Pure is
   pragma SPARK_Mode (On);

   function Clamp_Level (Value : in Integer) return Level_Type is
   begin
      if Value < Integer (Level_Type'First) then
         return Level_Type'First;
      elsif Value > Integer (Level_Type'Last) then
         return Level_Type'Last;
      else
         return Level_Type (Value);
      end if;
   end Clamp_Level;

   function Should_Emit_Basic
     (Focused          : in Boolean;
      In_Focus_Subtree : in Boolean;
      Allow_Critical   : in Boolean;
      Muted            : in Boolean;
      Level            : in Level_Type;
      Min_Level        : in Level_Type) return Boolean is
   begin
      if Focused and then not In_Focus_Subtree then
         if not (Allow_Critical and then Level >= Level_Critical) then
            return False;
         end if;
      end if;

      if Muted then
         return False;
      end if;

      return Level >= Min_Level;
   end Should_Emit_Basic;

   function Is_UTF8_Continuation (Ch : in Character) return Boolean is
   begin
      return Character'Pos (Ch) in 128 .. 191;
   end Is_UTF8_Continuation;

   function Safe_UTF8_Cut
     (Text     : in String;
      Last_Idx : in Natural) return Natural
   is
      Idx : Natural := Last_Idx;
   begin
      if Idx < Text'Last and then Is_UTF8_Continuation (Text (Idx + 1)) then
         while Idx >= Text'First and then Is_UTF8_Continuation (Text (Idx)) loop
            pragma Loop_Invariant (Idx >= Text'First and then Idx <= Last_Idx);
            pragma Loop_Variant (Decreases => Idx);
            Idx := Idx - 1;
         end loop;

         if Idx >= Text'First and then Character'Pos (Text (Idx)) >= 192 then
            Idx := Idx - 1;
         end if;
      end if;

      return Idx;
   end Safe_UTF8_Cut;

end ChronAda.Pure;
