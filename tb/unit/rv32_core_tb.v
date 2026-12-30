`timescale 1ns/1ps
module rv32_core_tb;
 reg clk=0;always #10 clk=~clk;reg reset=1;reg [31:0] instr;
 wire [31:0] pc,addr,wdata,retired,result;wire req,wr,halted,fault;wire [3:0] wstrb;
 reg [31:0] mem=0;wire ready=req;
 rv32_core dut(clk,reset,instr,pc,req,wr,addr,wdata,wstrb,ready,mem,halted,fault,retired,result);
 integer j;
 always @(posedge clk) if(!reset && req && wr)for(j=0;j<4;j=j+1)if(wstrb[j])mem[j*8+:8]<=wdata[j*8+:8];
 always @* begin
  case(pc)
   0:instr=32'hfff00093; // addi x1,x0,-1
   4:instr=32'h00100113; // addi x2,x0,1
   8:instr=32'h002081b3; // add x3,x1,x2 ->0
   12:instr=32'h0020a233; // slt x4,x1,x2 ->1
   16:instr=32'h0020b2b3; // sltu x5,x1,x2 ->0
   20:instr=32'h4010d313; // srai x6,x1,1 ->-1
   24:instr=32'h0010d393; // srli x7,x1,1 ->7fffffff
   28:instr=32'h001000a3; // sb x1,1(x0) -> 0000ff00
   32:instr=32'h00100403; // lb x8,1(x0) -> -1
   36:instr=32'h00104483; // lbu x9,1(x0) ->255
   40:instr=32'h00401123; // sh x4,2(x0) ->0001ff00
   44:instr=32'h00205503; // lhu x10,2(x0) ->1
   48:instr=32'h00002583; // lw x11,0(x0) ->0001ff00
   52:instr=32'h0080066f; // jal x12,+8 ->56
   56:instr=32'h00000000; // must skip
   60:instr=32'h00100073;
   default:instr=0;
  endcase
 end
 initial begin
  repeat(4)@(negedge clk);reset=0;wait(halted);@(negedge clk);
  if(fault || retired!=15 || result!=0 || dut.rf[4]!=1 || dut.rf[5]!=0 || dut.rf[6]!==32'hffffffff || dut.rf[7]!==32'h7fffffff || dut.rf[8]!==32'hffffffff || dut.rf[9]!=255 || dut.rf[10]!=1 || dut.rf[11]!==32'h0001ff00 || dut.rf[12]!=56 || mem!==32'h0001ff00)begin $display("FAIL RV32 CORE retired=%d fault=%d mem=%h",retired,fault,mem);$finish;end
  $display("RV32 CORE: PASS");$finish;
 end
 initial begin #100000;$display("FAIL CPU timeout");$finish;end
endmodule
