`timescale 1ns/1ps
module hydra_msi_tb;
 reg clk=0;always #10 clk=~clk;reg reset=1;
 reg req0=0,req1=0,wr0=0,wr1=0;reg [31:0] a0=0,a1=0,w0=0,w1=0;reg [3:0] s0=15,s1=15;
 wire ready0,ready1,initialized,busy;wire [31:0] rd,hits,misses,invalidations,writebacks,busy_cycles,event_addr;wire [1:0] l0,l1;wire [3:0] ev;
 hydra_msi dut(clk,reset,req0,wr0,a0,w0,s0,req1,wr1,a1,w1,s1,ready0,ready1,rd,initialized,busy,hits,misses,invalidations,writebacks,busy_cycles,l0,l1,event_addr,ev);
 reg [31:0] golden[0:63];integer i,k,seed;reg [31:0] rng;reg [31:0] response;
 task access;input core,write;input [31:0] address,value;input [3:0] mask;begin
  @(negedge clk);
  if(core)begin req1=1;wr1=write;a1=address;w1=value;s1=mask;end else begin req0=1;wr0=write;a0=address;w0=value;s0=mask;end
  if(core) wait(ready1);else wait(ready0);
  @(negedge clk);response=rd;
  // Hold through response rising edge.
  @(posedge clk);@(negedge clk);req0=0;req1=0;
 end endtask
 task expect_read;input core;input [31:0] address,expected;begin
  access(core,0,address,0,15);if(response!==expected)begin $display("FAIL: core=%d addr=%h expected=%h actual=%h",core,address,expected,response);$finish;end
 end endtask
 initial begin
  for(i=0;i<64;i=i+1)golden[i]=0;
  repeat(4)@(negedge clk);reset=0;wait(initialized);
  access(0,1,0,32'h11223344,15);if(l0!=2 || l1!=0)begin $display("FAIL M/I");$finish;end
  expect_read(1,0,32'h11223344);if(l0!=1 || l1!=1)begin $display("FAIL S/S");$finish;end
  access(1,1,0,32'h0000aa00,2);if(l0!=0 || l1!=2)begin $display("FAIL I/M");$finish;end
  expect_read(0,0,32'h1122aa44);
  access(0,1,0,32'hdeadbeef,15);access(0,1,128,32'habcdef01,15); // dirty conflict eviction
  expect_read(1,0,32'hdeadbeef);expect_read(1,128,32'habcdef01);
  golden[0]=32'hdeadbeef;golden[32]=32'habcdef01;
  rng=32'hac1d2026;
  for(i=0;i<256;i=i+1)begin
   rng=rng^(rng<<13);rng=rng^(rng>>17);rng=rng^(rng<<5);k=rng[7:2];
   if(rng[8])begin access(rng[0],1,k*4,rng,15);golden[k]=rng;end
   else expect_read(rng[0],k*4,golden[k]);
  end
  for(i=0;i<64;i=i+1)begin expect_read(0,i*4,golden[i]);expect_read(1,i*4,golden[i]);end
  $display("HYDRA MSI: PASS (directed + 256 seeded requests + readback)");$finish;
 end
 initial begin #10000000;$display("FAIL: timeout");$finish;end
endmodule
