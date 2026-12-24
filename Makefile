.RECIPEPREFIX = >
CC  := gcc
CXX := g++
OPT := -O3 -march=native
DIR ?= teams
NAMES := $(notdir $(patsubst %/eval.c,%,$(wildcard $(DIR)/*/eval.c)))

# make              -> builds bin/teams/<name> for every teams/<name>/eval.c
# make DIR=optimize -> builds bin/optimize/<name> for the speed challenge
all: $(NAMES:%=bin/$(DIR)/%)

build/engine.o: engine.cpp eval.h chess.hpp
> @mkdir -p build
> $(CXX) -std=c++17 $(OPT) -I. -c engine.cpp -o $@

bin/$(DIR)/%: $(DIR)/%/eval.c build/engine.o eval.h
> @mkdir -p bin/$(DIR)
> $(CC) -std=gnu11 $(OPT) -Wall -Wextra -Werror=discarded-qualifiers -I. -c $< -o build/$(DIR)_$*.o
> $(CXX) build/engine.o build/$(DIR)_$*.o -lm -o $@

# make debug TEAM=alice   -> sanitizer build + check
debug:
> @test -n "$(TEAM)" || (echo "usage: make debug TEAM=<name>"; exit 1)
> @mkdir -p build bin
> $(CC) -std=gnu11 -g -O1 -fsanitize=address,undefined -Wall -Wextra -Werror=discarded-qualifiers -I. -c $(DIR)/$(TEAM)/eval.c -o build/debug_eval.o
> $(CXX) -std=c++17 -g -O1 -fsanitize=address,undefined -DNO_SANDBOX -I. engine.cpp build/debug_eval.o -lm -o bin/debug
> ./bin/debug check

clean:
> rm -rf build bin

.PHONY: all debug clean
