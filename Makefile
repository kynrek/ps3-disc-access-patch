
# Makefile for ps3-disc-access-patch

ifeq ($(OSAL_POSIX), 1)
    # Host build for testing
    CC = gcc
    CFLAGS = -DOSAL_POSIX -Iinclude
    TARGET = ps3_ripper_host
else
    # PS3 build
    PSL1GHT ?= $(PS3DEV)/psl1ght
    export PSL1GHT
    CC = ppu-gcc
    CFLAGS = -Iinclude -I$(PS3DEV)/ppu/include
    TARGET = ps3_ripper.self
endif

SRCS = src/kernel_patch.c
OBJS = $(SRCS:.c=.o)

all: $(TARGET)

$(TARGET): $(OBJS)
	$(CC) $(CFLAGS) -o $@ $^

%.o: %.c
	$(CC) $(CFLAGS) -c $< -o $@

clean:
	rm -f $(OBJS) $(TARGET)
