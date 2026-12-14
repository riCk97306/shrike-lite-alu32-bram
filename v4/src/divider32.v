`timescale 1ns/1ps

module divider32(
    input CLK,
    input RESET,
    input START,

    input [31:0] A,
    input [31:0] B,

    output reg [31:0] Quotient,
    output reg [31:0] Remainder,

    output reg BUSY,
    output reg DONE,
    output reg DivZero
);

reg [31:0] Divisor;
reg [5:0] Count;

wire [32:0] Shifted;
wire [32:0] Difference;

assign Shifted = {Remainder, Quotient[31]};

assign Difference = Shifted - {1'b0, Divisor};

always @(posedge CLK) begin

    if (RESET) begin

        Quotient  <= 32'b0;
        Remainder <= 32'b0;
        Divisor   <= 32'b0;
        Count     <= 6'b0;

        BUSY    <= 1'b0;
        DONE    <= 1'b0;
        DivZero <= 1'b0;

    end else begin

        DONE <= 1'b0;

        if (START && !BUSY) begin

            Count <= 6'd0;

            // Division by zero
            if (B == 32'b0) begin

                Quotient  <= 32'hFFFFFFFF;
                Remainder <= A;

                DivZero <= 1'b1;
                BUSY    <= 1'b0;
                DONE    <= 1'b1;

            end else begin

                Quotient  <= A;
                Remainder <= 32'b0;
                Divisor   <= B;

                DivZero <= 1'b0;
                BUSY    <= 1'b1;

            end

        end else if (BUSY) begin

            if (Difference[32]) begin

                Remainder <= Shifted[31:0];

                Quotient <= {
                    Quotient[30:0], 1'b0
                };

            end else begin

                Remainder <= Difference[31:0];

                Quotient <= {
                    Quotient[30:0], 1'b1
                };

            end

            Count <= Count + 1'b1;

            if (Count == 6'd31) begin

                BUSY <= 1'b0;
                DONE <= 1'b1;

            end

        end

    end

end

endmodule