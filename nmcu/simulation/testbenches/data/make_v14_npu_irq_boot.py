#!/usr/bin/env python3
"""Generate a simulation-only CPU/DMA/NPU interrupt integration ROM."""
from pathlib import Path
import argparse


def imm(rd, rs1, value, f3=0, op=0x13):
    assert -2048 <= value <= 2047
    return ((value & 0xfff) << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | op


def sw(rs2, rs1, value):
    assert -2048 <= value <= 2047
    n = value & 0xfff
    return ((n >> 5) << 25) | (rs2 << 20) | (rs1 << 15) | (2 << 12) | ((n & 31) << 7) | 0x23


def beq(rs1, rs2, offset):
    assert offset % 2 == 0 and -4096 <= offset <= 4094
    n = offset & 0x1fff
    return (((n >> 12) & 1) << 31) | (((n >> 5) & 63) << 25) | (rs2 << 20) | (rs1 << 15) | (((n >> 1) & 15) << 8) | (((n >> 11) & 1) << 7) | 0x63


def csr(rd, address, source):
    return (address << 20) | (source << 15) | (1 << 12) | (rd << 7) | 0x73


def lui(rd, value):
    return (value << 12) | (rd << 7) | 0x37


def image():
    words = []
    emit = words.append
    emit(lui(1, 1)); emit(lui(5, 0xc)); emit(lui(31, 0xf))
    emit(lui(2, 0xe)); emit(imm(2, 2, 0x180)); emit(csr(0, 0x305, 2))
    emit(lui(2, 1)); emit(imm(2, 2, -2048)); emit(csr(0, 0x304, 2))
    emit(imm(2, 0, 2)); emit(sw(2, 31, 0x14))  # enable accelerator source
    emit(imm(2, 0, 8)); emit(csr(0, 0x300, 2)); emit(sw(0, 5, 12))
    for value, address in ((1,0),(-2,4),(3,8),(4,12),(2,32),(-1,36)):
        emit(imm(2,0,value)); emit(sw(2,1,address))
    emit(sw(0,0,0x2c))
    for value, address in ((16,0x30),(4,0x34),(2,0x08)):
        emit(imm(2,0,value)); emit(sw(2,0,address))
    dma_poll = len(words)
    emit(imm(3,5,12,2,0x03)); emit(imm(3,3,16,7)); emit(beq(3,0,(dma_poll-len(words))*4))
    for value, address in ((16,0x10),(8,0x14),(32,0x18),(4,0x1c),(2,0x20),(1,0x24)):
        emit(imm(2,0,value)); emit(sw(2,0,address))
    emit(sw(0,0,0x28)); emit(imm(2,0,1)); emit(sw(2,0,0x08))
    conv_poll = len(words)
    emit(imm(3,5,12,2,0x03)); emit(imm(3,3,4,7)); emit(beq(3,0,(conv_poll-len(words))*4))
    for offset in (0,4,8):
        emit(imm(4,1,0x80+offset,2,0x03)); emit(sw(4,5,offset))
    emit(0x00100073)
    assert len(words) <= 96
    words.extend([0] * (96-len(words)))
    # Snapshot status, clear the active peripheral source, then its controller latch.
    emit(imm(20,0,4,2,0x03)); emit(sw(20,5,12))
    emit(imm(21,20,16,7)); emit(imm(21,21,1,5)); emit(imm(22,20,4,7))
    emit((22<<20)|(21<<15)|(6<<12)|(21<<7)|0x33)  # or x21,x21,x22
    emit(sw(21,0,8)); emit(imm(23,0,2)); emit(sw(23,31,0x18)); emit(0x30200073)
    words.extend([0] * (128-len(words)))
    return ''.join(f'{w:08x}\n' for w in words)


if __name__ == '__main__':
    parser=argparse.ArgumentParser(); parser.add_argument('--check',action='store_true')
    args=parser.parse_args(); target=Path(__file__).with_name('v14_npu_irq_boot.hex'); generated=image()
    if args.check:
        if target.read_text(encoding='ascii') != generated:
            raise SystemExit('NPU IRQ boot image differs from the encoder')
        print('PASS reproducible DMA/NPU interrupt boot image')
    else:
        target.write_text(generated,encoding='ascii')
