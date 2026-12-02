# Makefile for PS3 Disc Access Kernel Patch & Host Ripper POC
# Note: Requires PSL1GHT / PS3 Toolchain for PPU target (default),
# or standard GCC for host build (make OSAL_POSIX=1).

PS3DEV ?= /usr/local/ps3dev
PSL1GHT ?= $(PS3DEV)/psl1ght

export PATH := $(PATH):$(PS3DEV)/bin:$(PS3DEV)/ppu/bin:$(PSL1GHT)/bin

ALL_SRCS := $(wildcard src/*.c)
PS3_ONLY_SRCS := src/privilege_escalation.c

ifeq ($(OSAL_POSIX), 1)
	CC = gcc
	CFLAGS = -Wall -Wextra -DOSAL_POSIX -Iinclude
	TARGET = ps3_ripper_host
	SRCS = $(filter-out $(PS3_ONLY_SRCS), $(ALL_SRCS))
else
	CC = ppu-gcc
	CFLAGS = -Wall -Wextra -Iinclude -I$(PS3DEV)/ppu/include
	TARGET = kernel_patch.elf
	SRCS = $(ALL_SRCS)
endif

OBJS = $(SRCS:.c=.o)

all: $(TARGET)

$(TARGET): $(OBJS)
	$(CC) $(CFLAGS) -o $@ $^

%.o: %.c
	$(CC) $(CFLAGS) -c $< -o $@

clean:
	rm -f src/*.o kernel_patch.elf kernel_patch.self kernel_patch.fake.self ps3_ripper.self ps3_ripper_host
	rm -f build/kernel_patch.elf

# Optional: Convert ELF to SELF (Signed ELF) for retail/CFW execution
self: $(TARGET)
	sprxlinker $(TARGET)
	make_self $(TARGET) kernel_patch.self

.PHONY: all clean self
