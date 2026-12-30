`timescale 1ns/1ps
module hydra_uart_tb;
 reg clk=0;always #10 clk=~clk;reg reset=1,start=0;reg [7:0] data=0;wire tx,busy,valid;wire [7:0] received;
 hydra_uart_tx t(clk,reset,start,data,tx,busy);hydra_uart_rx r(clk,reset,tx,valid,received);
 task send;input [7:0] value;begin
  @(negedge clk);data=value;start=1;@(negedge clk);start=0;wait(valid);if(received!==value)begin $display("FAIL UART %h %h",value,received);$finish;end wait(!busy);
 end endtask
 initial begin repeat(4)@(negedge clk);reset=0;send(8'h55);send(8'ha3);send(0);send(8'hff);$display("HYDRA UART: PASS");$finish;end
 initial begin #2000000;$display("FAIL UART timeout");$finish;end
endmodule
