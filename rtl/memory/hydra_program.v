// Independent program image per core. 128 increments on distinct words.
// Core 1 word at 4 (false sharing) or 16 (padded). Core 0 word at 0.
module hydra_program #(parameter CORE_ID=0)(input [31:0] pc,input padded,output reg [31:0] instr);
 always @* begin
 case(pc)
  0: instr=(CORE_ID==0) ? 32'h00000093 : (padded ? 32'h01000093 : 32'h00400093); // addi x1,x0,base
  4: instr=32'h08000113; // addi x2,x0,128
  8: instr=32'h0000a183; // lw x3,0(x1)
  12: instr=32'h00118193; // addi x3,x3,1
  16: instr=32'h0030a023; // sw x3,0(x1)
  20: instr=32'hfff10113; // addi x2,x2,-1
  24: instr=32'hfe0118e3; // bne x2,x0,-16
  28: instr=32'h00100073; // ebreak (platform halt)
  default: instr=32'h00000000;
 endcase
 end
endmodule
