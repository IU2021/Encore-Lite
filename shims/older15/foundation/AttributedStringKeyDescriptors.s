// Protocol requirement descriptors for the three AttributedStringKey requirements added in iOS 16.
// iOS 15.6's Foundation protocol has no slots for them: a client's resilient witness table lists
// {requirement descriptor, witness}, and the runtime skips an entry whose descriptor is NULL but
// aborts ("out-of-bounds requirement descriptor") for a non-NULL address outside the protocol's
// own requirement array. Export them as absolute NULL, like shims/missing/runtime/Descriptors.s.
.globl _$s10Foundation19AttributedStringKeyP13runBoundariesAA0bC0V012AttributeRunF0OSgvgZTq
_$s10Foundation19AttributedStringKeyP13runBoundariesAA0bC0V012AttributeRunF0OSgvgZTq = 0

.globl _$s10Foundation19AttributedStringKeyP20inheritedByAddedTextSbvgZTq
_$s10Foundation19AttributedStringKeyP20inheritedByAddedTextSbvgZTq = 0

.globl _$s10Foundation19AttributedStringKeyP22invalidationConditionsShyAA0bC0V30AttributeInvalidationConditionVGSgvgZTq
_$s10Foundation19AttributedStringKeyP22invalidationConditionsShyAA0bC0V30AttributeInvalidationConditionVGSgvgZTq = 0
