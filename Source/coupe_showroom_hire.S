.intel_syntax noprefix
.text

.globl coupe_showroom_hire_eligibility
.type coupe_showroom_hire_eligibility,@function
coupe_showroom_hire_eligibility:
    /* This store feeds the native Hire label, appearance and action. RAX
       is overwritten before the continuation uses it again. */
    mov byte ptr [rbp+0x7b8], al
    lea rax, [rip+coupe_showroom_row]
    cmp qword ptr [rbp+0x7a8], rax
    jne .Lcontinue
    mov byte ptr [rbp+0x7b8], 0
.Lcontinue:
    jmp coupe_showroom_hire_continue
.size coupe_showroom_hire_eligibility, .-coupe_showroom_hire_eligibility

.section .note.GNU-stack,"",@progbits
