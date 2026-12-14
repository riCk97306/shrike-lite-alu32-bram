`timescale 1ns/1ps
// V3: 32-bit ALU with one reusable 8-bit arithmetic/logic datapath.
// START is sampled when BUSY=0. DONE pulses for one clock.
// Operands are unsigned; Overflow describes signed ADD/ADC/SUB.
// Carry is carry-out for ADD/ADC, borrow for SUB, shifted-out bit
// for SHL/SHR, and nonzero upper word for MUL. DIV carry is zero.
module alu32_top (
    input wire CLK, RESET, START,
    input wire [31:0] A, B,
    input wire [2:0] S,
    input wire Cin,
    output wire [31:0] Result, ResultHigh, Remainder,
    output wire Carry, Zero, Negative,
    output reg Overflow, DivZero,
    output wire BUSY,
    output reg DONE
);
    localparam [1:0] BASIC=2'd0, MUL=2'd1, DIV=2'd2;
    localparam [2:0] IDLE=3'd0, BYTE_OP=3'd1,
                     MUL_PREP=3'd2, SHIFT_R=3'd3, SHIFT_L=3'd4;

    reg [1:0] Mode;
    reg [2:0] State, Op;
    reg [31:0] HI, LO, Operand;
    reg [1:0] ByteCount;
    reg [4:0] Iteration;
    reg CarryByte, BasicCarry, Restore;

    // Only the low byte participates in arithmetic each cycle.
    // Rotating both registers returns them to their normal order
    // after four cycles, avoiding variable-width indexing/muxes.
    wire Subtract = (Mode==DIV && !Restore) ||
                    (Mode==BASIC && Op==3'b001);
    wire [7:0] X = HI[7:0];
    wire [7:0] Y = Operand[7:0];
    wire [7:0] Ymod = Y ^ {8{Subtract}};
    // A single carry chain implements X + Ymod + CarryByte.
    wire [9:0] Extended = {1'b0,X,1'b1} + {1'b0,Ymod,CarryByte};
    wire [8:0] Sum = Extended[9:1];

    reg [7:0] ByteResult;
    always @* begin
        ByteResult = Sum[7:0];
        if (Mode==BASIC) begin
            case (Op)
                3'b010: ByteResult = X & Y;
                3'b011: ByteResult = X | Y;
                3'b100: ByteResult = X ^ Y;
                3'b101: ByteResult = ~X;
                default: ByteResult = Sum[7:0];
            endcase
        end
    end

    assign BUSY = (State != IDLE);
    assign Result = (Mode==BASIC) ? HI : LO;
    assign ResultHigh = (Mode==MUL) ? HI : 32'b0;
    assign Remainder = (Mode==DIV) ? HI : 32'b0;
    assign Carry = (Mode==MUL) ? (|HI) : BasicCarry;
    assign Zero = (Result==32'b0);
    assign Negative = Result[31];

    always @(posedge CLK) begin
        if (RESET) begin
            State <= IDLE;
            Mode <= BASIC;
            Op <= 3'b000;
            HI <= 32'b0;
            LO <= 32'b0;
            ByteCount <= 2'b0;
            Iteration <= 5'b0;
            CarryByte <= 1'b0;
            BasicCarry <= 1'b0;
            Restore <= 1'b0;
            Overflow <= 1'b0;
            DivZero <= 1'b0;
            DONE <= 1'b0;
            // Operand need not be reset: loaded before each use.
        end else begin
            DONE <= 1'b0;
            case (State)
                IDLE: begin
                    if (START) begin
                        Op <= S;
                        ByteCount <= 2'b0;
                        Iteration <= 5'b0;
                        CarryByte <= 1'b0;
                        BasicCarry <= 1'b0;
                        Overflow <= 1'b0;
                        DivZero <= 1'b0;
                        Restore <= 1'b0;
                        if (Cin && S==3'b010) begin
                            // Unsigned multiplication, 32 iterations.
                            Mode <= MUL;
                            HI <= 32'b0;
                            LO <= B;
                            Operand <= A;
                            State <= MUL_PREP;
                        end else if (Cin && S==3'b001) begin
                            // Unsigned restoring division.
                            Mode <= DIV;
                            Operand <= B;
                            if (B==32'b0) begin
                                HI <= A;
                                LO <= 32'hFFFFFFFF;
                                DivZero <= 1'b1;
                                DONE <= 1'b1;
                            end else begin
                                HI <= 32'b0;
                                LO <= A;
                                State <= SHIFT_L;
                            end
                        end else begin
                            Mode <= BASIC;
                            HI <= A;
                            Operand <= B;
                            CarryByte <= (S==3'b001) ||
                                         (S==3'b000 && Cin);
                            case (S)
                                3'b110: State <= SHIFT_L;
                                3'b111: State <= SHIFT_R;
                                default: State <= BYTE_OP;
                            endcase
                        end
                    end
                end

                BYTE_OP: begin
                    // Process LSB first. Carry propagates between bytes.
                    HI <= {ByteResult, HI[31:8]};
                    Operand <= {Operand[7:0], Operand[31:8]};
                    CarryByte <= Sum[8];
                    ByteCount <= ByteCount + 2'd1;
                    if (ByteCount==2'd3) begin
                        if (Mode==BASIC) begin
                            if (Op==3'b000 || Op==3'b001) begin
                                BasicCarry <= Subtract ? ~Sum[8] : Sum[8];
                                // Last byte contains original sign bits.
                                Overflow <= (X[7]^ByteResult[7]) &
                                    (Subtract ? (X[7]^Y[7]) : ~(X[7]^Y[7]));
                            end
                            State <= IDLE;
                            DONE <= 1'b1;
                        end else if (Mode==MUL) begin
                            State <= SHIFT_R;
                        end else begin
                            if (!Restore && !Sum[8]) begin
                                // Negative subtraction: add divisor back.
                                Restore <= 1'b1;
                                CarryByte <= 1'b0;
                                // ByteCount naturally wraps to zero.
                            end else begin
                                // Quotient bit is one only for successful subtract.
                                LO[0] <= !Restore;
                                Restore <= 1'b0;
                                if (Iteration==5'd31) begin
                                    State <= IDLE;
                                    DONE <= 1'b1;
                                end else begin
                                    Iteration <= Iteration + 5'd1;
                                    State <= SHIFT_L;
                                end
                            end
                        end
                    end
                end

                MUL_PREP: begin
                    CarryByte <= 1'b0;
                    ByteCount <= 2'b0;
                    // Skip byte addition when multiplier bit is zero.
                    if (LO[0]) State <= BYTE_OP;
                    else State <= SHIFT_R;
                end

                SHIFT_R: begin
                    if (Mode==MUL) begin
                        HI <= {CarryByte,HI[31:1]};
                        LO <= {HI[0],LO[31:1]};
                        if (Iteration==5'd31) begin
                            State <= IDLE;
                            DONE <= 1'b1;
                        end else begin
                            Iteration <= Iteration + 5'd1;
                            State <= MUL_PREP;
                        end
                    end else begin
                        HI <= {1'b0,HI[31:1]};
                        BasicCarry <= HI[0];
                        State <= IDLE;
                        DONE <= 1'b1;
                    end
                end

                SHIFT_L: begin
                    if (Mode==DIV) begin
                        HI <= {HI[30:0],LO[31]};
                        LO <= {LO[30:0],1'b0};
                        ByteCount <= 2'b0;
                        CarryByte <= 1'b1;
                        Restore <= 1'b0;
                        State <= BYTE_OP;
                    end else begin
                        HI <= {HI[30:0],1'b0};
                        BasicCarry <= HI[31];
                        State <= IDLE;
                        DONE <= 1'b1;
                    end
                end

                default: State <= IDLE;
            endcase
        end
    end
endmodule
