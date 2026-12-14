`timescale 1ns/1ps

module alu32_top(

    input CLK,
    input RESET,
    input START,

    input [31:0] A,
    input [31:0] B,

    input [2:0] S,
    input Cin,

    output reg [31:0] Result,
    output reg [31:0] ResultHigh,
    output reg [31:0] Remainder,

    output reg Carry,
    output Zero,
    output Negative,
    output reg Overflow,
    output reg DivZero,

    output reg BUSY,
    output reg DONE
);

// FSM states
localparam IDLE     = 2'd0;
localparam MUL_WAIT = 2'd1;
localparam DIV_WAIT = 2'd2;

reg [1:0] State;

// Basic ALU signals
wire [31:0] BasicResult;
wire BasicCarry;
wire BasicZero;
wire BasicNegative;
wire BasicOverflow;

// Multiplier signals
wire [63:0] Product;
wire MulBusy;
wire MulDone;
wire MulStart;

// Divider signals
wire [31:0] DivQuotient;
wire [31:0] DivRemainder;
wire DivBusy;
wire DivDone;
wire DivError;
wire DivStart;

// Operation selection
assign MulStart = !RESET &&
                  (State == IDLE) &&
                  START && Cin &&
                  (S == 3'b010);

assign DivStart = !RESET &&
                  (State == IDLE) &&
                  START && Cin &&
                  (S == 3'b001);

// Basic ALU module
alu32 basic_alu(

    .A(A),
    .B(B),
    .S(S),
    .Cin(Cin),

    .Result(BasicResult),
    .Carry(BasicCarry),
    .Zero(BasicZero),
    .Negative(BasicNegative),
    .Overflow(BasicOverflow)
);

// Multiplier module
multiplier32 multiplier(

    .CLK(CLK),
    .RESET(RESET),
    .START(MulStart),

    .A(A),
    .B(B),

    .Product(Product),
    .BUSY(MulBusy),
    .DONE(MulDone)
);

// Divider module
divider32 divider(

    .CLK(CLK),
    .RESET(RESET),
    .START(DivStart),

    .A(A),
    .B(B),

    .Quotient(DivQuotient),
    .Remainder(DivRemainder),

    .BUSY(DivBusy),
    .DONE(DivDone),
    .DivZero(DivError)
);

// Output status flags
assign Zero = (Result == 32'b0);
assign Negative = Result[31];

// Main control unit
always @(posedge CLK) begin

    if (RESET) begin

        State      <= IDLE;

        Result     <= 32'b0;
        ResultHigh <= 32'b0;
        Remainder  <= 32'b0;

        Carry      <= 1'b0;
        Overflow   <= 1'b0;
        DivZero    <= 1'b0;

        BUSY       <= 1'b0;
        DONE       <= 1'b0;

    end else begin

        DONE <= 1'b0;

        case (State)

            IDLE: begin

                BUSY <= 1'b0;

                if (START) begin

                    ResultHigh <= 32'b0;
                    Remainder  <= 32'b0;
                    Carry      <= 1'b0;
                    Overflow   <= 1'b0;
                    DivZero    <= 1'b0;

                    // Multiplication
                    if (Cin && S == 3'b010) begin

                        BUSY  <= 1'b1;
                        State <= MUL_WAIT;

                    end

                    // Division
                    else if (Cin && S == 3'b001) begin

                        BUSY  <= 1'b1;
                        State <= DIV_WAIT;

                    end

                    // Basic ALU operations
                    else begin

                        Result   <= BasicResult;
                        Carry    <= BasicCarry;
                        Overflow <= BasicOverflow;

                        BUSY <= 1'b0;
                        DONE <= 1'b1;

                    end

                end

            end

            // Wait for multiplier
            MUL_WAIT: begin

                if (MulDone) begin

                    Result     <= Product[31:0];
                    ResultHigh <= Product[63:32];

                    Carry <= |Product[63:32];

                    BUSY  <= 1'b0;
                    DONE  <= 1'b1;
                    State <= IDLE;

                end

            end

            // Wait for divider
            DIV_WAIT: begin

                if (DivDone) begin

                    Result    <= DivQuotient;
                    Remainder <= DivRemainder;
                    DivZero   <= DivError;

                    BUSY  <= 1'b0;
                    DONE  <= 1'b1;
                    State <= IDLE;

                end

            end

            default: begin

                State <= IDLE;
                BUSY  <= 1'b0;

            end

        endcase

    end

end

endmodule