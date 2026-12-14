`timescale 1ns/1ps

(* top *) module main(

    (* iopad_external_pin, clkbuf_inhibit *)
    input CLK,

    (* iopad_external_pin *)
    output CLK_en,

    // PLL configuration
    (* iopad_external_pin *)
    output pll_en,

    (* iopad_external_pin *)
    output pll_bypass,

    (* iopad_external_pin *)
    output pll_clk_selection,

    (* iopad_external_pin *)
    output [5:0] pll_refdiv,

    (* iopad_external_pin *)
    output [11:0] pll_fbdiv,

    (* iopad_external_pin *)
    output [2:0] pll_postdiv1,

    (* iopad_external_pin *)
    output [2:0] pll_postdiv2,

    // Physical communication pins
    (* iopad_external_pin *)
    input RESET,

    (* iopad_external_pin *)
    input SPI_SCLK,

    (* iopad_external_pin *)
    input SPI_CS_N,

    (* iopad_external_pin *)
    input SPI_MOSI,

    (* iopad_external_pin *)
    output SPI_MISO,

    (* iopad_external_pin *)
    output SPI_MISO_en
);

// Oscillator enable
assign CLK_en = 1'b1;

// Configure PLL for 25 MHz
assign pll_en = 1'b1;
assign pll_bypass = 1'b0;
assign pll_clk_selection = 1'b0;

assign pll_refdiv   = 6'd1;
assign pll_fbdiv    = 12'd21;
assign pll_postdiv1 = 3'd7;
assign pll_postdiv2 = 3'd6;

// Synchronize external reset
reg [1:0] ResetSync;

always @(posedge CLK) begin
    ResetSync <= {ResetSync[0], RESET};
end

wire ResetInternal;

assign ResetInternal = ResetSync[1];

// Internal ALU signals
wire [31:0] A;
wire [31:0] B;

wire [2:0] S;
wire Cin;

wire START;
wire BUSY;
wire DONE;

wire [31:0] Result;
wire [31:0] ResultHigh;
wire [31:0] Remainder;

wire Carry;
wire Zero;
wire Negative;
wire Overflow;
wire DivZero;

// SPI communication module
spi_slave SPI(

    .CLK(CLK),
    .RESET(ResetInternal),

    .SPI_SCLK(SPI_SCLK),
    .SPI_CS_N(SPI_CS_N),
    .SPI_MOSI(SPI_MOSI),

    .SPI_MISO(SPI_MISO),
    .SPI_MISO_en(SPI_MISO_en),

    .A(A),
    .B(B),
    .S(S),
    .Cin(Cin),

    .START(START),
    .DONE(DONE),

    .Result(Result),
    .ResultHigh(ResultHigh),
    .Remainder(Remainder),

    .Carry(Carry),
    .Zero(Zero),
    .Negative(Negative),
    .Overflow(Overflow),
    .DivZero(DivZero)
);

// Optimized ALU
alu32_top ALU(

    .CLK(CLK),
    .RESET(ResetInternal),
    .START(START),

    .A(A),
    .B(B),
    .S(S),
    .Cin(Cin),

    .Result(Result),
    .ResultHigh(ResultHigh),
    .Remainder(Remainder),

    .Carry(Carry),
    .Zero(Zero),
    .Negative(Negative),
    .Overflow(Overflow),
    .DivZero(DivZero),

    .BUSY(BUSY),
    .DONE(DONE)
);

endmodule