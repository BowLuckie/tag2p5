BIN  := build/main
SRCS := $(shell find src -name '*.odin')

COLLECTIONS := -collection:ext=./ext/

RAY_DIR := $(shell odin root)/vendor/raylib/linux
ifeq ($(shell uname -sm),Linux x86_64)
ifneq ($(shell test -L "$(RAY_DIR)/libraylib.so.600" && test ! -e "$(RAY_DIR)/libraylib.so.600" && echo broken),)
RAY_ARCHIVE := .cache/odin$(RAY_DIR)/libraylib.a
RAY_FLAGS := -define:RAYLIB_SHARED=false -extra-linker-flags:-L.cache/odin
endif
endif

.PHONY: default build gdb clean

default: build
	./$(BIN)

build: $(BIN)

$(BIN): $(SRCS) makefile $(RAY_ARCHIVE)
	mkdir -p build
	odin build src -debug $(COLLECTIONS) $(RAY_FLAGS) -out:$(BIN)

ifdef RAY_ARCHIVE
$(RAY_ARCHIVE):
	mkdir -p $(@D)
	curl -fsSL https://media.githubusercontent.com/media/odin-lang/Odin/dev-2026-10/vendor/raylib/linux/libraylib.a -o $@.tmp
	echo "1199fb5be52a663c099ed42eae5eabba83754ca9a8d7f82e1514ae4d6623874b  $@.tmp" | sha256sum -c -
	mv $@.tmp $@
endif

gdb: build
	gdb ./$(BIN)

clean:
	rm -rf build
