#  =============================================================================
#  PROJECT:          ChronAda Logger
#  AUTHOR:           PyCoder Gabryl
#  EMAIL:            pycoder.gabryl@gmail.com
#  GITHUB:           https://github.com/PyCoder-Gabryl
#  LICENSE:          Apache License 2.0
#  -----------------------------------------------------------------------------
#  DESCRIPTION:      Lokalne cele Makefile specyficzne dla projektu ChronAda.
#  -----------------------------------------------------------------------------
#  PATH:             project.mk
#  CREATED:          2026-12-27
#  =============================================================================

EXAMPLE_GPR := examples/examples.gpr
EXAMPLE_BIN := examples/bin/basic_demo

## build-example: Kompiluje program demonstracyjny (examples/basic_demo.adb)
build-example:
	$(call print_banner,make build-example)
	@printf "$(C_BLUE)==> Kompilacja programu przykładowego (examples/basic_demo)...$(C_RESET)\n"
	@alr exec gprbuild -- -p -P $(EXAMPLE_GPR) -j0
	@printf "$(C_GREEN)==> Program przykładowy zbudowany: $(EXAMPLE_BIN)$(C_RESET)\n"

## run-example: Kompiluje i uruchamia program demonstracyjny ChronAda
run-example: build-example
	@printf "$(C_BLUE)==> Uruchamianie programu przykładowego ($(EXAMPLE_BIN))...$(C_RESET)\n"
	@./$(EXAMPLE_BIN)

.PHONY: build-example run-example
