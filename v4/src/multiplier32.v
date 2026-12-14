`timescale 1ns/1ps

module multiplier32(
    input CLK,
    input RESET,
    input START,

    input [31:0] A,
    input [31:0] B,

    output reg [63:0] Product,
    output reg BUSY,
    output reg DONE
);

reg [31:0] Multiplicand;
reg [5:0] Count;

wire [32:0] Sum;

assign Sum = {1'b0, Product[63:32]} +
             {1'b0, Multiplicand};

always @(posedge CLK) begin

    if (RESET) begin

        Product      <= 64'b0;
        Multiplicand <= 32'b0;
        Count        <= 6'b0;
        BUSY         <= 1'b0;
        DONE         <= 1'b0;

    end else begin

        DONE <= 1'b0;

        if (START && !BUSY) begin

            Multiplicand <= A;
            Product <= {32'b0, B};
            Count   <= 6'd0;

            BUSY <= 1'b1;

        end else if (BUSY) begin

            if (Product[0] == 1'b1) begin

                Product <= {Sum, Product[31:1]};

            end else begin

                Product <= Product >> 1;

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