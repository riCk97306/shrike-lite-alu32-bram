`timescale 1ns/1ps

module spi_slave(
    input CLK,
    input RESET,

    input SPI_SCLK,
    input SPI_CS_N,
    input SPI_MOSI,

    output SPI_MISO,
    output SPI_MISO_en,

    output [31:0] A,
    output [31:0] B,
    output [2:0] S,
    output Cin,

    output reg START,

    input DONE,
    input [31:0] Result,
    input [31:0] ResultHigh,
    input [31:0] Remainder,

    input Carry,
    input Zero,
    input Negative,
    input Overflow,
    input DivZero
);

// Shared receive/transmit register
reg [71:0] Frame;
reg [6:0] Count;

// Communication states
localparam RX   = 2'd0;
localparam WAIT = 2'd1;
localparam TX   = 2'd2;

reg [1:0] State;

// Synchronize asynchronous SPI inputs
reg [2:0] SclkSync;
reg [2:0] CsSync;
reg [1:0] MosiSync;

wire SclkRise;
wire SclkFall;
wire CsRise;

assign SclkRise = SclkSync[1] & ~SclkSync[2];
assign SclkFall = ~SclkSync[1] & SclkSync[2];
assign CsRise   = CsSync[1] & ~CsSync[2];

// ALU input connections
assign A   = Frame[63:32];
assign B   = Frame[31:0];
assign S   = Frame[66:64];
assign Cin = Frame[67];

// SPI output
assign SPI_MISO = Frame[71];

assign SPI_MISO_en =
    !RESET && !SPI_CS_N && (State == TX);

// Auxiliary result
wire [31:0] Auxiliary;

assign Auxiliary = ResultHigh | Remainder;

// Status byte
wire [7:0] Status;

assign Status = {
    3'b000,
    Carry,
    Zero,
    Negative,
    Overflow,
    DivZero
};

always @(posedge CLK) begin

    if (RESET) begin

        SclkSync <= 3'b000;
        CsSync   <= 3'b111;
        MosiSync <= 2'b00;

    end else begin

        SclkSync <= {SclkSync[1:0], SPI_SCLK};
        CsSync   <= {CsSync[1:0], SPI_CS_N};
        MosiSync <= {MosiSync[0], SPI_MOSI};

    end

end

// SPI communication controller
always @(posedge CLK) begin

    if (RESET) begin

        State <= RX;
        Count <= 7'd0;
        START <= 1'b0;

    end else begin

        START <= 1'b0;

        case (State)

            // Receive 72 bits
            RX: begin

                if (CsRise) begin

                    if (Count == 7'd72) begin

                        START <= 1'b1;
                        State <= WAIT;

                    end

                    Count <= 7'd0;

                end else if (!CsSync[1] &&
                             SclkRise) begin

                    if (Count < 7'd72) begin

                        Frame <= {
                            Frame[70:0],
                            MosiSync[1]
                        };

                        Count <= Count + 1'b1;

                    end else begin

                        // Reject oversized packets
                        Count <= 7'd73;

                    end

                end

            end

            // Wait for ALU calculation
            WAIT: begin

                if (DONE) begin

                    Frame <= {
                        Status,
                        Result,
                        Auxiliary
                    };

                    State <= TX;

                end

            end

            // Transmit result MSB first
            TX: begin

                if (CsRise) begin

                    State <= RX;
                    Count <= 7'd0;

                end else if (!CsSync[1] &&
                             SclkFall) begin

                    Frame <= {
                        Frame[70:0],
                        1'b0
                    };

                end

            end

            default: begin

                State <= RX;
                Count <= 7'd0;

            end

        endcase

    end

end

endmodule