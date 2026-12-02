.intel_syntax noprefix
.section .train_code,"ax",@progbits
.global coupe_detail_header, coupe_detail_label

# Override only the selected product at the final dealer text setup.  The
# row's group and subtype survive whether the native UI uses a copied row or
# the registered descriptor.  Other products keep the native string slice.
.macro DEALER_LABEL name, continuation
\name:
    pushfq
    push rax
    mov rax, qword ptr [rbp + 0x7a8]
    test rax, rax
    je .Lresume_\@
    cmp word ptr [rax + 0x34], 0x0200
    jne .Lresume_\@
    lea r8, [rip + .Lname]
    mov r9d, .Lname_end - .Lname
.Lresume_\@:
    pop rax
    popfq
    movdqa xmm0, [rip + coupe_detail_stock_style]
    jmp \continuation
.endm

DEALER_LABEL coupe_detail_header, coupe_detail_header_resume
DEALER_LABEL coupe_detail_label, coupe_detail_label_resume

.Lname:
    .ascii "Orange Lambo"
.Lname_end:
.section .note.GNU-stack,"",@progbits
