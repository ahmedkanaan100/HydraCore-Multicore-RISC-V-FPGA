`timescale 1ns/1ps
module hydracore_soc_tb;
 reg clk=0;always #10 clk=~clk;
 reg reset=1,padded=0;wire initialized;wire [1:0] halted,fault,line0,line1;
 wire [31:0] pc0,pc1,result0,result1,ret0,ret1,hits,misses,invalidations,writebacks,busy_cycles,cycles,event_addr;
 wire [3:0] event_code;
 reg [31:0] false_cycles,false_inv;
 hydracore_soc dut(clk,reset,padded,initialized,halted,fault,pc0,pc1,result0,result1,ret0,ret1,hits,misses,invalidations,writebacks,busy_cycles,cycles,line0,line1,event_addr,event_code);
 function [31:0] coherent_word;
 input [11:0] address;
 integer idx,peer,wordidx;
 begin
  idx=address[6:4];peer=idx+8;wordidx=address[3:2];
  if(dut.fabric.msi[idx]==2 && dut.fabric.tag[idx]==address[11:7]) coherent_word=dut.fabric.data[idx*4+wordidx];
  else if(dut.fabric.msi[peer]==2 && dut.fabric.tag[peer]==address[11:7]) coherent_word=dut.fabric.data[peer*4+wordidx];
  else coherent_word=dut.fabric.memory[address[11:2]];
 end
 endfunction
 task run_workload;input mode;begin
  @(negedge clk);reset=1;padded=mode;repeat(4)@(negedge clk);reset=0;
  wait(initialized);wait(halted==3);@(negedge clk);
  $display("MODE=%d CYCLES=%d RET0=%d RET1=%d HITS=%d MISSES=%d INVALIDATIONS=%d WRITEBACKS=%d BUSY=%d RESULT0=%d RESULT1=%d FAULT=%d",mode,cycles,ret0,ret1,hits,misses,invalidations,writebacks,busy_cycles,result0,result1,fault);
  if(fault!=0 || result0!=128 || result1!=128 || ret0!=643 || ret1!=643 || hits+misses!=512 || coherent_word(0)!==32'd128 || coherent_word(mode ? 12'd16 : 12'd4)!==32'd128) begin $display("FAIL: workload correctness");$finish;end
 end endtask
 initial begin
  run_workload(0);false_cycles=cycles;false_inv=invalidations;
  run_workload(1);
  if(false_inv==0 || invalidations!=0 || cycles>=false_cycles || misses!=2) begin $display("FAIL: false sharing comparison");$finish;end
  $display("HYDRACORE SOC: PASS");$finish;
 end
 integer k;
 always @(negedge clk) if(initialized && !reset) for(k=0;k<8;k=k+1) begin
  if(dut.fabric.msi[k]==2 && dut.fabric.msi[k+8]==2 && dut.fabric.tag[k]==dut.fabric.tag[k+8]) begin $display("FAIL: two Modified copies");$finish;end
 end
 initial begin #10000000; $display("FAIL: timeout");$finish;end
endmodule
