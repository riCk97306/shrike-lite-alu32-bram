`timescale 1ns/1ps
// V4: 32-bit external ALU, one-bit serial datapath.
// Drop-in V3 interface. START accepted only when idle. DONE pulses once.
// Results and flags are valid when DONE is asserted (or until next START).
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
    localparam [2:0] IDLE=3'd0, BIT_OP=3'd1, MUL_PREP=3'd2,
                     SHIFT_R=3'd3, DIV_PREP=3'd4;

    reg [1:0] Mode;
    reg [2:0] State, Op;
    reg [31:0] HI, LO, Operand;
    reg [4:0] BitCount, Iteration;
    reg CarryBit, BasicCarry, Restore, ShiftBit;

    // Division's left shift is folded into its serial subtraction:
    // x[0] = incoming dividend bit, x[i] = previous remainder bit i-1.
    // SHL likewise uses a delayed bit. HI never needs a parallel left shift.
    wire DivShift = (Mode==DIV && !Restore);
    wire BasicLeft = (Mode==BASIC && Op==3'b110);
    wire Subtract = DivShift || (Mode==BASIC && Op==3'b001);
    wire X = DivShift ? ShiftBit : HI[0];
    wire Y = Operand[0];
    wire Ymod = Y ^ Subtract;

    // One full adder reused for ADD, ADC, SUB, MUL, DIV and restore.
    wire SumBit = X ^ Ymod ^ CarryBit;
    wire CarryOut = (X & Ymod) | ((X ^ Ymod) & CarryBit);

    reg BitResult;
    always @* begin
        BitResult = SumBit;
        if (Mode==BASIC) begin
            case (Op)
                3'b010: BitResult = X & Y;
                3'b011: BitResult = X | Y;
                3'b100: BitResult = X ^ Y;
                3'b101: BitResult = ~X;
                3'b110: BitResult = ShiftBit;
                default: BitResult = SumBit;
            endcase
        end
    end

    // Shared right-shift path for arithmetic and multiplication/SHR.
    wire HIShift = (State==BIT_OP || State==SHIFT_R);
    wire HIIn = (State==BIT_OP) ? BitResult :
                ((Mode==MUL) ? CarryBit : 1'b0);
    assign BUSY = (State!=IDLE);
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
            Op <= 3'b0;
            HI <= 32'b0;
            BitCount <= 5'b0;
            Iteration <= 5'b0;
            CarryBit <= 1'b0;
            BasicCarry <= 1'b0;
            Restore <= 1'b0;
            ShiftBit <= 1'b0;
            Overflow <= 1'b0;
            DivZero <= 1'b0;
            DONE <= 1'b0;
            // LO and Operand are loaded before use; BASIC masks LO on reset.
        end else begin
            DONE <= 1'b0;
            if (HIShift) HI <= {HIIn,HI[31:1]};
            case (State)
                IDLE: if (START) begin
                    Op <= S;
                    BitCount <= 5'b0;
                    Iteration <= 5'b0;
                    CarryBit <= 1'b0;
                    BasicCarry <= 1'b0;
                    Restore <= 1'b0;
                    ShiftBit <= 1'b0;
                    Overflow <= 1'b0;
                    DivZero <= 1'b0;
                    if (Cin && S==3'b010) begin
                        Mode <= MUL;
                        HI <= 32'b0;
                        LO <= B;
                        Operand <= A;
                        State <= MUL_PREP;
                    end else if (Cin && S==3'b001) begin
                        Mode <= DIV;
                        Operand <= B;
                        if (B==32'b0) begin
                            HI <= A;
                            LO <= 32'hffffffff;
                            DivZero <= 1'b1;
                            DONE <= 1'b1;
                        end else begin
                            HI <= 32'b0;
                            LO <= A;
                            State <= DIV_PREP;
                        end
                    end else begin
                        Mode <= BASIC;
                        HI <= A;
                        Operand <= B;
                        CarryBit <= (S==3'b001) || (S==3'b000 && Cin);
                        if (S==3'b111) State <= SHIFT_R;
                        else State <= BIT_OP;
                    end
                end

                BIT_OP: begin
                    // LSB first: rotate the operand, shift the computed bit
                    // into HI's MSB. After 32 cycles order is restored.
                    Operand <= {Operand[0],Operand[31:1]};
                    ShiftBit <= HI[0];
                    CarryBit <= CarryOut;
                    BitCount <= BitCount + 5'd1;
                    if (BitCount==5'd31) begin
                        if (Mode==BASIC) begin
                            if (Op==3'b000 || Op==3'b001) begin
                                BasicCarry <= Subtract ? ~CarryOut : CarryOut;
                                Overflow <= (X^BitResult) &
                                    (Subtract ? (X^Y) : ~(X^Y));
                            end else if (BasicLeft) begin
                                BasicCarry <= HI[0]; // original A[31]
                            end
                            State <= IDLE;
                            DONE <= 1'b1;
                        end else if (Mode==MUL) begin
                            State <= SHIFT_R;
                        end else begin
                            // Before each division step the shifted remainder
                            // fits in 32 bits (at most 32 dividend bits consumed).
                            if (!Restore && !CarryOut) begin
                                Restore <= 1'b1;
                                CarryBit <= 1'b0;
                            end else begin
                                LO[0] <= !Restore;
                                Restore <= 1'b0;
                                if (Iteration==5'd31) begin
                                    State <= IDLE;
                                    DONE <= 1'b1;
                                end else begin
                                    Iteration <= Iteration + 5'd1;
                                    State <= DIV_PREP;
                                end
                            end
                        end
                    end
                end

                MUL_PREP: begin
                    CarryBit <= 1'b0;
                    BitCount <= 5'b0;
                    // A zero multiplier bit skips the serial addition.
                    if (LO[0]) State <= BIT_OP;
                    else State <= SHIFT_R;
                end

                SHIFT_R: begin
                    if (Mode==MUL) begin
                        LO <= {HI[0],LO[31:1]};
                        if (Iteration==5'd31) begin
                            State <= IDLE;
                            DONE <= 1'b1;
                        end else begin
                            Iteration <= Iteration + 5'd1;
                            State <= MUL_PREP;
                        end
                    end else begin
                        BasicCarry <= HI[0];
                        State <= IDLE;
                        DONE <= 1'b1;
                    end
                end

                DIV_PREP: begin
                    // Seed the delayed dividend bit; no parallel HI left shift.
                    ShiftBit <= LO[31];
                    LO <= {LO[30:0],1'b0};
                    BitCount <= 5'b0;
                    CarryBit <= 1'b1;
                    Restore <= 1'b0;
                    State <= BIT_OP;
                end

                default: State <= IDLE;
            endcase
        end
    end
endmodule
