# Run from Thonny on Shrike Lite. Does not overwrite /main.py.
from machine import Pin, SPI
import os
import struct
import time
import shrike

BITSTREAM = '/alu32_v4.bin'
size = os.stat(BITSTREAM)[6]
if not size:
    raise RuntimeError('Empty V4 bitstream')
print('V4 bitstream:', BITSTREAM, size, 'bytes')
shrike.flash(BITSTREAM)
time.sleep_ms(1000)
cs = Pin(1, Pin.OUT, value=1)
reset = Pin(14, Pin.OUT, value=1)
spi = SPI(0, baudrate=100000, polarity=0, phase=0, bits=8,
          firstbit=SPI.MSB, sck=Pin(2), mosi=Pin(3), miso=Pin(0))
time.sleep_ms(100)
reset.value(0)
time.sleep_ms(100)

def calculate(cmd, a, b):
    cs.value(0)
    try:
        time.sleep_us(10)
        spi.write(struct.pack('>BII', cmd, a, b))
        time.sleep_us(10)
    finally:
        cs.value(1)
    time.sleep_us(200)
    cs.value(0)
    try:
        time.sleep_us(10)
        response = spi.read(9, 0)
        time.sleep_us(10)
    finally:
        cs.value(1)
    time.sleep_us(10)
    return struct.unpack('>BII', response)

# name, command, A, B, expected status, result, auxiliary
TESTS = [
    ('ADD', 0x00, 100, 25, 0x00, 125, 0),
    ('ADC', 0x08, 100, 25, 0x00, 126, 0),
    ('SUB', 0x01, 100, 25, 0x00, 75, 0),
    ('DIV', 0x09, 100, 3, 0x00, 33, 1),
    ('MUL', 0x0a, 100, 25, 0x00, 2500, 0),
    ('AND', 0x02, 100, 25, 0x08, 0, 0),
    ('OR', 0x03, 100, 25, 0x00, 125, 0),
    ('XOR', 0x04, 100, 25, 0x00, 125, 0),
    ('NOT', 0x05, 100, 25, 0x04, 4294967195, 0),
    ('SHL', 0x06, 100, 0, 0x00, 200, 0),
    ('SHR', 0x07, 100, 0, 0x00, 50, 0),
    ('DIV', 0x09, 100, 0, 0x05, 4294967295, 100),
    ('MUL', 0x0a, 4294967295, 4294967295, 0x10, 1, 4294967294),
    ('ADD', 0x00, 4294967295, 1, 0x18, 0, 0),
    ('ADD', 0x00, 2147483647, 1, 0x06, 2147483648, 0),
    ('SUB', 0x01, 0, 1, 0x14, 4294967295, 0),
    ('DIV', 0x09, 4294967295, 2147483648, 0x00, 1, 2147483647),
    ('DIV', 0x09, 0, 1, 0x08, 0, 0),
    ('SHL', 0x06, 2147483648, 0, 0x18, 0, 0),
    ('SHR', 0x07, 1, 0, 0x18, 0, 0),
    ('DIV', 0x09, 0, 4294967295, 0x08, 0, 0),
    ('DIV', 0x09, 4294967294, 4294967295, 0x08, 0, 4294967294),
    ('DIV', 0x09, 4294967295, 4294967295, 0x00, 1, 0),
    ('ADC', 0x08, 4294967295, 0, 0x18, 0, 0),
    ('ADC', 0x08, 2147483647, 0, 0x06, 2147483648, 0),
]
passed = 0
for name, cmd, a, b, status, result, aux in TESTS:
    got = calculate(cmd, a, b)
    expected = (status, result, aux)
    ok = got == expected
    passed += int(ok)
    print('PASS' if ok else 'FAIL', name, a, b, 'RX:', got)
    if not ok:
        print('EXPECTED:', expected)
print('TOTAL PASSED =', passed)
print('TOTAL FAILED =', len(TESTS) - passed)
