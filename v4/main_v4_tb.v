`timescale 1ns/1ps
module main_v4_tb;
    reg CLK=0;
    always #20 CLK=~CLK; // ideal 25 MHz clock; no physical PLL in RTL simulation
    reg RESET=1, SPI_SCLK=0, SPI_CS_N=1, SPI_MOSI=0;
    wire SPI_MISO, SPI_MISO_en;
    main dut(.CLK(CLK),.RESET(RESET),.SPI_SCLK(SPI_SCLK),
        .SPI_CS_N(SPI_CS_N),.SPI_MOSI(SPI_MOSI),
        .SPI_MISO(SPI_MISO),.SPI_MISO_en(SPI_MISO_en));
    integer passed=0,failed=0;
    integer i;
    reg [71:0] request,response;
    task transaction;
        input [7:0] cmd;
        input [31:0] a,b;
        input [7:0] status;
        input [31:0] result,aux;
        begin
            request={cmd,a,b}; response=0;
            SPI_CS_N=0; #2000;
            for(i=71;i>=0;i=i-1) begin
                SPI_MOSI=request[i]; #1000;
                SPI_SCLK=1; #1000; SPI_SCLK=0;
            end
            #2000; SPI_CS_N=1;
            // V4 worst-case division: 2080 processing cycles (83.2 us).
            // Use a 200 us gap, matching the proposed RP2040 firmware.
            #200000;
            SPI_CS_N=0; SPI_MOSI=0; #2000;
            if(SPI_MISO_en!==1'b1) $fatal(1,"MISO output is not enabled for response");
            for(i=71;i>=0;i=i-1) begin
                #1000; SPI_SCLK=1; #10;
                response[i]=SPI_MISO;
                #990; SPI_SCLK=0;
            end
            #2000; SPI_CS_N=1; #2000;
            if(SPI_MISO_en!==1'b0) $fatal(1,"MISO output remained enabled");
            if(response==={status,result,aux}) begin
                passed=passed+1;
                $display("PASS cmd=%02h A=%0d B=%0d RX=%018h",cmd,a,b,response);
            end else begin
                failed=failed+1;
                $display("FAIL cmd=%02h A=%0d B=%0d RX=%018h expected=%018h",cmd,a,b,response,{status,result,aux});
            end
        end
    endtask
    initial begin
        #1000; RESET=0; #2000;
        transaction(8'h00,100,25,8'h00,125,0);
        transaction(8'h08,100,25,8'h00,126,0);
        transaction(8'h01,100,25,8'h00,75,0);
        transaction(8'h09,100,3,8'h00,33,1);
        transaction(8'h0a,100,25,8'h00,2500,0);
        transaction(8'h02,100,25,8'h08,0,0);
        transaction(8'h03,100,25,8'h00,125,0);
        transaction(8'h04,100,25,8'h00,125,0);
        transaction(8'h05,100,25,8'h04,32'hffffff9b,0);
        transaction(8'h06,100,0,8'h00,200,0);
        transaction(8'h07,100,0,8'h00,50,0);
        transaction(8'h09,100,0,8'h05,32'hffffffff,100);
        transaction(8'h0a,32'hffffffff,32'hffffffff,8'h10,1,32'hfffffffe);
        transaction(8'h00,32'hffffffff,1,8'h18,0,0);
        transaction(8'h00,32'h7fffffff,1,8'h06,32'h80000000,0);
        transaction(8'h01,0,1,8'h14,32'hffffffff,0);
        transaction(8'h09,32'hffffffff,32'h80000000,8'h00,1,32'h7fffffff);
        transaction(8'h09,0,1,8'h08,0,0);
        transaction(8'h06,32'h80000000,0,8'h18,0,0);
        transaction(8'h07,1,0,8'h18,0,0);
        transaction(8'h09,0,32'hffffffff,8'h08,0,0);
        transaction(8'h09,32'hfffffffe,32'hffffffff,8'h08,0,32'hfffffffe);
        transaction(8'h09,32'hffffffff,32'hffffffff,8'h00,1,0);
        transaction(8'h08,32'hffffffff,0,8'h18,0,0);
        transaction(8'h08,32'h7fffffff,0,8'h06,32'h80000000,0);
        $display("TOTAL PASSED = %0d",passed);
        $display("TOTAL FAILED = %0d",failed);
        if(failed!=0) $fatal(1,"V4 SPI verification failed");
        $finish;
    end
endmodule
