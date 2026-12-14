`timescale 1ns/1ps

module alu32(
    input [31:0] A,
    input [31:0] B,
    input [2:0] S,
    input Cin,

    output reg [31:0] Result,
    output reg Carry,
    output Zero,
    output Negative,
    output reg Overflow
);

always @(*) begin

    Result = 32'b0;
    Carry = 1'b0;
    Overflow = 1'b0;

    case (S)

        3'b000: begin
            {Carry, Result} =
                {1'b0, A} + {1'b0, B} + {32'b0, Cin};

            Overflow = ~(A[31] ^ B[31]) &
                        (A[31] ^ Result[31]);
        end

        3'b001: begin
            {Carry, Result} =
                {1'b0, A} - {1'b0, B};

            Overflow = (A[31] ^ B[31]) &
                       (A[31] ^ Result[31]);
        end

        3'b010: Result = A & B;
        3'b011: Result = A | B;
        3'b100: Result = A ^ B;
        3'b101: Result = ~A;

        3'b110: begin
            Result = A << 1;
            Carry = A[31];
        end

        3'b111: begin
            Result = A >> 1;
            Carry = A[0];
        end

        default: Result = 32'b0;

    endcase
end

assign Zero = (Result == 32'b0);
assign Negative = Result[31];

endmodule