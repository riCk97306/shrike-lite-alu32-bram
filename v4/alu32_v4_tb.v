`timescale 1ns/1ps
module alu32_v4_tb;
    reg CLK=0;
    always #20 CLK=~CLK; // 25 MHz
    reg RESET=1, START=0;
    reg [31:0] A=0,B=0;
    reg [2:0] S=0;
    reg Cin=0;
    wire [31:0] Result, ResultHigh, Remainder;
    wire Carry, Zero, Negative, Overflow, DivZero, BUSY, DONE;
    alu32_top dut(.CLK(CLK),.RESET(RESET),.START(START),.A(A),.B(B),.S(S),.Cin(Cin),
        .Result(Result),.ResultHigh(ResultHigh),.Remainder(Remainder),
        .Carry(Carry),.Zero(Zero),.Negative(Negative),.Overflow(Overflow),.DivZero(DivZero),.BUSY(BUSY),.DONE(DONE));
    integer passed=0, failed=0, cycles, k, j;
    integer max_cycles [0:15];
    reg [31:0] ra, rb;
    reg [3:0] commands [0:10];

    task check;
        input [3:0] cmd;
        input [31:0] a,b;
        reg [31:0] exp_r,exp_hi,exp_rem;
        reg exp_c,exp_o,exp_d;
        reg [32:0] wide;
        reg [63:0] product;
        begin
            exp_r=0; exp_hi=0; exp_rem=0;
            exp_c=0; exp_o=0; exp_d=0;
            case(cmd)
                4'h0,4'h8: begin
                    wide={1'b0,a}+{1'b0,b}+{32'b0,cmd[3]};
                    exp_r=wide[31:0]; exp_c=wide[32];
                    exp_o=~(a[31]^b[31]) & (a[31]^exp_r[31]);
                end
                4'h1: begin
                    exp_r=a-b; exp_c=(a<b);
                    exp_o=(a[31]^b[31]) & (a[31]^exp_r[31]);
                end
                4'h9: begin
                    if(b==0) begin exp_r=32'hffffffff; exp_rem=a; exp_d=1; end
                    else begin exp_r=a/b; exp_rem=a%b; end
                end
                4'ha: begin
                    product={32'b0,a}*{32'b0,b};
                    exp_r=product[31:0]; exp_hi=product[63:32]; exp_c=(exp_hi!=0);
                end
                4'h2: exp_r=a&b;
                4'h3: exp_r=a|b;
                4'h4: exp_r=a^b;
                4'h5: exp_r=~a;
                4'h6: begin exp_r=a<<1; exp_c=a[31]; end
                4'h7: begin exp_r=a>>1; exp_c=a[0]; end
            endcase
            @(negedge CLK); A=a; B=b; S=cmd[2:0]; Cin=cmd[3]; START=1;
            @(negedge CLK); START=0; cycles=1;
            // Ensure the DUT uses captured operands/command.
            A=32'hdeadbeef; B=32'hcafef00d; S=3'b111; Cin=0;
            while (DONE!==1'b1 && cycles<3000) begin
                @(negedge CLK); cycles=cycles+1;
            end
            if (cycles>max_cycles[cmd]) max_cycles[cmd]=cycles;
            if (DONE!==1'b1 || BUSY!==1'b0 ||
                Result!==exp_r || ResultHigh!==exp_hi || Remainder!==exp_rem ||
                Carry!==exp_c || Zero!==(exp_r==0) || Negative!==exp_r[31] ||
                Overflow!==exp_o || DivZero!==exp_d) begin
                failed=failed+1;
                $display("FAIL cmd=%h A=%h B=%h cycles=%0d",cmd,a,b,cycles);
                $display("  got R=%h HI=%h REM=%h flags=%b%b%b%b%b done=%b busy=%b",Result,ResultHigh,Remainder,Carry,Zero,Negative,Overflow,DivZero,DONE,BUSY);
                $display("  exp R=%h HI=%h REM=%h flags=%b%b%b%b%b",exp_r,exp_hi,exp_rem,exp_c,(exp_r==0),exp_r[31],exp_o,exp_d);
                if(DONE!==1'b1) $fatal(1,"Timeout");
            end else passed=passed+1;
            @(negedge CLK);
            if(DONE!==1'b0) $fatal(1,"DONE is not a single-cycle pulse");
        end
    endtask

    initial begin
        commands[0]=4'h0; commands[1]=4'h8; commands[2]=4'h1;
        commands[3]=4'h9; commands[4]=4'h2; commands[5]=4'ha;
        commands[6]=4'h3; commands[7]=4'h4; commands[8]=4'h5;
        commands[9]=4'h6; commands[10]=4'h7;
        for(j=0;j<16;j=j+1) max_cycles[j]=0;
        repeat(4) @(negedge CLK); RESET=0;
        // Directed cases across all 11 operations.
        for(j=0;j<11;j=j+1) begin
            check(commands[j],100,25);
            check(commands[j],0,0);
            check(commands[j],32'hffffffff,32'hffffffff);
            check(commands[j],32'h7fffffff,1);
            check(commands[j],32'h80000000,1);
            check(commands[j],32'h00000000,32'hffffffff);
            check(commands[j],32'hffffffff,32'h80000000);
            check(commands[j],32'h0100ffff,32'h00010001);
        end
        check(4'h9,100,3);
        check(4'h9,100,0);
        check(4'h9,32'hffffffff,1);
        check(4'ha,100000,200000);
        // Worst-case restore / multiply, plus tricky sign/carry cases.
        check(4'h9,0,32'hffffffff);
        check(4'h9,32'hffffffff,32'hffffffff);
        check(4'h9,32'hfffffffe,32'hffffffff);
        check(4'h9,32'h80000000,32'h7fffffff);
        check(4'ha,32'hffffffff,32'hffffffff);
        check(4'h8,32'hffffffff,0);
        check(4'h8,32'h7fffffff,0);
        check(4'h8,32'h80000000,32'hffffffff);
        // 100 random operand pairs for each operation.
        for(k=0;k<100;k=k+1) begin
            ra=$random; rb=$random;
            for(j=0;j<11;j=j+1) check(commands[j],ra,rb);
        end
        for(j=0;j<11;j=j+1)
            $display("CMD=%h MAX cycles (including acceptance)=%0d",commands[j],max_cycles[commands[j]]);
        $display("TOTAL PASSED = %0d",passed);
        $display("TOTAL FAILED = %0d",failed);
        if(failed!=0) $fatal(1,"V4 ALU verification failed");
        $finish;
    end
endmodule
