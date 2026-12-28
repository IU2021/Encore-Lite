#pragma once
// What the shared hooks, patcher and control app may do on the running system.
#include "System.h"
#include <string.h>

static inline bool ELCapabilityEnabled(uint32_t capability) {
    const ELSystem *here = ELSystemHere();
    return here && (here->capabilities & capability) == capability;
}

// Exact bundle identifier and CFBundleVersion pairs allowed as iOS 15.6 trials. Default deny; the fixture is separate below.
typedef struct {
    const char *identifier;
    const char *version;
} ELTrial;
static const ELTrial kTrials15[] = {
    {"com.finalwire.aida64", "1117"},
};
static const size_t kTrials15Count = sizeof kTrials15 / sizeof *kTrials15;

static inline bool ELFixtureBundle(NSString *identifier) {
    return [identifier isEqual:@"dev.px86.encorecompatpatched"];
}
static inline bool ELTrialAllowed(NSString *identifier, NSString *version) {
    if (ELFixtureBundle(identifier)) return YES;
    if (![identifier isKindOfClass:NSString.class] || ![version isKindOfClass:NSString.class]) return NO;
    const char *id = identifier.UTF8String, *ver = version.UTF8String;
    for (size_t i = 0; i < kTrials15Count; i++)
        if (!strcmp(id, kTrials15[i].identifier) && !strcmp(ver, kTrials15[i].version)) return YES;
    return NO;
}
// The iOS 15.6 milestone accepts the verified fixture and exact trial builds; iOS 16/17 keep their normal app handling.
static inline bool ELBundleAllowed(NSString *identifier, NSString *version) {
    const ELSystem *here = ELSystemHere();
    if (!here) return false;
    return here->major == 15 ? ELTrialAllowed(identifier, version) : YES;
}
