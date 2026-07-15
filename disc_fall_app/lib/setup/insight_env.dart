// ============================================================
// insight_env.dart — Microsoft Clarity project id (per-project).
// ============================================================
// [FINGERPRINT] Clarity project id MUST be unique per project.
// Reusing another app's id merges session replays and custom tags
// into the same dashboard and poisons the funnel.
//
// Clarity backend can take up to ~2h to show sessions for a NEW
// project. As long as the SDK logs HTTP 204 heartbeats, data IS
// flowing — do not "fix" a working integration just because the
// dashboard is still "searching".
// ============================================================

const String kClarityProjectId = 'xn1y5wtox6';
