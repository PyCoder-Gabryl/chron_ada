--  ============================================================================
--  PROJECT:          ChronAda Logger
--  AUTHOR:           PyCoder Gabryl
--  EMAIL:            pycoder.gabryl@gmail.com
--  GITHUB:           https://github.com/PyCoder-Gabryl
--  LICENSE:          Apache License 2.0
--  ============================================================================
--  DESCRIPTION:      Gotowy skrócony alias pakietu ChronAda (Log.Info, Log.Warn,
--                    Log.Error itd.). Pozwala używać "with Log;" bezpośrednio
--                    bez ręcznego deklarowania "package Log renames ChronAda;".
--                    Uwaga: w projektach posiadających własny pakiet Log należy
--                    używać bezpośrednio "with ChronAda;" i własnego aliasu.
--  ============================================================================
--  PATH:             src/log.ads
--  CREATED:          2026-12-27
--  ============================================================================

with ChronAda;

package Log renames ChronAda;
