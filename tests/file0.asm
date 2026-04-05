;=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-;
; calc_voff - Calculate voice state offset from voice number in X
; Result: X = voice_state offset (voice * 8), also stored in zp_voff
;=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-;
calc_voff .proc
        txa
        asl a         ; *2
        asl a         ; *4
        asl a         ; *8
        sta zp_voff
        tax

        ldx $fb

        cmp #01
        bne + 			;example of relative forward jump with +. Backward with - works the same.
        lda #$01
        sta voice_latch,x
        jmp _fx_next
+

        rts
        .pend
