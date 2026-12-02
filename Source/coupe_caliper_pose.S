.intel_syntax noprefix
.section .train_code,"ax",@progbits

# Only our extra pickup wheel pivots set descriptor byte 4, bit 0.
# They keep the native steering and suspension of their matching wheel.
.global coupe_caliper_presented_roll
.type coupe_caliper_presented_roll, @function
coupe_caliper_presented_roll:
    pushfq
    test r15b, 1
    jz .Lpresented_wheel
    cmp byte ptr [rdx + 0x616], 0x0b
    jne .Lpresented_wheel
    pxor xmm1, xmm1
    jmp .Lpresented_store
.Lpresented_wheel:
    movss xmm1, dword ptr [rax]
.Lpresented_store:
    popfq
    movss dword ptr [rbp + 0x100], xmm1
    jmp coupe_caliper_presented_roll_continue
.size coupe_caliper_presented_roll, . - coupe_caliper_presented_roll

.global coupe_caliper_joint_roll
.type coupe_caliper_joint_roll, @function
coupe_caliper_joint_roll:
    pushfq
    bt r8, 32
    jnc .Ljoint_wheel
    cmp byte ptr [rdx + 0x616], 0x0b
    jne .Ljoint_wheel
    pxor xmm6, xmm6
    jmp .Ljoint_done
.Ljoint_wheel:
    movss xmm6, dword ptr [rdx + rax + 0x4cc]
.Ljoint_done:
    popfq
    jmp coupe_caliper_joint_roll_continue
.size coupe_caliper_joint_roll, . - coupe_caliper_joint_roll

.section .note.GNU-stack,"",@progbits
