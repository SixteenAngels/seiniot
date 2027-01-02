#!/usr/bin/env python3
"""Build/check the small CPU-to-NPU smoke-test image; not production firmware."""
from pathlib import Path
import argparse


def i_type(rd, rs1, imm, funct3, opcode=0x13):
    assert -2048 <= imm <= 2047
    return ((imm & 0xfff) << 20) | (rs1 << 15) | (funct3 << 12) | (rd << 7) | opcode


def store(rs2, rs1, imm, funct3=2):
    assert -2048 <= imm <= 2047
    n = imm & 0xfff
    return ((n >> 5) << 25) | (rs2 << 20) | (rs1 << 15) | (funct3 << 12) | ((n & 31) << 7) | 0x23


def branch(rs1, rs2, offset):
    assert offset % 2 == 0 and -4096 <= offset <= 4094
    n = offset & 0x1fff
    return (((n >> 12) & 1) << 31) | (((n >> 5) & 63) << 25) | (rs2 << 20) | (rs1 << 15) | (((n >> 1) & 15) << 8) | (((n >> 11) & 1) << 7) | 0x63


def image():
    words = []
    emit = words.append
    # x1 = NPU scratchpad window; x5 = separate system RAM.
    emit((1 << 12) | (1 << 7) | 0x37)  # lui x1, 0x1
    emit((12 << 12) | (5 << 7) | 0x37)  # lui x5, 0xc
    # Signed input [1,-2,3,4] and weights [2,-1].
    for value, address in [(1, 0), (-2, 4), (3, 8), (4, 12), (2, 32), (-1, 36)]:
        emit(i_type(2, 0, value, 0))
        emit(store(2, 1, address))
    # Copy the input from scratchpad word 0 to word 16 using the NPU DMA.
    emit(store(0, 0, 0x2c))
    for value, address in [(16, 0x30), (4, 0x34), (2, 0x08)]:
        emit(i_type(2, 0, value, 0))
        emit(store(2, 0, address))
    dma_poll = len(words)
    emit(i_type(3, 0, 0x04, 2, 0x03))
    emit(i_type(3, 3, 16, 7))
    emit(branch(3, 0, (dma_poll - len(words)) * 4))
    emit(i_type(2, 0, 8, 0))
    emit(store(2, 0, 0x08))  # clear DMA completion
    # Configure input=16, weight=8, output=32, samples=4, taps=2, multiplier=1.
    emit(i_type(2, 0, 16, 0))
    emit(store(2, 0, 0x10))
    for value, address in [(8, 0x14), (32, 0x18), (4, 0x1c), (2, 0x20), (1, 0x24)]:
        emit(i_type(2, 0, value, 0))
        emit(store(2, 0, address))
    emit(store(0, 0, 0x28))  # shift=0, zero point=0, ReLU disabled
    emit(i_type(2, 0, 1, 0))
    emit(store(2, 0, 0x08))  # start convolution
    poll = len(words)
    emit(i_type(3, 0, 0x04, 2, 0x03))  # lw x3, status
    emit(i_type(3, 3, 4, 7))  # andi x3, x3, 4
    emit(branch(3, 0, (poll - len(words)) * 4))  # beq x3, x0, poll
    for offset in (0, 4, 8):
        emit(i_type(4, 1, 0x80 + offset, 2, 0x03))
        emit(store(4, 5, offset))
    # Exercise byte and halfword writes, then read the assembled RAM word.
    emit(i_type(2, 0, -1, 0));emit(store(2, 5, 12, 0))
    emit(i_type(2, 0, 0x7e, 0));emit(store(2, 5, 13, 0))
    emit(i_type(2, 0, 0x123, 0));emit(store(2, 5, 14, 1))
    emit(i_type(4, 5, 12, 2, 0x03));emit(store(4, 5, 16))
    emit(0x0ff0000f)  # fence iorw, iorw on the single-outstanding fabric
    emit(0x00100073)  # ebreak (the test core halts here)
    assert len(words) <= 64
    words.extend([0] * (64 - len(words)))
    return "".join(f"{word:08x}\n" for word in words)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    output = Path(__file__).with_name("v14_cpu_boot.hex")
    generated = image()
    if args.check:
        if output.read_text(encoding="ascii") != generated:
            raise SystemExit("CPU boot image differs from the encoder")
        print("PASS reproducible CPU boot image")
    else:
        output.write_text(generated, encoding="ascii")
