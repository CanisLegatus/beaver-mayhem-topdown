extends RefCounted
## Editor-only rehearsal of the feature flag never unlocks a standard exported APK.
static func enabled()->bool:
 return OS.has_feature("guard_shift_lab") or (OS.has_feature("editor") and "--guard-shift-lab-proof" in OS.get_cmdline_user_args())
