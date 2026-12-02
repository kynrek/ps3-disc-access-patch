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

/* We need a declaration for lv2syscall since it's a macro/function 
 * defined in the ps3dev headers but not in lv2_storage.h. 
 * In a real PS3 environment, <ppu-lv2.h> should provide it. */
extern int lv2syscall(int number, ...);

void probe_syscall_flags(int drive_id, probe_results_t *results) {
    log_info("Starting syscall flag probe on drive %d", drive_id);
    results->successful_flags_count = 0;
    
    // Common flags to test
    int test_flags[] = { O_RDONLY, O_RDWR, O_NONBLOCK, O_DIRECT, 0x00000001, 0x00000002, 0x00000004 };
    int num_tests = sizeof(test_flags) / sizeof(test_flags[0]);

    for (int i = 0; i < num_tests; i++) {
        // lv2syscall is a PS3-specific primitive.
        int fd = lv2syscall(600, drive_id, test_flags[i]);
        if (fd >= 0) {
            log_info("Flag [0x%08X] SUCCESS (fd: %d)", test_flags[i], fd);
            results->successful_flags_count++;
            lv2syscall(601, fd); // close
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
