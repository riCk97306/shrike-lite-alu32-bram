V4 - Shrike Lite 32-bit ALU with 1-bit shared datapath
Keep the known-working V3 project and bitstream backed up.
Replace only alu32_top.v in a separate project copy. Use the original V3 main.v, spi_slave.v, I/O mapping and clock25.sdc.

Simulation (PowerShell):
iverilog -g2012 -s alu32_v4_tb -o alu_v4_test.vvp alu32_top.v alu32_v4_tb.v
vvp alu_v4_test.vvp
iverilog -g2012 -s main_v4_tb -o spi_v4_test.vvp main.v alu32_top.v spi_slave.v main_v4_tb.v
vvp spi_v4_test.vvp
Expected: 1200 standalone and 25 SPI tests, zero failures. Not executed here: Icarus Verilog unavailable.

The Python behavioral mirror check_model.py passed 12859 comparisons against reference arithmetic. This does not verify RTL scheduling, synthesis or physical FPGA performance.

Synthesize and route in ForgeFPGA Workshop (import only alu32_top.v, not testbenches). Check 25 MHz timing, warnings and CLB utilization. Under 70 CLBs is an experimental goal, not guaranteed.
If successful, copy new FPGA_bitstream_MCU.bin to /alu32_v4.bin on the RP2040. Run alu_v4_hw_test.py in Thonny, without overwriting /main.py. Expected: 25 passes.
For permanent serial firmware, change only BITSTREAM to /alu32_v4.bin and the command-to-response delay (CS high between request and response) to 200 us. Keep 100 kHz SPI. Close Thonny and reboot before GUI use.
