.intel_syntax noprefix

.section .train_code,"ax",@progbits

# The PU-44 graphics builder has the vehicle's loaded GLB name map, but no
# simulation machine ID. Look for the coupe's mesh marker in that local map.
# Input: RCX = root, RDX = height. RAX = boolean. Other registers preserved.
.type coupe_visual_model_matches, @function
coupe_visual_model_matches:
    push rcx
    push rdx
    push r8
    push r9
    push r10
    push r11
    push r12
    push rsi
    push rdi
    test rcx, rcx
    je .Lno_marker
    lea r11, [rip + .Lmarker]
.Lnode:
    movzx r8d, word ptr [rcx + 0x16a]
    xor r9d, r9d
    lea rdi, [rcx + 0x08]
.Lentry:
    cmp r9d, r8d
    jae .Lchild
    mov rsi, qword ptr [rdi + 0x08]
    mov r10, qword ptr [rdi + 0x10]
    xor eax, eax
.Lcompare:
    cmp rax, .Lmarker_end - .Lmarker
    je .Lmarker_ended
    cmp rax, r10
    jae .Lnext
    mov r12b, byte ptr [rsi + rax]
    cmp r12b, byte ptr [r11 + rax]
    jb .Lnext
    ja .Lchild
    inc rax
    jmp .Lcompare
.Lmarker_ended:
    cmp rax, r10
    jne .Lchild
    mov eax, 1
    jmp .Lmatch_done
.Lnext:
    inc r9d
    add rdi, 0x18
    jmp .Lentry
.Lchild:
    test rdx, rdx
    je .Lno_marker
    dec rdx
    mov rcx, qword ptr [rcx + r9*8 + 0x170]
    test rcx, rcx
    jne .Lnode
.Lno_marker:
    xor eax, eax
.Lmatch_done:
    pop rdi
    pop rsi
    pop r12
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdx
    pop rcx
    ret
.size coupe_visual_model_matches, . - coupe_visual_model_matches

.global coupe_hitch_visuals
.type coupe_hitch_visuals, @function
coupe_hitch_visuals:
    push rax
    push rcx
    push rdx
    mov rcx, qword ptr [rbp + 0x990]
    mov rdx, qword ptr [rbp + 0x970]
    sub rsp, 0x28
    call coupe_visual_model_matches
    add rsp, 0x28
    # The last eight bytes of the allocated frame are alignment padding.
    mov byte ptr [rbp + 0xb10], al
    pop rdx
    pop rcx
    pop rax
    cmp byte ptr [rbp + 0xb10], 0
    jne .Lskip_hitch
    mov r15, qword ptr [rbp + 0x948]
    jmp coupe_hitch_visuals_stock
.Lskip_hitch:
    lea r15, [rbp + 0x380]
    movaps xmm6, xmmword ptr [rip + coupe_visuals_identity_rotation]
    jmp coupe_hitch_visuals_finish
.size coupe_hitch_visuals, . - coupe_hitch_visuals

.global coupe_wheel_visual_centres
.type coupe_wheel_visual_centres, @function
coupe_wheel_visual_centres:
    cmp byte ptr [rbp + 0xb10], 0
    je .Lwheel_centres_done
    # X/Y/Z in each 32-byte descriptor match the GLB and suspension geometry.
    mov rax, qword ptr [rip + .Lfront_left]
    mov qword ptr [rbp + 0x394], rax
    mov eax, dword ptr [rip + .Lfront_left + 8]
    mov dword ptr [rbp + 0x39c], eax
    mov rax, qword ptr [rip + .Lfront_right]
    mov qword ptr [rbp + 0x3b4], rax
    mov eax, dword ptr [rip + .Lfront_right + 8]
    mov dword ptr [rbp + 0x3bc], eax
    mov rax, qword ptr [rip + .Lrear_left]
    mov qword ptr [rbp + 0x3d4], rax
    mov eax, dword ptr [rip + .Lrear_left + 8]
    mov dword ptr [rbp + 0x3dc], eax
    mov rax, qword ptr [rip + .Lrear_right]
    mov qword ptr [rbp + 0x3f4], rax
    mov eax, dword ptr [rip + .Lrear_right + 8]
    mov dword ptr [rbp + 0x3fc], eax
.Lwheel_centres_done:
    xor ecx, ecx
    jmp coupe_wheel_visual_centres_finish
.size coupe_wheel_visual_centres, . - coupe_wheel_visual_centres

.global coupe_wheel_visual_mesh
.type coupe_wheel_visual_mesh, @function
coupe_wheel_visual_mesh:
    mov rdi, rax
    mov rcx, qword ptr [rbp + 0xa60]
    cmp byte ptr [rbp + 0xb10], 0
    jne .Luse_coupe_mesh
    jmp coupe_wheel_visual_mesh_stock
.Luse_coupe_mesh:
    # Keep the native wheel pivot and follow the native named-mesh path.
    # The skipped procedural path also updates this command-queue pointer.
    test rcx, rcx
    mov rdx, qword ptr [rbp + 0x9c0]
    cmovne rdx, qword ptr [rbp + 0x9d8]
    mov qword ptr [rbp + 0x9c0], rdx
    jmp coupe_wheel_visual_mesh_finish
.size coupe_wheel_visual_mesh, . - coupe_wheel_visual_mesh

.section .rodata.coupe_visuals,"a",@progbits
.Lmarker:
    .ascii "OrangeLamboSeat"
.Lmarker_end:
.p2align 3
.Lfront_left:  .float  0.819, 0.330,  1.280
.Lfront_right: .float -0.819, 0.330,  1.280
.Lrear_left:   .float  0.797, 0.335, -1.280
.Lrear_right:  .float -0.797, 0.335, -1.280

.section .note.GNU-stack,"",@progbits
