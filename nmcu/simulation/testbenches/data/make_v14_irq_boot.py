#!/usr/bin/env python3
"""Generate/check a timer-interrupt smoke-test ROM; not production firmware."""
from pathlib import Path
import argparse


def imm(rd, rs1, value):
    assert -2048 <= value <= 2047
    return ((value & 0xfff) << 20) | (rs1 << 15) | (rd << 7) | 0x13


def csr(rd, address, source, funct3=1):
    return (address << 20) | (source << 15) | (funct3 << 12) | (rd << 7) | 0x73


def sw(rs2, rs1, offset):
    assert -2048 <= offset <= 2047
    value = offset & 0xfff
    return ((value >> 5) << 25) | (rs2 << 20) | (rs1 << 15) | (2 << 12) | ((value & 31) << 7) | 0x23


def lui(rd, value):
    return (value << 12) | (rd << 7) | 0x37


def image():
    words = []
    emit = words.append
    emit(lui(1, 0xe)); emit(imm(1, 1, 0x80)); emit(csr(0, 0x305, 1))  # direct vector e080
    emit(lui(1, 1)); emit(imm(1, 1, -2048)); emit(csr(0, 0x304, 1))  # MEIE
    emit(lui(3, 0xf)); emit(imm(4, 0, 1)); emit(sw(4, 3, 0x14))  # enable timer source
    emit(sw(0, 3, 4)); emit(imm(4, 0, 3)); emit(sw(4, 3, 8)); emit(sw(4, 3, 0))
    emit(imm(4, 0, 8)); emit(csr(0, 0x300, 4))  # enable interrupts
    assert len(words) * 4 == 0x3c
    emit(imm(8, 0, 99)); emit(lui(5, 0xc)); emit(sw(8, 5, 8)); emit(0x00100073)
    assert len(words) <= 32
    words.extend([0] * (32 - len(words)))
    emit(csr(9, 0x342, 0, 2)); emit(csr(10, 0x341, 0, 2))
    emit(lui(5, 0xc)); emit(sw(9, 5, 0)); emit(sw(10, 5, 4))
    emit(imm(4, 0, 4)); emit(sw(4, 3, 0))  # stop timer and clear its source
    emit(imm(4, 0, 1)); emit(sw(4, 3, 0x18))  # clear controller after source
    emit(0x30200073)  # mret
    words.extend([0] * (64 - len(words)))
    return ''.join(f'{w:08x}\n' for w in words)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    target = Path(__file__).with_name('v14_irq_boot.hex')
    generated = image()
    if args.check:
        if target.read_text(encoding='ascii') != generated:
            raise SystemExit('IRQ boot image differs from the encoder')
        print('PASS reproducible interrupt boot image')
    else:
        target.write_text(generated, encoding='ascii')
