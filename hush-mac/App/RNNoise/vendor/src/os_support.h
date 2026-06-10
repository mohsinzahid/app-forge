/* Shim: rnnoise 0.2's vec_neon.h includes Opus's "os_support.h", but the file
   is not shipped in the release tarball (x86 builds never include the NEON
   path, so the release shipped broken for ARM). This provides the standard
   Opus buffer macros the NEON code uses, without modifying vendored sources. */
#ifndef OS_SUPPORT_H
#define OS_SUPPORT_H

#include <string.h>

/* Copy n elements from src to dst. The 0* term provides a compile-time
   type-compatibility check between src and dst, as in upstream Opus. */
#define OPUS_COPY(dst, src, n) (memcpy((dst), (src), (n)*sizeof(*(dst)) + 0*((dst)-(src))))
#define OPUS_MOVE(dst, src, n) (memmove((dst), (src), (n)*sizeof(*(dst)) + 0*((dst)-(src))))
#define OPUS_CLEAR(dst, n) (memset((dst), 0, (n)*sizeof(*(dst))))

#endif /* OS_SUPPORT_H */
