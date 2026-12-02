
# Makefile for ps3-disc-access-patch

PS3DEV  ?= /home/kynrek/ps3dev
PSL1GHT ?= $(PS3DEV)/psl1ght
export PSL1GHT
export PATH := $(PS3DEV)/bin:$(PS3DEV)/ppu/bin:$(PS3DEV)/spu/bin:$(PATH)

ifeq ($(OSAL_POSIX), 1)
	CC = gcc
	CFLAGS = -Wall -Wextra -DOSAL_POSIX -Iinclude
	TARGET = ps3_ripper_host
	SRCS = src/kernel_patch.c
else
	CC = ppu-gcc
	CFLAGS = -Wall -Wextra -Iinclude -I$(PS3DEV)/ppu/include
	TARGET = kernel_patch.elf
	SRCS = src/kernel_patch.c src/privilege_escalation.c
endif

OBJS = $(SRCS:.c=.o)

.PHONY: all self run clean

all: $(TARGET)

$(TARGET): $(OBJS)
	$(CC) $(CFLAGS) -o $@ $^

%.o: %.c
	$(CC) $(CFLAGS) -c $< -o $@

# Signed SELF for PS3LOAD (same sprxlinker + make_self path as PSL1GHT ppu_rules).
self: kernel_patch.self

kernel_patch.self: kernel_patch.elf
	mkdir -p build
	ppu-strip $< -o build/kernel_patch.elf
	sprxlinker build/kernel_patch.elf
	make_self build/kernel_patch.elf $@
	fself build/kernel_patch.elf kernel_patch.fake.self

run: kernel_patch.self
	bash scripts/run_on_ps3.sh $(CURDIR)/kernel_patch.self

clean:
	rm -f $(OBJS) kernel_patch.elf kernel_patch.self kernel_patch.fake.self ps3_ripper.self ps3_ripper_host
	rm -f build/kernel_patch.elf
