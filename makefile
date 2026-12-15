BIN := build/debug/tag2p5
LINUX_BIN := build/release/linux-x64/tag2p5
SRCS := $(shell find src ext -name '*.odin')

COLLECTIONS := -collection:ext=./ext/

RAY_DIR := $(abspath $(shell odin root)/vendor/raylib/linux)
STATIC_FLAGS := -define:RAYLIB_SHARED=false
STATIC_RAY := $(RAY_DIR)/libraylib.a
ifeq ($(wildcard $(STATIC_RAY)),)
RAY_ARCHIVE := .cache/odin$(RAY_DIR)/libraylib.a
STATIC_RAY := $(RAY_ARCHIVE)
STATIC_FLAGS += -extra-linker-flags:-L.cache/odin
endif

ifeq ($(shell uname -sm),Linux x86_64)
ifneq ($(shell test -L "$(RAY_DIR)/libraylib.so.600" && test ! -e "$(RAY_DIR)/libraylib.so.600" && echo broken),)
DEBUG_RAY := $(STATIC_RAY)
RAY_FLAGS := $(STATIC_FLAGS)
endif
endif

.PHONY: default build release linux windows linux-bin gdb clean

default: build
	./$(BIN)

build: $(BIN)

release linux windows:
	bash scripts/package.sh $@

linux-bin: $(LINUX_BIN)

$(BIN): $(SRCS) makefile $(DEBUG_RAY)
	mkdir -p $(@D)
	odin build src -debug $(COLLECTIONS) $(RAY_FLAGS) -out:$(BIN)

$(LINUX_BIN): $(SRCS) makefile $(STATIC_RAY)
	mkdir -p $(@D)
	odin build src -target:linux_amd64 -o:speed $(COLLECTIONS) $(STATIC_FLAGS) -out:$@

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
