#ifndef DIFF_THERAPY_RATTLE_H
#define DIFF_THERAPY_RATTLE_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/*
 * Classify a single line (without trailing newline) as a git diff3 conflict marker.
 *
 * Returns:
 *   0 = normal content line
 *   1 = ours marker   ("^<<<<<<< ")
 *   2 = base marker   ("^||||||| ")
 *   3 = delimiter     ("^=======$")
 *   4 = theirs marker ("^>>>>>>> ")
 *
 * Preconditions:
 *   - line_ptr must be valid for line_len bytes (may be non-NULL empty slice when line_len == 0).
 */
uint32_t diff_therapy_rattle_classify_base(const uint8_t *line_ptr, size_t line_len);
uint32_t diff_therapy_rattle_classify_opt(const uint8_t *line_ptr, size_t line_len);

#ifdef __cplusplus
}
#endif

#endif /* DIFF_THERAPY_RATTLE_H */
