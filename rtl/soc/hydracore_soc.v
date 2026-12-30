module hydracore_soc(input clk,reset,padded,
 output initialized,output [1:0] halted,fault,
 output [31:0] pc0,pc1,result0,result1,retired0,retired1,
 output [31:0] hits,misses,invalidations,writebacks,busy_cycles,
 output reg [31:0] cycles,output [1:0] line0,line1,
 output [31:0] event_addr,output [3:0] event_code);
 wire req0,req1,wr0,wr1,ready0,ready1,busy; wire [31:0] a0,a1,w0,w1,rd,i0,i1; wire [3:0] s0,s1;
 wire cpu_reset=reset || !initialized;
 hydra_program #(.CORE_ID(0)) p0(pc0,padded,i0);
 hydra_program #(.CORE_ID(1)) p1(pc1,padded,i1);
 rv32_core #(.CORE_ID(0)) c0(clk,cpu_reset,i0,pc0,req0,wr0,a0,w0,s0,ready0,rd,halted[0],fault[0],retired0,result0);
 rv32_core #(.CORE_ID(1)) c1(clk,cpu_reset,i1,pc1,req1,wr1,a1,w1,s1,ready1,rd,halted[1],fault[1],retired1,result1);
 hydra_msi fabric(clk,reset,req0,wr0,a0,w0,s0,req1,wr1,a1,w1,s1,ready0,ready1,rd,initialized,busy,hits,misses,invalidations,writebacks,busy_cycles,line0,line1,event_addr,event_code);
 always @(posedge clk) begin
  if(cpu_reset) cycles<=0;
  else if(halted!=2'b11) cycles<=cycles+1;
 end
endmodule
