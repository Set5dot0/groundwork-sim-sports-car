.intel_syntax noprefix
.section .text,"ax",@progbits
.global coupe_caliper_rig
.hidden coupe_spawn_caliper

coupe_caliper_rig:
    mov [rbp + 0x9a0], rdi
    pushfq
    cmp byte ptr [rbp + 0xb10], 1
    jne .Lkeep_wheel
    cmp qword ptr [rbp + 0x9b0], 4
    ja .Lkeep_wheel

    push rax
    push rcx
    push rdx
    push r8
    push r9
    push r10
    push r11
    sub rsp, 0x80
    movaps [rsp + 0x20], xmm0
    movaps [rsp + 0x30], xmm1
    movaps [rsp + 0x40], xmm2
    movaps [rsp + 0x50], xmm3
    movaps [rsp + 0x60], xmm4
    movaps [rsp + 0x70], xmm5
    mov rcx, rbp
    call coupe_spawn_caliper
    movaps xmm0, [rsp + 0x20]
    movaps xmm1, [rsp + 0x30]
    movaps xmm2, [rsp + 0x40]
    movaps xmm3, [rsp + 0x50]
    movaps xmm4, [rsp + 0x60]
    movaps xmm5, [rsp + 0x70]
    add rsp, 0x80
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdx
    pop rcx
    pop rax
.Lkeep_wheel:
    popfq
    jmp coupe_caliper_rig_resume

.section .note.GNU-stack,"",@progbits
