;=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-;
; C64 SID Music Player - Main Bootstrap
; Sets up raster IRQ and calls the SID player routine
;
; Assembler: 64tass --cbm-prg
;=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-;

        * = $0801

some_var = $FB   ; $FB/$FC — free ZP locations on C64

; BASIC SYS stub: 10 SYS 2064
basic_stub
        .word basic_end   ; pointer to next BASIC line
        .word 10          ; line number
        .byte $9E         ; SYS token
        .text "2064"      ; address in ASCII
        .byte $00         ; end of line
basic_end
        .word $0000       ; end of BASIC program

;=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-;
; Main entry point at $0810
;=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-;
        * = $0810

main
        sei
        .if 1 != 0
	;; jsr debug_clear
        .fi

        ; Conditionally initialize sample player (must happen before CIA setup)
        lda some_var
        beq _no_sample_init
        nop 			; add later
_no_sample_init

        ; Disable CIA interrupts
        lda #$7F
        sta $DC0D
        sta $DD0D
        lda $DC0D         ; acknowledge pending
        lda $DD0D

        ; Enable VIC raster IRQ
        lda #$01
        sta $D01A

        ; Set raster line 0
        lda #$1B
        sta $D011
        lda #$00
        sta $D012

        ; Install IRQ handler
        lda #<irq_handler
        sta $0314
        lda #>irq_handler
        sta $0315

        cli

        ; Display message
        jsr show_message

        ; Main loop
mainloop
        lda some_var
        beq mainloop
	nop			; add later
        jmp mainloop

;=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-;
; IRQ Handler
; Kernal is always banked in ($01=$37), so IRQ always enters through Kernal:
;   $FFFE (ROM $FF48) → push A/X/Y → JMP ($0314) → irq_handler
; Exit always via JMP $EA31 (Kernal pops A/X/Y and RTIs).
;=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-;
irq_handler
        pha
        txa
        pha
        tya
        pha

        ; Acknowledge raster IRQ
        lda #$01
        sta $D019

        ; Border flash to show activity
        inc $D020

	;; jsr player_tick

        ; Restore border
        dec $D020

        ; Exit via Kernal (pops Kernal-pushed A/X/Y, acknowledges CIA1, RTIs)
        pla
        tay
        pla
        tax
        pla
        jmp $EA31

;=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-;
; show_message - Display title on screen
;=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-;
show_message .proc
        ; Clear screen
        ldx #$00
        lda #$20
_cls    sta $0400,x
        sta $0500,x
        sta $0600,x
        sta $06E8,x
        inx
        bne _cls

        ; Black background
        lda #$00
        sta $D020
        ;;         sta $D021

        ; Print title
        ldx #$00
_print  lda msg_title,x
        beq _colr
        sta $0400 + 85,x  ; row 2, col 5
        inx
        bne _print

        ; Set text color to light blue
_colr   ldx #$00
        lda #$0E
_col    sta $D800,x
        sta $D900,x
        sta $DA00,x
        sta $DAE8,x
        inx
        bne _col
        rts
        .pend

msg_title
        .byte 19, 9, 4, 32, 16, 12, 1, 25, 5, 18  ; "SID PLAYER"
        .byte $00

;=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-;
; Include player and compiled song data
;=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-;
        .align 256   ; separate songdata from NMI handler page
        .include "file0.asm"
