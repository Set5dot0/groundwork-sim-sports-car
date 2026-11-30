.intel_syntax noprefix
.section .train_code,"ax",@progbits
.global coupe_detail_header, coupe_detail_label
.hidden coupe_showroom_row

.macro DEALER_LABEL name, stock_continuation, custom_continuation
\name:
    pushfq
    lea rcx, [rip + coupe_showroom_row]
    cmp qword ptr [rbp + 0x7a8], rcx
    jne .Lstock_\@
    popfq
    lea r8, [rip + .Lname]
    mov r9d, .Lname_end - .Lname
    lea rcx, [rbp + 0x340]
    jmp \custom_continuation
.Lstock_\@:
    popfq
    lea rcx, [rip + coupe_stock_dealer_names]
    jmp \stock_continuation
.endm

DEALER_LABEL coupe_detail_header, coupe_detail_header_stock, coupe_detail_header_custom
DEALER_LABEL coupe_detail_label, coupe_detail_label_stock, coupe_detail_label_custom

.Lname:
    .ascii "Orange Road Coupe"
.Lname_end:
.section .note.GNU-stack,"",@progbits
