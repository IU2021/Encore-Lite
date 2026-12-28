#pragma once
// iOS 15.4.1 target (19E258, iPhone14,3; the minor version is the gate): one library for the first RootHide target.
static const char *const kProvided15[] = {
    "/usr/lib/EncoreApps16.dylib",
};
static const ELSystem kSystem15 = {
    .major = 15, .oldestMinor = 4, .newestMinor = 4, .byMinor = true,
    .provided = kProvided15, .providedCount = sizeof kProvided15 / sizeof *kProvided15,
    .runtimeHooks = "", .fromOriginals = true, .uikit = false, .packs = false, .arriveLate = false,
    .capabilities = ELCapPatch | ELCapAutomatic | ELCapLaunchGating,
};
