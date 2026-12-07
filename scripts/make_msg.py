#!/usr/bin/env python3
"""
Write a message into rtl/keccak_msg.mem for the keccak_sponge testbench.

Usage:
    python3 scripts/make_msg.py "rohit gupta"          # text message
    python3 scripts/make_msg.py --hex 53587B19          # hex bytes, in message order
    python3 scripts/make_msg.py --file msg.txt          # whole file, byte for byte

Each mem line is one 64-bit lane. The first byte of the message goes in the
rightmost (lowest) byte of the line, so "rohit gu" becomes 7567207469686F72.
"""
import argparse
import hashlib
import os

MEM_FILE = os.path.join(os.path.dirname(__file__), "..", "rtl", "keccak_msg.mem")
MAX_BYTES = 64 * 8          # MAX_WORDS * 8 : size of the ROM in message_padding.sv

parser = argparse.ArgumentParser()
parser.add_argument("message", nargs="?", help="text message (or hex bytes with --hex)")
parser.add_argument("--hex", action="store_true", help="message is hex bytes, e.g. 53587B19")
parser.add_argument("--file", help="read the message from this file (raw bytes)")
args = parser.parse_args()

if args.file:
    with open(args.file, "rb") as f:
        msg = f.read()                  # note: a trailing newline is part of the message
elif args.message is not None:
    msg = bytes.fromhex(args.message) if args.hex else args.message.encode()
else:
    parser.error("give a message or --file <path>")

if len(msg) > MAX_BYTES:
    parser.error(f"message is {len(msg)} bytes, the RTL ROM holds only {MAX_BYTES}")

# split into 8-byte lanes (last one zero-padded) and reverse each lane's bytes
padded = msg + b"\x00" * (-len(msg) % 8)
lines = [padded[i:i + 8][::-1].hex().upper() for i in range(0, len(padded), 8)]

with open(MEM_FILE, "w") as f:
    f.write("\n".join(lines))

nbits = len(msg) * 8
digest = hashlib.sha3_256(msg).digest()

print("wrote", os.path.normpath(MEM_FILE))
for line in lines:
    print("   ", line)
print()
print("msg len   :", len(msg), "bytes =", nbits, "bits")
print("run       : make keccak_sponge", nbits)
print("SHA3-256  :", digest.hex())
print("RTL HASH  :", digest[::-1].hex(), "(expected print, bytes reversed)")
