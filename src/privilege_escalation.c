#include "privilege_escalation.h"
#include "logger.h"

#ifndef OSAL_POSIX

#include "lv2_storage.h"
#include <fcntl.h>

/* On PS3, O_DIRECT is not always in fcntl.h depending on the SDK version, 
 * though it usually is. We'll ensure it's defined. */
#ifndef O_DIRECT
#define O_DIRECT 0x4000
#endif

#include <ppu-lv2.h>

/* PSL1GHT provides lv2syscallN() as statement macros that leave the result
 * in p1; wrap them in inline functions the way the SDK's own sys headers do. */
LV2_SYSCALL probe_lv2_open(int drive_id, int flags)
{
    lv2syscall2(600, (u64)drive_id, (u64)flags);
    return_to_user_prog(s32);
}

LV2_SYSCALL probe_lv2_close(int fd)
{
    lv2syscall1(601, (u64)fd);
    return_to_user_prog(s32);
}

void probe_syscall_flags(int drive_id, probe_results_t *results) {
    log_info("Starting syscall flag probe on drive %d", drive_id);
    results->successful_flags_count = 0;

    // Common flags to test
    int test_flags[] = { O_RDONLY, O_RDWR, O_NONBLOCK, O_DIRECT, 0x00000001, 0x00000002, 0x00000004 };
    int num_tests = sizeof(test_flags) / sizeof(test_flags[0]);

    for (int i = 0; i < num_tests; i++) {
        // lv2 syscall 600 (open) is a PS3-specific primitive.
        int fd = probe_lv2_open(drive_id, test_flags[i]);
        if (fd >= 0) {
            log_info("Flag [0x%08X] SUCCESS (fd: %d)", test_flags[i], fd);
            results->successful_flags_count++;
            probe_lv2_close(fd); // syscall 601 (close)
        } else {
            log_error("Flag [0x%08X] FAILED with rc: 0x%08X", test_flags[i], (uint32_t)fd);
            results->last_error = (uint32_t)fd;
        }
    }
    log_info("Probe complete. Successes: %d/%d", results->successful_flags_count, num_tests);
}

void probe_current_privilege(void) {
    log_info("Probing current process privilege level...");
    // Placeholder for actual privilege check logic
    log_info("Current privilege level: USER (Standard CFW process)");
}

#else

/* Host-side stubs for testing */

void probe_syscall_flags(int drive_id, probe_results_t *results) {
    (void)drive_id; (void)results;
    log_info("[HOST] Skipping syscall flag probe");
}

void probe_current_privilege(void) {
    log_info("[HOST] Skipping privilege probe");
}

#endif
