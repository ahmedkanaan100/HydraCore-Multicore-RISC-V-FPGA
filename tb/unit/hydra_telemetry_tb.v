`timescale 1ns/1ps
module hydra_telemetry_tb;
 reg clk=0;always #10 clk=~clk;reg reset=1;wire tx,valid;wire [7:0] byte_in;
 reg [7:0] frame[0:55];reg [7:0] checksum;integer n=0,i;
 hydra_telemetry t(clk,reset,1'b1,1'b1,2'b11,2'b00,2'b10,2'b01,4'd4,32'h12345678,32'd1,32'd2,32'd3,32'd4,32'd5,32'd6,32'd7,32'd8,32'd9,32'd10,32'd11,tx);
 hydra_uart_rx rx(clk,reset,tx,valid,byte_in);
 always @(posedge clk) if(!reset && valid && n<56)begin frame[n]<=byte_in;n<=n+1;end
 initial begin repeat(4)@(negedge clk);reset=0;wait(n==56);@(negedge clk);checksum=0;for(i=2;i<54;i=i+1)checksum=checksum^frame[i];
 if(frame[0]!==8'ha5 || frame[1]!==8'h5a || frame[2]!==1 || frame[3]!==15 || frame[4]!==6 || frame[5]!==4 || {frame[9],frame[8],frame[7],frame[6]}!==32'h12345678 || frame[50]!==11 || frame[54]!==checksum || frame[55]!==13)begin $display("FAIL TELEMETRY");$finish;end
 $display("HYDRA TELEMETRY: PASS");$finish;end
 initial begin #30000000;$display("FAIL TELEMETRY timeout");$finish;end
endmodule
