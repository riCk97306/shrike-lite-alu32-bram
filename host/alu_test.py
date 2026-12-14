from machine import Pin, SPI
import time
import struct
import shrike
import os

BITSTREAM = "/alu32.bin"

# Verify bitstream
print("Bitstream size:", os.stat(BITSTREAM)[6], "bytes")

# Program FPGA
print("Programming FPGA...")
shrike.flash(BITSTREAM)

time.sleep_ms(1000)

# Initialize SPI and RESET
cs = Pin(1, Pin.OUT, value=1)
reset = Pin(14, Pin.OUT, value=1)

spi = SPI(
    0,
    baudrate=100000,
    polarity=0,
    phase=0,
    bits=8,
    firstbit=SPI.MSB,
    sck=Pin(2),
    mosi=Pin(3),
    miso=Pin(0)
)

print("SPI initialized at 100 kHz")

# =====================================
# ALU COMMANDS
# =====================================

ADD = 0x00
ADC = 0x08
SUB = 0x01
DIV = 0x09
AND = 0x02
MUL = 0x0A
OR  = 0x03
XOR = 0x04
NOT = 0x05
SHL = 0x06
SHR = 0x07

# =====================================
# RESET FPGA ALU (ACTIVE HIGH)
# =====================================

def reset_alu():

    cs.value(1)

    reset.value(1)
    time.sleep_ms(100)

    reset.value(0)
    time.sleep_ms(100)

# =====================================
# SEND COMMAND TO FPGA
# =====================================

def calculate(cmd, a, b):

    # Create 9-byte request
    packet = struct.pack(">BII", cmd, a, b)

    # Transaction 1: send operands
    cs.value(0)
    time.sleep_us(10)

    spi.write(packet)

    time.sleep_us(10)
    cs.value(1)

    # Wait for FPGA calculation
    time.sleep_us(100)

    # Transaction 2: receive result
    cs.value(0)
    time.sleep_us(10)

    response = spi.read(9, 0)

    time.sleep_us(10)
    cs.value(1)

    time.sleep_us(10)

    # Decode FPGA response
    status, result, auxiliary = struct.unpack(
        ">BII", response
    )

    return status, result, auxiliary

# =====================================
# AUTOMATIC HARDWARE TEST
# =====================================

reset_alu()

print("ALU_READY")

while True:
    try:
        line = input().strip()

        if line == "PING":
            print("PONG")
            continue

        parts = line.split(",")

        if len(parts) != 3:
            print("ERR,Invalid command")
            continue

        cmd = int(parts[0], 0)
        a = int(parts[1], 0)
        b = int(parts[2], 0)

        if cmd not in (
            ADD, ADC, SUB, DIV, AND,
            MUL, OR, XOR, NOT, SHL, SHR
        ):
            print("ERR,Invalid operation")
            continue

        if not (0 <= a <= 0xFFFFFFFF and
                0 <= b <= 0xFFFFFFFF):
            print("ERR,32-bit range exceeded")
            continue

        status, result, auxiliary = calculate(
            cmd, a, b
        )

        print("OK,{},{},{}".format(
            status, result, auxiliary
        ))

    except KeyboardInterrupt:
        break

    except Exception as e:
        print("ERR," + str(e))
# =====================================
# START
# =====================================

reset_alu()

print("==============================")
print("SHRIKE LITE 32-BIT HARDWARE ALU")
print("FPGA target clock: 25 MHz")
print("SPI clock: 500 kHz")
print("==============================")

run_tests()