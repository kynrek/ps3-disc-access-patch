# Makefile for PS3 Disc Access Kernel Patch & Host Ripper POC
# Note: Requires PSL1GHT / PS3 Toolchain for PPU target (default),
# or standard GCC for host build (make OSAL_POSIX=1).

PS3DEV ?= /usr/local/ps3dev
PSL1GHT ?= $(PS3DEV)/psl1ght

export PATH := $(PATH):$(PS3DEV)/bin:$(PS3DEV)/ppu/bin:$(PSL1GHT)/bin

ALL_SRCS := $(wildcard src/*.c)
# PS3 app shell and platform modules: not part of the host build.
PS3_ONLY_SRCS := src/privilege_escalation.c src/main.c src/screen.c src/disc_scanner.c

ifeq ($(OSAL_POSIX), 1)
	CC = gcc
	CFLAGS = -Wall -Wextra -DOSAL_POSIX -Iinclude
	# No main() in the host build (the app entry point is PS3-only), so the
	# portable modules are archived for unit tests to link against.
	TARGET = build/host/libps3ripper_host.a
	SRCS = $(filter-out $(PS3_ONLY_SRCS), $(ALL_SRCS))
else
	CC = ppu-gcc
	CFLAGS = -Wall -Wextra -Iinclude -I$(PS3DEV)/ppu/include
	# PSL1GHT libraries: rsx/gcm (screen), sysutil (disc/video), sysfs (free space), net (streamer),
	# sysmodule, io (pad/disc), lv2 (sysfs/thread/process), then libc.
	LIBS = -lsysmodule -lrsx -lgcm_sys -lsysutil -lsysfs -lio -lnet -llv2 -lc
	TARGET = kernel_patch.elf
	SRCS = $(ALL_SRCS)
endif

# Object files live in a per-mode directory so host (x86) and PS3 (PPU)
# objects never mix; a stale PPU .o would otherwise break the host link.
MODE_DIR = $(if $(OSAL_POSIX),host,ps3)
OBJDIR = build/$(MODE_DIR)
OBJS = $(patsubst src/%.c,$(OBJDIR)/%.o,$(SRCS))

all: $(TARGET)

ifeq ($(OSAL_POSIX), 1)
$(TARGET): $(OBJS)
	ar rcs $@ $^
else
$(TARGET): $(OBJS)
	$(CC) $(CFLAGS) -o $@ $^ $(LIBS)
endif

$(OBJDIR)/%.o: src/%.c | $(OBJDIR)
	$(CC) $(CFLAGS) -c $< -o $@

$(OBJDIR):
	mkdir -p $@

# ---------------------------------------------------------------- host tests
# Unit and end-to-end tests on Linux (gcc, -DOSAL_POSIX). No PS3 toolchain needed.
HOSTCC     ?= gcc
HOSTCFLAGS  = -O2 -Wall -Wextra -DOSAL_POSIX -Iinclude
HOST_SRCS   = src/pipeline.c src/local_store.c src/logger.c
E2E_SRCS    = $(HOST_SRCS) src/ripper.c src/disc_reader.c src/decryptor.c src/probe.c src/sha256.c \
              src/privilege_escalation.c \
              tests/stub_streamer.c

test:
	mkdir -p build
	$(HOSTCC) $(HOSTCFLAGS) $(HOST_SRCS) tests/pipeline_host_test.c -lpthread -o build/pipeline_host_test
	$(HOSTCC) $(HOSTCFLAGS) src/logger.c tests/logger_host_test.c -lpthread -o build/logger_host_test
	$(HOSTCC) $(HOSTCFLAGS) $(E2E_SRCS) tests/rip_e2e_host_test.c -lpthread -o build/rip_e2e_host_test
	./build/pipeline_host_test
	./build/logger_host_test
	./build/rip_e2e_host_test

clean:
	rm -rf build
	rm -f src/*.o kernel_patch.elf kernel_patch.self kernel_patch.fake.self ps3_ripper.self ps3_ripper_host

# Optional: Convert ELF to SELF (Signed ELF) for retail/CFW execution
self: $(TARGET)
	sprxlinker $(TARGET)
	make_self $(TARGET) kernel_patch.self

.PHONY: all clean self test
