#!/usr/bin/env python3
"""Двухпроходный ассемблер для 16-битного процессора курсовой работы."""

import argparse
import re
import sys
from pathlib import Path


class AsmError(Exception):
    pass


OPCODES = {
    "NOP": 0x0,
    "ADD": 0x1,
    "SUB": 0x2,
    "AND": 0x3,
    "OR": 0x4,
    "XOR": 0x5,
    "NOT": 0x6,
    "LDI": 0x7,
    "LOAD": 0x8,
    "STORE": 0x9,
    "JMP": 0xA,
    "BEQ": 0xB,
    "BLTU": 0xC,
    "HALT": 0xD,
    "BEQR": 0xE,
    "BLTUR": 0xF,
}

MNEMONICS = set(OPCODES) | {"MOV", "WINDET", "WIN_DETECT", "CELLMASK"}
R_OPS = {"ADD", "SUB", "AND", "OR", "XOR"}
B_ABS_OPS = {"BEQ", "BLTU"}
B_REL_OPS = {"BEQR", "BLTUR"}


def fail(lineno, message):
    raise AsmError(f"строка {lineno}: {message}")


def strip_comment(line):
    for marker in (";", "#"):
        pos = line.find(marker)
        if pos != -1:
            line = line[:pos]
    return line.strip()


def parse_line(raw):
    line = strip_comment(raw)
    if not line:
        return None

    label = None
    match = re.match(r"^([A-Za-z_.$][A-Za-z0-9_.$]*)\s*:\s*(.*)$", line)
    if match:
        label = match.group(1)
        line = match.group(2).strip()
        if not line:
            return label, None, None

    if line.startswith("."):
        parts = line.split(None, 1)
        directive = parts[0].lower()
        args = parts[1].strip() if len(parts) > 1 else ""
        return label, directive, args

    parts = line.split(None, 1)
    mnemonic = parts[0].upper()
    operands = []
    if len(parts) > 1:
        operands = [op.strip() for op in parts[1].split(",") if op.strip()]
    return label, mnemonic, operands


def parse_number(token, constants, labels, lineno):
    token = token.strip()
    if token in constants:
        return constants[token]
    if token in labels:
        return labels[token]

    sign = 1
    if token.startswith("-"):
        sign = -1
        token = token[1:].strip()
    elif token.startswith("+"):
        token = token[1:].strip()

    try:
        lowered = token.lower()
        if lowered.startswith("0x"):
            value = int(token, 16)
        elif lowered.startswith("0b"):
            value = int(token, 2)
        else:
            value = int(token, 10)
    except ValueError as exc:
        fail(lineno, f"не удалось разобрать число или метку '{token}'")
        raise exc

    return sign * value


def parse_reg(token, lineno):
    match = re.fullmatch(r"[Rr](\d+)", token.strip())
    if not match:
        fail(lineno, f"ожидался регистр R0..R15, получено '{token}'")
    number = int(match.group(1))
    if number < 0 or number > 15:
        fail(lineno, f"регистр вне диапазона R0..R15: '{token}'")
    return number


def parse_imm(token, lineno, low, high, constants, labels):
    value = parse_number(token, constants, labels, lineno)
    if value < low or value > high:
        fail(lineno, f"значение {value} вне диапазона {low}..{high}")
    return value


def parse_mem(token, lineno, constants, labels):
    token = token.strip()
    if token.startswith("[") and token.endswith("]"):
        token = token[1:-1].strip()
    return parse_imm(token, lineno, 0, 255, constants, labels)


def enc_r(opcode, rd, rs1, rs2):
    return ((opcode & 0xF) << 12) | ((rd & 0xF) << 8) | ((rs1 & 0xF) << 4) | (rs2 & 0xF)


def enc_i(opcode, reg, imm):
    return ((opcode & 0xF) << 12) | ((reg & 0xF) << 8) | (imm & 0xFF)


def enc_j(opcode, target):
    return ((opcode & 0xF) << 12) | (target & 0xFF)


def enc_b(opcode, rs1, rs2, target):
    return ((opcode & 0xF) << 12) | ((rs1 & 0xF) << 8) | ((rs2 & 0xF) << 4) | (target & 0xF)


def expect_operands(lineno, mnemonic, operands, count):
    if len(operands) != count:
        fail(lineno, f"{mnemonic}: ожидалось {count} операнд(а/ов), получено {len(operands)}")


def encode(lineno, mnemonic, operands, addr, labels, constants):
    if mnemonic == "NOP":
        expect_operands(lineno, mnemonic, operands, 0)
        return OPCODES[mnemonic] << 12

    if mnemonic == "HALT":
        expect_operands(lineno, mnemonic, operands, 0)
        return OPCODES[mnemonic] << 12

    if mnemonic in ("WINDET", "WIN_DETECT"):
        expect_operands(lineno, mnemonic, operands, 3)
        rd = parse_reg(operands[0], lineno)
        rs1 = parse_reg(operands[1], lineno)
        rs2 = parse_reg(operands[2], lineno)
        return enc_r(OPCODES["NOP"], rd, rs1, rs2)

    if mnemonic == "CELLMASK":
        expect_operands(lineno, mnemonic, operands, 2)
        rd = parse_reg(operands[0], lineno)
        rs = parse_reg(operands[1], lineno)
        if rd == 0:
            fail(lineno, "CELLMASK: регистр назначения не может быть R0")
        # Зарезервированная кодировка JMP: rd != 0 в битах [11:8].
        return ((OPCODES["JMP"] & 0xF) << 12) | ((rd & 0xF) << 8) | ((rs & 0xF) << 4)

    if mnemonic in R_OPS:
        expect_operands(lineno, mnemonic, operands, 3)
        rd = parse_reg(operands[0], lineno)
        rs1 = parse_reg(operands[1], lineno)
        rs2 = parse_reg(operands[2], lineno)
        return enc_r(OPCODES[mnemonic], rd, rs1, rs2)

    if mnemonic == "NOT":
        expect_operands(lineno, mnemonic, operands, 2)
        rd = parse_reg(operands[0], lineno)
        rs1 = parse_reg(operands[1], lineno)
        return enc_r(OPCODES[mnemonic], rd, rs1, 0)

    if mnemonic == "MOV":
        expect_operands(lineno, mnemonic, operands, 2)
        rd = parse_reg(operands[0], lineno)
        rs1 = parse_reg(operands[1], lineno)
        return enc_r(OPCODES["ADD"], rd, rs1, 0)

    if mnemonic == "LDI":
        expect_operands(lineno, mnemonic, operands, 2)
        rd = parse_reg(operands[0], lineno)
        imm = parse_imm(operands[1], lineno, 0, 255, constants, labels)
        return enc_i(OPCODES[mnemonic], rd, imm)

    if mnemonic in ("LOAD", "STORE"):
        expect_operands(lineno, mnemonic, operands, 2)
        reg = parse_reg(operands[0], lineno)
        addr_imm = parse_mem(operands[1], lineno, constants, labels)
        return enc_i(OPCODES[mnemonic], reg, addr_imm)

    if mnemonic == "JMP":
        expect_operands(lineno, mnemonic, operands, 1)
        target = parse_imm(operands[0], lineno, 0, 255, constants, labels)
        return enc_j(OPCODES[mnemonic], target)

    if mnemonic in B_ABS_OPS:
        expect_operands(lineno, mnemonic, operands, 3)
        rs1 = parse_reg(operands[0], lineno)
        rs2 = parse_reg(operands[1], lineno)
        target = parse_imm(operands[2], lineno, 0, 15, constants, labels)
        return enc_b(OPCODES[mnemonic], rs1, rs2, target)

    if mnemonic in B_REL_OPS:
        expect_operands(lineno, mnemonic, operands, 3)
        rs1 = parse_reg(operands[0], lineno)
        rs2 = parse_reg(operands[1], lineno)
        target = parse_number(operands[2], constants, labels, lineno)
        offset = target - (addr + 1)
        if offset < -8 or offset > 7:
            fail(lineno, f"{mnemonic}: смещение {offset} вне диапазона -8..+7")
        return enc_b(OPCODES[mnemonic], rs1, rs2, offset & 0xF)

    fail(lineno, f"неизвестная мнемоника '{mnemonic}'")


def assemble(source_path):
    lines = Path(source_path).read_text(encoding="utf-8").splitlines()

    constants = {}
    for lineno, raw in enumerate(lines, 1):
        parsed = parse_line(raw)
        if not parsed:
            continue
        label, mnemonic, operands = parsed
        if mnemonic != ".equ":
            continue
        match = re.match(r"^([A-Za-z_.$][A-Za-z0-9_.$]*)\s*,?\s*(.+)$", operands)
        if not match:
            fail(lineno, "ожидался формат '.equ ИМЯ, ЗНАЧЕНИЕ'")
        name = match.group(1)
        value = parse_number(match.group(2), constants, {}, lineno)
        constants[name] = value

    labels = {}
    instructions = []
    addr = 0

    for lineno, raw in enumerate(lines, 1):
        parsed = parse_line(raw)
        if not parsed:
            continue
        label, mnemonic, operands = parsed

        if label is not None:
            if label in labels:
                fail(lineno, f"повторное определение метки '{label}'")
            labels[label] = addr

        if mnemonic is None:
            continue

        if mnemonic.startswith("."):
            if mnemonic == ".equ":
                continue
            fail(lineno, f"неизвестная директива '{mnemonic}'")

        if mnemonic not in MNEMONICS:
            fail(lineno, f"неизвестная мнемоника '{mnemonic}'")

        instructions.append((lineno, raw, mnemonic, operands, addr))
        addr += 1

    words = []
    listing = []
    for lineno, raw, mnemonic, operands, addr in instructions:
        word = encode(lineno, mnemonic, operands, addr, labels, constants)
        words.append(word)
        listing.append((addr, word, raw.strip()))

    return words, listing, labels, constants


def write_binary(path, words):
    with Path(path).open("w", encoding="utf-8") as handle:
        for word in words:
            handle.write(f"{word:016b}\n")


def write_hex(path, words):
    with Path(path).open("w", encoding="utf-8") as handle:
        for word in words:
            handle.write(f"{word:04X}\n")


def write_listing(path, listing, labels):
    with Path(path).open("w", encoding="utf-8") as handle:
        handle.write("; Адрес  Binary            Hex    Исходная строка\n")
        handle.write("; -----  ----------------  -----  ------------------------------------------\n")
        for addr, word, source in listing:
            handle.write(f"{addr:5d}  {word:016b}  {word:04X}   {source}\n")
        handle.write("\n; Метки:\n")
        for name, value in sorted(labels.items(), key=lambda item: item[1]):
            handle.write(f";   {name} = {value}\n")


def main():
    parser = argparse.ArgumentParser(description="Ассемблер 16-битного процессора")
    parser.add_argument("source", help="исходный файл .asm")
    parser.add_argument("-o", "--output", default="game.bin", help="выходной .bin для $readmemb")
    parser.add_argument("--hex", help="необязательный выходной .hex")
    parser.add_argument("--lst", help="необязательный листинг")
    args = parser.parse_args()

    try:
        words, listing, labels, _ = assemble(args.source)
    except AsmError as exc:
        print(f"Ошибка ассемблирования: {exc}", file=sys.stderr)
        return 1

    write_binary(args.output, words)
    if args.hex:
        write_hex(args.hex, words)
    if args.lst:
        write_listing(args.lst, listing, labels)

    print(f"Собрано {len(words)} команд -> {args.output}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
