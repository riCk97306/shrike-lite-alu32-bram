`timescale 1ns/1ps

module alu32_top(

    input CLK,
    input RESET,
    input START,

    input [31:0] A,
    input [31:0] B,

    input [2:0] S,
    input Cin,

    output [31:0] Result,
    output [31:0] ResultHigh,
    output [31:0] Remainder,

    output Carry,
    output Zero,
    output Negative,
    output reg Overflow,
    output reg DivZero,

    output reg BUSY,
    output reg DONE
);

// Operation modes
localparam BASIC = 2'd0;
localparam MUL   = 2'd1;
localparam DIV   = 2'd2;

reg [1:0] Mode;

// Shared working registers
reg [31:0] HI;
reg [31:0] LO;
reg [31:0] Operand;

reg [4:0] Count;
reg BasicCarry;

// Shared arithmetic unit
wire [31:0] X;
wire [31:0] Y;

wire Subtract;
wire CarryIn;

wire [31:0] Y_Modified;
wire [33:0] ExtendedSum;
wire [32:0] Sum;

wire MulActive;
wire DivActive;

assign MulActive = BUSY && (Mode == MUL);
assign DivActive = BUSY && (Mode == DIV);

// Select first arithmetic operand
assign X = MulActive ? HI :
           DivActive ? {HI[30:0], LO[31]} :
           A;

// Select second arithmetic operand
assign Y = MulActive ?
           (LO[0] ? Operand : 32'b0) :
           DivActive ? Operand : B;

// Select addition or subtraction
assign Subtract = DivActive ||
                  (!BUSY && S == 3'b001);

// Two's complement carry input
assign CarryIn = Subtract ||
                 (!BUSY && S == 3'b000 && Cin);

assign Y_Modified = Y ^ {32{Subtract}};

// One shared arithmetic circuit
assign ExtendedSum =
    {1'b0, X, 1'b1} +
    {1'b0, Y_Modified, CarryIn};

assign Sum = ExtendedSum[33:1];

// Output selection
assign Result = LO;

assign ResultHigh =
    (Mode == MUL) ? HI : 32'b0;

assign Remainder =
    (Mode == DIV) ? HI : 32'b0;

assign Carry =
    (Mode == MUL) ? (|HI) : BasicCarry;

assign Zero = (LO == 32'b0);
assign Negative = LO[31];

// Main sequential controller
always @(posedge CLK) begin

    if (RESET) begin

        Mode       <= BASIC;

        HI         <= 32'b0;
        LO         <= 32'b0;
        Operand    <= 32'b0;

        Count      <= 5'b0;

        BasicCarry <= 1'b0;
        Overflow   <= 1'b0;
        DivZero    <= 1'b0;

        BUSY       <= 1'b0;
        DONE       <= 1'b0;

    end else begin

        DONE <= 1'b0;

        // Accept new operation
        if (!BUSY && START) begin

            Count      <= 5'b0;
            BasicCarry <= 1'b0;
            Overflow   <= 1'b0;
            DivZero    <= 1'b0;

            // Multiplication
            if (Cin && S == 3'b010) begin

                Mode    <= MUL;
                HI      <= 32'b0;
                LO      <= B;
                Operand <= A;
                BUSY    <= 1'b1;

            end

            // Division
            else if (Cin && S == 3'b001) begin

                Mode <= DIV;

                if (B == 32'b0) begin

                    LO      <= 32'hFFFFFFFF;
                    HI      <= A;
                    DivZero <= 1'b1;
                    BUSY    <= 1'b0;
                    DONE    <= 1'b1;

                end else begin

                    HI      <= 32'b0;
                    LO      <= A;
                    Operand <= B;
                    BUSY    <= 1'b1;

                end

            end

            // Basic ALU operations
            else begin

                Mode <= BASIC;
                HI   <= 32'b0;

                case (S)

                    3'b000: begin

                        LO <= Sum[31:0];
                        BasicCarry <= Sum[32];

                        Overflow <=
                            ~(A[31] ^ B[31]) &
                            (A[31] ^ Sum[31]);

                    end

                    3'b001: begin

                        LO <= Sum[31:0];

                        BasicCarry <= ~Sum[32];

                        Overflow <=
                            (A[31] ^ B[31]) &
                            (A[31] ^ Sum[31]);

                    end

                    3'b010: LO <= A & B;

                    3'b011: LO <= A | B;

                    3'b100: LO <= A ^ B;

                    3'b101: LO <= ~A;

                    3'b110: begin

                        LO <= A << 1;
                        BasicCarry <= A[31];

                    end

                    3'b111: begin

                        LO <= A >> 1;
                        BasicCarry <= A[0];

                    end

                    default: LO <= 32'b0;

                endcase

                BUSY <= 1'b0;
                DONE <= 1'b1;

            end

        end

        // Sequential multiplication
        else if (MulActive) begin

            {HI, LO} <= {Sum, LO[31:1]};

            Count <= Count + 1'b1;

            if (Count == 5'd31) begin

                BUSY <= 1'b0;
                DONE <= 1'b1;

            end

        end

        // Sequential restoring division
        else if (DivActive) begin

            if (Sum[32]) begin

                HI <= Sum[31:0];
                LO <= {LO[30:0], 1'b1};

            end else begin

                HI <= X;
                LO <= {LO[30:0], 1'b0};

            end

            Count <= Count + 1'b1;

            if (Count == 5'd31) begin

                BUSY <= 1'b0;
                DONE <= 1'b1;

            end

        end

    end

end

endmodule