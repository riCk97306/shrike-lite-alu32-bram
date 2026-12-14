`timescale 1ns/1ps

module main_tb;

reg CLK = 0;
reg RESET = 1;

reg SPI_SCLK = 0;
reg SPI_CS_N = 1;
reg SPI_MOSI = 0;

wire SPI_MISO;
wire SPI_MISO_en;

integer Passed = 0;
integer Failed = 0;

// 25 MHz FPGA clock
always #20 CLK = ~CLK;

main dut(

    .CLK(CLK),
    .RESET(RESET),

    .SPI_SCLK(SPI_SCLK),
    .SPI_CS_N(SPI_CS_N),
    .SPI_MOSI(SPI_MOSI),

    .SPI_MISO(SPI_MISO),
    .SPI_MISO_en(SPI_MISO_en)
);

// SPI transfer: 500 kHz, Mode 0
task spi_transfer;

    input [71:0] TX_Data;
    output [71:0] RX_Data;

    integer i;

    begin

        SPI_CS_N = 0;
        #1000;

        for (i = 71; i >= 0; i = i - 1)
        begin

            SPI_MOSI = TX_Data[i];

            #1000;

            SPI_SCLK = 1;

            #500;

            RX_Data[i] = SPI_MISO_en ?
                         SPI_MISO : 1'b0;

            #500;

            SPI_SCLK = 0;

        end

        #1000;
        SPI_CS_N = 1;

        #1000;

    end

endtask

task test_alu;

    input [7:0] CMD;
    input [31:0] A;
    input [31:0] B;

    input [31:0] Expected;
    input [31:0] ExpectedAux;
    input [7:0] ExpectedStatus;

    reg [71:0] Received;

    begin

        // Send operands
        spi_transfer(
            {CMD, A, B},
            Received
        );

        // Allow calculation to complete
        #10000;

        // Read response
        spi_transfer(
            72'b0,
            Received
        );

        if (Received === {
            ExpectedStatus,
            Expected,
            ExpectedAux
        }) begin

            Passed = Passed + 1;

            $display(
                "PASS: CMD=%h A=%d B=%d Result=%d Aux=%d Status=%h",
                CMD, A, B,
                Received[63:32],
                Received[31:0],
                Received[71:64]
            );

        end else begin

            Failed = Failed + 1;

            $display(
                "FAIL: CMD=%h Received=%h",
                CMD, Received
            );

        end

        #1000;

    end

endtask

initial begin

    $dumpfile("main.vcd");
    $dumpvars(0, main_tb);

    #1000;
    RESET = 0;
    #1000;

    // ADD
    test_alu(8'h00, 100, 25,
             125, 0, 8'h00);

    // ADC
    test_alu(8'h08, 100, 25,
             126, 0, 8'h00);

    // SUB
    test_alu(8'h01, 100, 25,
             75, 0, 8'h00);

    // DIV
    test_alu(8'h09, 100, 3,
             33, 1, 8'h00);

    // MUL
    test_alu(8'h0A, 100, 25,
             2500, 0, 8'h00);

    // AND
    test_alu(8'h02, 100, 25,
             0, 0, 8'h08);

    // OR
    test_alu(8'h03, 100, 25,
             125, 0, 8'h00);

    // XOR
    test_alu(8'h04, 100, 25,
             125, 0, 8'h00);

    // NOT
    test_alu(8'h05, 100, 25,
             32'hFFFFFF9B, 0, 8'h04);

    // SHL
    test_alu(8'h06, 100, 0,
             200, 0, 8'h00);

    // SHR
    test_alu(8'h07, 100, 0,
             50, 0, 8'h00);

    // Division by zero
    test_alu(8'h09, 100, 0,
             32'hFFFFFFFF, 100, 8'h05);

    // Full 64-bit multiplication
    test_alu(8'h0A, 32'hFFFFFFFF,
             32'hFFFFFFFF,
             1, 32'hFFFFFFFE, 8'h10);

    $display("-------------------------");
    $display("TOTAL PASSED = %0d", Passed);
    $display("TOTAL FAILED = %0d", Failed);
    $display("-------------------------");

    $finish;

end

endmodule