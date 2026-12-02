#ifndef PRIVILEGE_ESCALATION_H
#define PRIVILEGE_ESCALATION_H

#ifdef __cplusplus
extern "C" {
#endif

/**
 * Brute-forces LV2 storage-open (syscall 600) flags to bypass
 * 0x80010505 access restrictions on movie discs.
 *
 * Returns a valid device handle / status on PS3 hardware, or -1 on host builds.
 */
int probe_storage_open_bypass(const char *device_path);

/**
 * Probes the current LV2 execution privilege level.
 *
 * Returns the detected privilege level on PS3 hardware, or 0 on host builds.
 */
int probe_privilege_level(void);

#ifdef __cplusplus
}
#endif

#endif /* PRIVILEGE_ESCALATION_H */
