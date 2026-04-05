#!/usr/bin/env python3
"""Convert 64tass assembly source to KickAssembler syntax."""

import sys
import re

# 6502/6510 mnemonics (lowercase) - used to distinguish labels from instructions
MNEMONICS = {
    'adc', 'and', 'asl', 'bcc', 'bcs', 'beq', 'bit', 'bmi',
    'bne', 'bpl', 'brk', 'bvc', 'bvs', 'clc', 'cld', 'cli',
    'clv', 'cmp', 'cpx', 'cpy', 'dec', 'dex', 'dey', 'eor',
    'inc', 'inx', 'iny', 'jmp', 'jsr', 'lda', 'ldx', 'ldy',
    'lsr', 'nop', 'ora', 'pha', 'php', 'pla', 'plp', 'rol',
    'ror', 'rti', 'rts', 'sbc', 'sec', 'sed', 'sei', 'sta',
    'stx', 'sty', 'tax', 'tay', 'tsx', 'txa', 'txs', 'tya',
}

# Branch/jump mnemonics that can take anonymous label references
BRANCH_MNEMONICS = {
    'bcc', 'bcs', 'beq', 'bmi', 'bne', 'bpl', 'bvc', 'bvs',
    'jmp', 'jsr',
}

# Accumulator-mode instructions where "a" operand should be removed
ACC_MNEMONICS = {'asl', 'lsr', 'ror', 'rol'}


def find_comment_start(line):
    """Return index of first ';' outside a string literal, or -1."""
    in_string = False
    i = 0
    while i < len(line):
        ch = line[i]
        if ch == '"':
            in_string = not in_string
        elif ch == ';' and not in_string:
            return i
        i += 1
    return -1


def split_line(line):
    """Split line into (code_part, comment_part, leading_ws).

    code_part has trailing whitespace stripped.
    comment_part includes the leading ';'.
    leading_ws is the whitespace before the comment on comment-only lines.
    """
    idx = find_comment_start(line)
    if idx == -1:
        return line.rstrip('\n\r'), '', ''
    code_before = line[:idx]
    code_stripped = code_before.rstrip()
    comment = line[idx:]
    # If code part is only whitespace, capture it as leading_ws
    if not code_stripped:
        return '', comment, code_before
    return code_stripped, comment, ''


def convert_comment(comment):
    """Convert 64tass comment '; ...' to KickAssembler '// ...'."""
    if not comment:
        return ''
    # Strip leading semicolons, replace with //
    m = re.match(r'^;+\s?(.*)', comment)
    if m:
        rest = m.group(1)
        if rest:
            return '// ' + rest
        return '//'
    return comment


def convert_line(line):
    """Convert a single line from 64tass to KickAssembler syntax."""
    # Preserve empty lines
    stripped = line.rstrip('\n\r')
    if not stripped or stripped.isspace():
        return stripped

    # Split code and comment
    code, comment, leading_ws = split_line(line)
    comment = convert_comment(comment.rstrip('\n\r'))

    # Work on the code part
    converted = convert_code(code)

    # Reassemble
    if converted and converted.strip() and comment:
        return converted + ' ' + comment
    elif comment:
        # Comment-only line: preserve leading whitespace
        return leading_ws + comment
    return converted


def convert_code(code):
    """Apply all transformation rules to the code portion of a line."""
    if not code or code.isspace():
        return code

    stripped = code.strip()

    # Rule: .proc
    m = re.match(r'^(\s*)([a-zA-Z_]\w*)\s+\.proc\s*$', code)
    if m:
        indent, label = m.group(1), m.group(2)
        return f'{indent}{label}: {{'

    # Rule: .pend
    m = re.match(r'^(\s*)\.pend\s*$', code)
    if m:
        return m.group(1) + '}'

    # Rule: .if
    m = re.match(r'^(\s*)\.if\s+(.+)$', code)
    if m:
        indent, cond = m.group(1), m.group(2).strip()
        # Wrap condition in parens if not already
        if not (cond.startswith('(') and cond.endswith(')')):
            cond = f'({cond})'
        return f'{indent}.if {cond} {{'

    # Rule: .elsif
    m = re.match(r'^(\s*)\.elsif\s+(.+)$', code)
    if m:
        indent, cond = m.group(1), m.group(2).strip()
        if not (cond.startswith('(') and cond.endswith(')')):
            cond = f'({cond})'
        return f'{indent}}} else if {cond} {{'

    # Rule: .else
    m = re.match(r'^(\s*)\.else\s*$', code)
    if m:
        return m.group(1) + '} else {'

    # Rule: .fi / .endif
    m = re.match(r'^(\s*)\.(?:fi|endif)\s*$', code)
    if m:
        return m.group(1) + '}'

    # Rule: .include -> #import
    m = re.match(r'^(\s*)\.include\s+"([^"]+)"\s*$', code)
    if m:
        indent, filename = m.group(1), m.group(2)
        return f'{indent}#import "{filename}"'

    # Rule: variable assignment (:=)
    m = re.match(r'^(\s*)([a-zA-Z_]\w*)\s*:=\s*(.+)$', code)
    if m:
        indent, name, value = m.group(1), m.group(2), m.group(3).strip()
        return f'{indent}.var {name} = {value}'

    # Rule: constant assignment (name = value), but NOT * = addr
    m = re.match(r'^(\s*)([a-zA-Z_]\w*)\s*=\s*(.+)$', code)
    if m:
        indent, name, value = m.group(1), m.group(2), m.group(3).strip()
        return f'{indent}.const {name} = {value}'

    # Rule: accumulator addressing (asl a -> asl)
    m = re.match(r'^(\s*)(asl|lsr|ror|rol)\s+a\s*$', code, re.IGNORECASE)
    if m:
        return m.group(1) + m.group(2)

    # Rule: anonymous label definition (+ or - at start of line, no leading whitespace)
    m = re.match(r'^(\++)\s*(.*)$', code)
    if m and not code[0].isspace():
        rest = m.group(2)
        if rest:
            return f'!fwd: {rest}'
        return '!fwd:'

    m = re.match(r'^(-+)\s*(.*)$', code)
    if m and not code[0].isspace():
        rest = m.group(2)
        if rest:
            return f'!bwd: {rest}'
        return '!bwd:'

    # Rule: anonymous label references in branch operands
    m = re.match(r'^(\s*)(\w{3})\s+(\++)\s*$', code)
    if m and m.group(2).lower() in BRANCH_MNEMONICS:
        indent, mnem, refs = m.group(1), m.group(2), m.group(3)
        return f'{indent}{mnem} !fwd{"+" * len(refs)}'

    m = re.match(r'^(\s*)(\w{3})\s+(-+)\s*$', code)
    if m and m.group(2).lower() in BRANCH_MNEMONICS:
        indent, mnem, refs = m.group(1), m.group(2), m.group(3)
        return f'{indent}{mnem} !bwd{"-" * len(refs)}'

    # Rule: label at column 0 (add colon)
    if code and not code[0].isspace():
        # Label alone on a line
        m = re.match(r'^([a-zA-Z_]\w*)\s*$', code)
        if m:
            label = m.group(1)
            if label.lower() not in MNEMONICS:
                return f'{label}:'
        # Label followed by instruction
        m = re.match(r'^([a-zA-Z_]\w*)(:\s*|\s+)(.+)$', code)
        if m:
            label, sep, rest = m.group(1), m.group(2), m.group(3)
            if label.lower() not in MNEMONICS:
                # Already has colon?
                if sep.startswith(':'):
                    return code  # pass through
                # Add colon, preserve spacing
                return f'{label}:{sep}{rest}'

    # Default: pass through
    return code


def main():
    if len(sys.argv) < 2:
        print(f"Usage: {sys.argv[0]} <filename | ->", file=sys.stderr)
        sys.exit(1)

    filename = sys.argv[1]
    if filename == '-':
        lines = sys.stdin.readlines()
    else:
        with open(filename, 'r') as f:
            lines = f.readlines()

    for line in lines:
        print(convert_line(line))


if __name__ == '__main__':
    main()
