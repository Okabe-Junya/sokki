// Mach macros and globals that Swift cannot import, or cannot use from concurrent code.
#include <mach/mach.h>
#include <servers/bootstrap.h>
#include <stdbool.h>

static inline mach_port_t cmach_task(void) {
  return mach_task_self();
}

static inline kern_return_t cmach_check_in(const char *_Nonnull service,
                                           mach_port_t *_Nonnull port) {
  return bootstrap_check_in(bootstrap_port, service, port);
}

static inline kern_return_t cmach_look_up(const char *_Nonnull service,
                                          mach_port_t *_Nonnull port) {
  return bootstrap_look_up(bootstrap_port, service, port);
}

static inline mach_msg_bits_t cmach_bits(mach_msg_bits_t remote, mach_msg_bits_t local) {
  return MACH_MSGH_BITS(remote, local);
}

static inline bool cmach_is_complex(mach_msg_bits_t bits) {
  return MACH_MSGH_BITS_IS_COMPLEX(bits);
}

// Asks the kernel to append the sender's audit token to a received message.
static inline mach_msg_option_t cmach_audit_trailer(void) {
  return MACH_RCV_TRAILER_TYPE(MACH_MSG_TRAILER_FORMAT_0) |
         MACH_RCV_TRAILER_ELEMENTS(MACH_RCV_TRAILER_AUDIT);
}
