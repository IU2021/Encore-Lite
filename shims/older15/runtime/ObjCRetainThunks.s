// Catalyst/ARC retains and releases use iOS 16 libobjc register variants; iOS 15.6 only has the base entry points.
.text
.p2align 2

.globl _objc_retain_x1
_objc_retain_x1:
    mov x0, x1
    b _objc_retain

.globl _objc_retain_x2
_objc_retain_x2:
    mov x0, x2
    b _objc_retain

.globl _objc_retain_x3
_objc_retain_x3:
    mov x0, x3
    b _objc_retain

.globl _objc_retain_x4
_objc_retain_x4:
    mov x0, x4
    b _objc_retain

.globl _objc_retain_x5
_objc_retain_x5:
    mov x0, x5
    b _objc_retain

.globl _objc_retain_x6
_objc_retain_x6:
    mov x0, x6
    b _objc_retain

.globl _objc_retain_x7
_objc_retain_x7:
    mov x0, x7
    b _objc_retain

.globl _objc_retain_x8
_objc_retain_x8:
    mov x0, x8
    b _objc_retain

.globl _objc_retain_x9
_objc_retain_x9:
    mov x0, x9
    b _objc_retain

.globl _objc_retain_x10
_objc_retain_x10:
    mov x0, x10
    b _objc_retain

.globl _objc_retain_x11
_objc_retain_x11:
    mov x0, x11
    b _objc_retain

.globl _objc_retain_x19
_objc_retain_x19:
    mov x0, x19
    b _objc_retain

.globl _objc_retain_x20
_objc_retain_x20:
    mov x0, x20
    b _objc_retain

.globl _objc_retain_x21
_objc_retain_x21:
    mov x0, x21
    b _objc_retain

.globl _objc_retain_x22
_objc_retain_x22:
    mov x0, x22
    b _objc_retain

.globl _objc_retain_x23
_objc_retain_x23:
    mov x0, x23
    b _objc_retain

.globl _objc_retain_x24
_objc_retain_x24:
    mov x0, x24
    b _objc_retain

.globl _objc_retain_x25
_objc_retain_x25:
    mov x0, x25
    b _objc_retain

.globl _objc_retain_x26
_objc_retain_x26:
    mov x0, x26
    b _objc_retain

.globl _objc_retain_x27
_objc_retain_x27:
    mov x0, x27
    b _objc_retain

.globl _objc_retain_x28
_objc_retain_x28:
    mov x0, x28
    b _objc_retain

.globl _objc_release_x1
_objc_release_x1:
    mov x0, x1
    b _objc_release

.globl _objc_release_x2
_objc_release_x2:
    mov x0, x2
    b _objc_release

.globl _objc_release_x3
_objc_release_x3:
    mov x0, x3
    b _objc_release

.globl _objc_release_x4
_objc_release_x4:
    mov x0, x4
    b _objc_release

.globl _objc_release_x5
_objc_release_x5:
    mov x0, x5
    b _objc_release

.globl _objc_release_x6
_objc_release_x6:
    mov x0, x6
    b _objc_release

.globl _objc_release_x7
_objc_release_x7:
    mov x0, x7
    b _objc_release

.globl _objc_release_x8
_objc_release_x8:
    mov x0, x8
    b _objc_release

.globl _objc_release_x9
_objc_release_x9:
    mov x0, x9
    b _objc_release

.globl _objc_release_x10
_objc_release_x10:
    mov x0, x10
    b _objc_release

.globl _objc_release_x19
_objc_release_x19:
    mov x0, x19
    b _objc_release

.globl _objc_release_x20
_objc_release_x20:
    mov x0, x20
    b _objc_release

.globl _objc_release_x21
_objc_release_x21:
    mov x0, x21
    b _objc_release

.globl _objc_release_x22
_objc_release_x22:
    mov x0, x22
    b _objc_release

.globl _objc_release_x23
_objc_release_x23:
    mov x0, x23
    b _objc_release

.globl _objc_release_x24
_objc_release_x24:
    mov x0, x24
    b _objc_release

.globl _objc_release_x25
_objc_release_x25:
    mov x0, x25
    b _objc_release

.globl _objc_release_x26
_objc_release_x26:
    mov x0, x26
    b _objc_release

.globl _objc_release_x27
_objc_release_x27:
    mov x0, x27
    b _objc_release

.globl _objc_release_x28
_objc_release_x28:
    mov x0, x28
    b _objc_release

.globl _objc_claimAutoreleasedReturnValue
_objc_claimAutoreleasedReturnValue:
    b _objc_retainAutoreleasedReturnValue
