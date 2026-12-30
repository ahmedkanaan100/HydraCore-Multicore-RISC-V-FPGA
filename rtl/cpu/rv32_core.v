// HydraCore v0.1: compact multicycle RV32I execution engine.
// Bare-metal execution environment: EBREAK halts, illegal/misaligned accesses fault.
module rv32_core #(parameter CORE_ID=0)(
 input clk, reset, input [31:0] instr,
 output reg [31:0] pc,
 output reg req, wr, output reg [31:0] addr, wdata, output reg [3:0] wstrb,
 input ready, input [31:0] rdata,
 output reg halted, fault, output reg [31:0] retired, output [31:0] result);
 reg [31:0] rf [0:31];
 reg [1:0] state; localparam FETCH=0, EXEC=1, MEM=2;
 reg [31:0] ir; reg [4:0] load_rd; reg [2:0] load_f; reg [1:0] load_off;
 wire [6:0] op=ir[6:0]; wire [2:0] f=ir[14:12]; wire [6:0] f7=ir[31:25];
 wire [4:0] rd=ir[11:7];
 wire [31:0] a=ir[19:15]==0 ? 32'd0:rf[ir[19:15]];
 wire [31:0] b=ir[24:20]==0 ? 32'd0:rf[ir[24:20]];
 wire [31:0] ii={{20{ir[31]}},ir[31:20]};
 wire [31:0] si={{20{ir[31]}},ir[31:25],ir[11:7]};
 wire [31:0] bi={{19{ir[31]}},ir[31],ir[7],ir[30:25],ir[11:8],1'b0};
 wire [31:0] ji={{11{ir[31]}},ir[31],ir[19:12],ir[20],ir[30:21],1'b0};
 wire [31:0] ea=a+(op==7'h23 ? si:ii);
 wire [31:0] shifted=rdata>>(8*load_off);
 reg [31:0] val,next_pc; reg valid, branch, memory, store, stop;
 integer j;
 assign result=rf[3];
 always @* begin
   val=0; next_pc=pc+4; valid=1; branch=0; memory=0; store=0; stop=0;
   case(op)
    7'h37: val={ir[31:12],12'b0};
    7'h17: val=pc+{ir[31:12],12'b0};
    7'h6f: begin val=pc+4; next_pc=pc+ji; end
    7'h67: begin val=pc+4; next_pc=(a+ii)&32'hfffffffe; if(f!=0) valid=0; end
    7'h63: begin
      case(f)
       0: branch=(a==b); 1: branch=(a!=b);
       4: branch=($signed(a)<$signed(b)); 5: branch=($signed(a)>=$signed(b));
       6: branch=(a<b); 7: branch=(a>=b); default: valid=0;
      endcase
      if(branch) next_pc=pc+bi;
    end
    7'h13: case(f)
      0: val=a+ii; 2: val={31'b0,($signed(a)<$signed(ii))}; 3: val={31'b0,(a<ii)};
      4: val=a^ii; 6: val=a|ii; 7: val=a&ii;
      1: begin val=a<<ir[24:20]; if(f7!=0) valid=0; end
      5: begin if(f7==7'h20) val=$signed(a)>>>ir[24:20]; else begin val=a>>ir[24:20]; if(f7!=0) valid=0; end end
      default: valid=0;
    endcase
    7'h33: begin
      if(f7!=0 && !(f7==7'h20 && (f==0 || f==5))) valid=0;
      case(f)
       0: val=f7==7'h20 ? a-b:a+b; 1: val=a<<b[4:0];
       2: val={31'b0,($signed(a)<$signed(b))}; 3: val={31'b0,(a<b)};
       4: val=a^b; 5: begin if(f7==7'h20) val=$signed(a)>>>b[4:0]; else val=a>>b[4:0]; end
       6: val=a|b; 7: val=a&b; default: valid=0;
      endcase
    end
    7'h03: begin memory=1; if(f==3 || f==6 || f==7 || ((f==1 || f==5)&&ea[0]) || (f==2 && ea[1:0]!=0)) valid=0; end
    7'h23: begin memory=1; store=1; if(f>2 || (f==1 && ea[0]) || (f==2 && ea[1:0]!=0)) valid=0; end
    7'h0f: begin if(f!=0) valid=0; end // FENCE: blocking, ordered data interface
    7'h73: begin if(ir==32'h00100073) stop=1; else valid=0; end
    default: valid=0;
   endcase
   if(next_pc[1:0]!=0) valid=0;
   if(memory && ea[31:12]!=0) valid=0; // 4 KiB data aperture
 end
 always @(posedge clk) begin
  if(reset) begin
   pc<=0; state<=FETCH; ir<=0; req<=0; wr<=0; addr<=0; wdata<=0; wstrb<=0;
   halted<=0; fault<=0; retired<=0; load_rd<=0; load_f<=0; load_off<=0;
   for(j=0;j<32;j=j+1) rf[j]<=0;
  end else if(!halted) begin
   case(state)
    FETCH: begin ir<=instr; state<=EXEC; end
    EXEC: begin
     if(!valid) begin fault<=1; halted<=1; end
     else if(stop) begin halted<=1; retired<=retired+1; end
     else if(memory) begin
      req<=1; wr<=store; addr<={ea[31:2],2'b0}; load_rd<=rd; load_f<=f; load_off<=ea[1:0];
      wdata<=b<<(8*ea[1:0]);
      case(f) 0:wstrb<=4'b0001<<ea[1:0]; 1:wstrb<=4'b0011<<ea[1:0]; default:wstrb<=4'b1111; endcase
      state<=MEM;
     end else begin
      if(rd!=0 && op!=7'h63 && op!=7'h0f) rf[rd]<=val;
      pc<=next_pc; retired<=retired+1; state<=FETCH;
     end
    end
    MEM: if(ready) begin
     if(!wr && load_rd!=0) case(load_f)
      0: rf[load_rd]<={{24{shifted[7]}},shifted[7:0]};
      1: rf[load_rd]<={{16{shifted[15]}},shifted[15:0]};
      2: rf[load_rd]<=rdata;
      4: rf[load_rd]<={24'b0,shifted[7:0]};
      5: rf[load_rd]<={16'b0,shifted[15:0]};
      default: rf[load_rd]<=0;
     endcase
     req<=0; pc<=pc+4; retired<=retired+1; state<=FETCH;
    end
    default: state<=FETCH;
   endcase
  end
 end
endmodule
