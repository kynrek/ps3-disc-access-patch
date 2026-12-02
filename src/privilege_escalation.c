#include "privilege_escalation.h"
#include <stdio.h>
#include <stdint.h>

#ifdef __lv2ppu__
/* =========================================================================
 * PS3 PPU Target Implementation (PSL1GHT / LV2)
 * ========================================================================= */
#include <fcntl.h>
#include <ppu-lv2.h>

#ifndef O_DIRECT
#define O_DIRECT 040000
#endif

int probe_storage_open_bypass(const char *device_path) {
    /* Paste your existing lv2syscall(600) brute-force loop here */
    return -1;
}

int probe_privilege_level(void) {
    /* Paste your existing LV2 privilege probe here */
    return 0;
}

#else
/* =========================================================================
 * Host Test Stubs (Compiled when __lv2ppu__ is not defined)
 * ========================================================================= */

int probe_storage_open_bypass(const char *device_path) {
    (void)device_path;
    return -1;
}

int probe_privilege_level(void) {
    return 0;
}

#endif /* __lv2ppu__ */
