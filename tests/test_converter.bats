#!/usr/bin/env bats

# Test suite for convert_64tass_to_kick.py
# Run with: bats tests/test_converter.bats

CONVERTER="$BATS_TEST_DIRNAME/../convert_64tass_to_kick.py"

# Helper: pipe input through the converter via stdin
convert() {
    echo "$1" | python3 "$CONVERTER" -
}

# ---------- Comment conversion ----------

@test "semicolon comment converts to //" {
    result="$(convert '; this is a comment')"
    [ "$result" = "// this is a comment" ]
}

@test "double semicolon comment converts to //" {
    result="$(convert ';; jsr debug_clear')"
    [ "$result" = "// jsr debug_clear" ]
}

@test "inline comment converts to //" {
    result="$(convert '        lda #$00         ; load zero')"
    [ "$result" = '        lda #$00 // load zero' ]
}

@test "indented comment-only line preserves whitespace" {
    result="$(convert '        ; this is indented')"
    [ "$result" = '        // this is indented' ]
}

@test "semicolon inside string is NOT converted" {
    result="$(convert '        .text "hello;world"')"
    [ "$result" = '        .text "hello;world"' ]
}

@test "comment-only line at column 0" {
    result="$(convert '; top-level comment')"
    [ "$result" = "// top-level comment" ]
}

# ---------- Label colon addition ----------

@test "label alone on line gets colon" {
    result="$(convert 'main')"
    [ "$result" = "main:" ]
}

@test "label with instruction gets colon" {
    result="$(convert '_cls    sta $0400,x')"
    [ "$result" = '_cls:    sta $0400,x' ]
}

@test "label already with colon is unchanged" {
    result="$(convert 'main:    sei')"
    [ "$result" = 'main:    sei' ]
}

@test "instruction at column 0 is NOT treated as label" {
    result="$(convert 'sei')"
    [ "$result" = "sei" ]
}

@test "indented instruction is NOT treated as label" {
    result="$(convert '        lda #$00')"
    [ "$result" = '        lda #$00' ]
}

@test "local label (underscore prefix) gets colon" {
    result="$(convert '_no_sample_init')"
    [ "$result" = "_no_sample_init:" ]
}

# ---------- Constant and variable assignment ----------

@test "constant assignment gets .const prefix" {
    result="$(convert 'some_var = $FB')"
    [ "$result" = ".const some_var = \$FB" ]
}

@test "program counter assignment is NOT converted to .const" {
    result="$(convert '        * = $0801')"
    [ "$result" = '        * = $0801' ]
}

@test "variable assignment := converts to .var" {
    result="$(convert 'counter := 0')"
    [ "$result" = ".var counter = 0" ]
}

@test "indented constant assignment" {
    result="$(convert '  myval = 42')"
    [ "$result" = "  .const myval = 42" ]
}

# ---------- .proc / .pend ----------

@test ".proc converts to label: {" {
    result="$(convert 'show_message .proc')"
    [ "$result" = "show_message: {" ]
}

@test ".pend converts to }" {
    result="$(convert '        .pend')"
    [ "$result" = "        }" ]
}

# ---------- .if / .else / .fi ----------

@test ".if converts to .if (condition) {" {
    result="$(convert '        .if 1 != 0')"
    [ "$result" = '        .if (1 != 0) {' ]
}

@test ".if with already-parenthesized condition" {
    result="$(convert '        .if (x > 0)')"
    [ "$result" = '        .if (x > 0) {' ]
}

@test ".else converts to } else {" {
    result="$(convert '        .else')"
    [ "$result" = '        } else {' ]
}

@test ".fi converts to }" {
    result="$(convert '        .fi')"
    [ "$result" = '        }' ]
}

@test ".endif converts to }" {
    result="$(convert '        .endif')"
    [ "$result" = '        }' ]
}

@test ".elsif converts to } else if () {" {
    result="$(convert '        .elsif x == 1')"
    [ "$result" = '        } else if (x == 1) {' ]
}

# ---------- .include ----------

@test ".include converts to #import" {
    result="$(convert '        .include "file0.asm"')"
    [ "$result" = '        #import "file0.asm"' ]
}

# ---------- Accumulator addressing ----------

@test "asl a converts to asl" {
    result="$(convert '        asl a')"
    [ "$result" = '        asl' ]
}

@test "lsr a converts to lsr" {
    result="$(convert '        lsr a')"
    [ "$result" = '        lsr' ]
}

@test "ror a converts to ror" {
    result="$(convert '        ror a')"
    [ "$result" = '        ror' ]
}

@test "rol a converts to rol" {
    result="$(convert '        rol a')"
    [ "$result" = '        rol' ]
}

@test "asl a with comment" {
    result="$(convert '        asl a         ; *2')"
    [ "$result" = '        asl // *2' ]
}

# ---------- Anonymous labels ----------

@test "forward anonymous label + becomes !fwd:" {
    result="$(convert '+')"
    [ "$result" = "!fwd:" ]
}

@test "backward anonymous label - becomes !bwd:" {
    result="$(convert '-')"
    [ "$result" = "!bwd:" ]
}

@test "bne + becomes bne !fwd+" {
    result="$(convert '        bne +')"
    [ "$result" = '        bne !fwd+' ]
}

@test "bne - becomes bne !bwd-" {
    result="$(convert '        bne -')"
    [ "$result" = '        bne !bwd-' ]
}

@test "bne -- becomes bne !bwd--" {
    result="$(convert '        bne --')"
    [ "$result" = '        bne !bwd--' ]
}

@test "arithmetic + in expression is NOT converted" {
    result="$(convert '        sta $0400 + 85,x')"
    [ "$result" = '        sta $0400 + 85,x' ]
}

# ---------- Pass-through ----------

@test ".byte directive passes through" {
    result="$(convert '        .byte $9E')"
    [ "$result" = '        .byte $9E' ]
}

@test ".word directive passes through" {
    result="$(convert '        .word $0000')"
    [ "$result" = '        .word $0000' ]
}

@test ".text directive passes through" {
    result="$(convert '        .text "2064"')"
    [ "$result" = '        .text "2064"' ]
}

@test ".align directive passes through" {
    result="$(convert '        .align 256')"
    [ "$result" = '        .align 256' ]
}

@test "program counter * = passes through" {
    result="$(convert '        * = $0810')"
    [ "$result" = '        * = $0810' ]
}

@test "empty line passes through" {
    result="$(convert '')"
    [ "$result" = "" ]
}

@test "lo-byte operator < passes through" {
    result="$(convert '        lda #<irq_handler')"
    [ "$result" = '        lda #<irq_handler' ]
}

@test "hi-byte operator > passes through" {
    result="$(convert '        lda #>irq_handler')"
    [ "$result" = '        lda #>irq_handler' ]
}

# ---------- End-to-end: full file conversion ----------

@test "main.asm converts and has expected features" {
    output="$(python3 "$CONVERTER" "$BATS_TEST_DIRNAME/main.asm")"

    # Check labels have colons
    echo "$output" | grep -q '^basic_stub:$'
    echo "$output" | grep -q '^main:$'
    echo "$output" | grep -q '^mainloop:$'
    echo "$output" | grep -q '^irq_handler:$'
    echo "$output" | grep -q '^msg_title:$'

    # Check .proc -> { and .pend -> }
    echo "$output" | grep -q '^show_message: {$'
    echo "$output" | grep -q '^        }$'

    # Check .if -> .if () {
    echo "$output" | grep -q '\.if (1 != 0) {'

    # Check .fi -> }
    # (already tested via the } above)

    # Check .include -> #import
    echo "$output" | grep -q '#import "file0.asm"'

    # Check constant
    echo "$output" | grep -q '\.const some_var = \$FB'

    # No unconverted semicolon comments (lines starting with ; should not exist)
    ! echo "$output" | grep -q '^\s*;'

    # Check .align passes through
    echo "$output" | grep -q '\.align 256'
}

@test "file0.asm converts and has expected features" {
    output="$(python3 "$CONVERTER" "$BATS_TEST_DIRNAME/file0.asm")"

    # Check .proc conversion
    echo "$output" | grep -q '^calc_voff: {$'

    # Check asl a -> asl
    echo "$output" | grep -q '        asl // \*2'
    echo "$output" | grep -q '        asl // \*4'
    echo "$output" | grep -q '        asl // \*8'

    # Check anonymous label conversion
    echo "$output" | grep -q 'bne !fwd+'
    echo "$output" | grep -q '^!fwd:$'

    # Check .pend -> }
    echo "$output" | grep -q '        }'

    # No unconverted semicolon comments (lines starting with ; should not exist)
    ! echo "$output" | grep -q '^\s*;'
}

@test "64tass test files compile successfully" {
    # Verify our test input files are valid 64tass
    cd "$BATS_TEST_DIRNAME"
    run 64tass --cbm-prg main.asm -o /tmp/test_tass.prg
    [ "$status" -eq 0 ]
}

@test "stdin mode works with -" {
    result="$(echo 'main' | python3 "$CONVERTER" -)"
    [ "$result" = "main:" ]
}

@test "converted output compiles with KickAssembler" {
    # Skip if KickAssembler not available
    KICKASS="$BATS_TEST_DIRNAME/../KickAss.jar"
    [ -f "$KICKASS" ] || skip "KickAss.jar not found"
    which java >/dev/null 2>&1 || skip "java not found"

    # Convert both files
    python3 "$CONVERTER" "$BATS_TEST_DIRNAME/main.asm" > /tmp/bats_main_kick.asm
    # file0.asm needs stubs for external symbols (zp_voff, voice_latch, _fx_next)
    printf '.const zp_voff = $FC\n.const voice_latch = $C000\n' > /tmp/bats_file0.asm
    python3 "$CONVERTER" "$BATS_TEST_DIRNAME/file0.asm" >> /tmp/bats_file0.asm
    printf '_fx_next:\n        rts\n' >> /tmp/bats_file0.asm

    # file0.asm is #imported by main_kick.asm, so it needs to be in the same dir
    cp /tmp/bats_file0.asm /tmp/bats_file0_kick.asm
    # main_kick.asm imports "file0.asm", so symlink it
    ln -sf /tmp/bats_file0.asm /tmp/file0.asm

    run java -jar "$KICKASS" /tmp/bats_main_kick.asm
    [ "$status" -eq 0 ]
}
