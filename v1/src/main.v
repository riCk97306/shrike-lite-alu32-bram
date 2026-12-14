`timescale 1ns/1ps
(* top *) module main(

    (* iopad_external_pin, clkbuf_inhibit *)
    input CLK,

    (* iopad_external_pin *) output CLK_en,

    (* iopad_external_pin *) input RESET,
    (* iopad_external_pin *) input LOAD,
    (* iopad_external_pin *) input DATA_IN,
    (* iopad_external_pin *) input START,

    (* iopad_external_pin *) input S0,
    (* iopad_external_pin *) input S1,
    (* iopad_external_pin *) input S2,
    (* iopad_external_pin *) input Cin,

    (* iopad_external_pin *) input SHIFT_OUT,

    (* iopad_external_pin *) output DATA_OUT,
    (* iopad_external_pin *) output DATA_OUT_en,

    (* iopad_external_pin *) output BUSY,
    (* iopad_external_pin *) output BUSY_en,

    (* iopad_external_pin *) output DONE,
    (* iopad_external_pin *) output DONE_en
);

reg [63:0] InputRegister;
reg [100:0] OutputRegister;

wire [31:0] Result;
wire [31:0] ResultHigh;
wire [31:0] Remainder;

wire Carry;
wire Zero;
wire Negative;
wire Overflow;
wire DivZero;

wire [2:0] S;

assign S = {S2, S1, S0};

assign CLK_en = 1'b1;

assign DATA_OUT_en = 1'b1;
assign BUSY_en = 1'b1;
assign DONE_en = 1'b1;

assign DATA_OUT = OutputRegister[100];

always @(posedge CLK) begin

    if (RESET) begin

        InputRegister <= 64'b0;
        OutputRegister <= 101'b0;

    end else begin

        if (LOAD)
            InputRegister <= {
                InputRegister[62:0],
                DATA_IN
            };

        if (DONE)
            OutputRegister <= {
                Carry,
                Zero,
                Negative,
                Overflow,
                DivZero,
                ResultHigh,
                Result,
                Remainder
            };

        else if (SHIFT_OUT)
            OutputRegister <= {
                OutputRegister[99:0],
                1'b0
            };

    end

end

alu32_top ALU(

    .CLK(CLK),
    .RESET(RESET),
    .START(START),

    .A(InputRegister[63:32]),
    .B(InputRegister[31:0]),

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