.intel_syntax noprefix
.section .train_code,"ax",@progbits

# Forward the substep's identity byte through the engine routine's unused
# first incoming Win64 home slot. The native call frame stays intact.
.global coupe_powertrain_call
coupe_powertrain_call:
    push rax
    mov al, byte ptr [rsp + 0xcd0]
    mov byte ptr [rsp + 0x10], al
    pop rax
    jmp coupe_powertrain_native_engine

# The preceding native store records the true chassis speed. Scale only the
# forward engine's speed input so its shift schedule and governor agree.
.global coupe_powertrain_forward_speed
coupe_powertrain_forward_speed:
    movsx r14d, byte ptr [rsi + 0x13d]
    pushfq
    cmp byte ptr [rsp + 0x158], 1
    jne .Lspeed_done
    cmp r14b, 1
    jne .Lspeed_done
    mulss xmm9, dword ptr [rip + .Lgearbox_speed_scale]
.Lspeed_done:
    popfq
    jmp coupe_powertrain_speed_resume

# The native gear multiplier has been selected. Raise the forward drive
# request before throttle, braking and response smoothing apply. Keep
# the launch multiplier and add drive progressively through higher gears.
.global coupe_powertrain_forward_drive
coupe_powertrain_forward_drive:
    mulss xmm15, xmm1
    pushfq
    cmp byte ptr [rsp + 0x158], 1
    jne .Ldrive_done
    cmp r14b, 1
    jne .Ldrive_done
    lea rsp, [rsp - 16]
    movdqu xmmword ptr [rsp], xmm4
    movaps xmm4, xmm9
    subss xmm4, dword ptr [rip + .Ldrive_rise_start]
    mulss xmm4, dword ptr [rip + .Ldrive_rise_slope]
    maxss xmm4, dword ptr [rip + .Lzero]
    minss xmm4, dword ptr [rip + .Lone]
    mulss xmm4, dword ptr [rip + .Lhigh_speed_drive_gain]
    addss xmm4, dword ptr [rip + .Llaunch_drive_scale]
    mulss xmm15, xmm4

    # Taper above the chassis limit, so normal driving can reach 120 km/h.
    movss xmm4, dword ptr [rip + coupe_powertrain_stock_governor]
    subss xmm4, xmm9
    mulss xmm4, dword ptr [rip + .Lgovernor_taper_slope]
    maxss xmm4, dword ptr [rip + .Lzero]
    minss xmm4, dword ptr [rip + .Lone]
    mulss xmm15, xmm4
    movdqu xmm4, xmmword ptr [rsp]
    lea rsp, [rsp + 16]
.Ldrive_done:
    popfq
    jmp coupe_powertrain_drive_resume

# The independent wheel solver clamps angular velocity before storing it.
# Give the coupe's 0.330 m front and 0.335 m rear tires room to reach road
# speed without saturating their normal and reverse rotation bounds.
.global coupe_powertrain_wheel_rate
coupe_powertrain_wheel_rate:
    pushfq
    cmp byte ptr [rsp + 0xcc8], 1
    jne .Lwheel_rate_stock
    cmp byte ptr [r13 + 0x13d], 1
    jne .Lwheel_rate_stock
    movss xmm0, dword ptr [rip + .Lwheel_rate_lower]
    movss xmm1, dword ptr [rip + .Lwheel_rate_upper]
    jmp .Lwheel_rate_apply
.Lwheel_rate_stock:
    movss xmm0, dword ptr [rip + coupe_powertrain_stock_wheel_rate_lower]
    movss xmm1, dword ptr [rip + coupe_powertrain_stock_wheel_rate_upper]
.Lwheel_rate_apply:
    maxss xmm0, xmm4
    minss xmm1, xmm0
    popfq
    jmp coupe_powertrain_wheel_rate_resume

# The linked wheel solver fades drive across the final tenth of its tire
# tread speed range. Allow tire slip above the chassis speed limit before
# the fade starts, then run the game's native blend and distribution.
.global coupe_powertrain_linked_limit
coupe_powertrain_linked_limit:
    lea rcx, [rip + coupe_powertrain_stock_linked_limits]
    pushfq
    cmp byte ptr [rsp + 0xcc8], 1
    jne .Llinked_ready
    cmp byte ptr [r13 + 0x13d], 1
    jne .Llinked_ready
    test eax, eax
    jne .Llinked_ready
    lea rcx, [rip + .Llinked_tread_limit]
.Llinked_ready:
    popfq
    jmp coupe_powertrain_linked_resume

# The substep separately clamps horizontal chassis velocity. Supply a
# wider ordinary forward cap while the native restricted and explicitly
# requested limits still pass through the original selection logic.
.global coupe_powertrain_chassis_limit
coupe_powertrain_chassis_limit:
    lea rcx, [rip + coupe_powertrain_stock_chassis_limits]
    pushfq
    cmp byte ptr [rsp + 0xcc8], 1
    jne .Llimit_ready
    cmp byte ptr [r13 + 0x13d], 1
    jne .Llimit_ready
    test eax, eax
    jne .Llimit_ready
    lea rcx, [rip + .Lforward_chassis_limit]
.Llimit_ready:
    popfq
    jmp coupe_powertrain_chassis_resume

.p2align 2
# The stock 11.0611 m/s engine threshold corresponds to 132 km/h.
.Lgearbox_speed_scale: .float 0.3016666759
.Llaunch_drive_scale: .float 2.2
.Ldrive_rise_start: .float 3.6
.Ldrive_rise_slope: .float 0.25
.Lhigh_speed_drive_gain: .float 2.3
.Lgovernor_taper_slope: .float 1.1
.Lwheel_rate_lower: .float -120.0
.Lwheel_rate_upper: .float 120.0
.Llinked_tread_limit: .float 38.8888888889
.Lforward_chassis_limit: .float 33.3333333333
.Lzero: .float 0.0
.Lone: .float 1.0

.section .note.GNU-stack,"",@progbits
