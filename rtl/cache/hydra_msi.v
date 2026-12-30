// Two logically private 8-line, 16-byte direct-mapped write-back caches.
// Central blocking controller serializes requests (including hits) in v0.1.
module hydra_msi(input clk, reset,
 input req0,wr0,input [31:0] addr0,wd0,input [3:0] strb0,
 input req1,wr1,input [31:0] addr1,wd1,input [3:0] strb1,
 output ready0,ready1,output reg [31:0] rd,
 output reg initialized,output busy,
 output reg [31:0] hits,misses,invalidations,writebacks,busy_cycles,
 output [1:0] line0,line1,output reg [31:0] event_addr,output reg [3:0] event_code);
 localparam I=0,S=1,M=2;
 localparam CLEAR=0,IDLE=1,LOOK=2,EVICT=3,SNOOP=4,PEER_WB=5,FILL_RD=6,FILL_WR=7,APPLY=8,RESP=9;
 reg [3:0] state; reg owner,turn,wr; reg [11:0] addr; reg [31:0] wd; reg [3:0] mask;
 reg [1:0] pos; reg [9:0] clear_index; reg [31:0] mem_q;
 (* ram_style = "block" *) reg [31:0] memory [0:1023];
 (* ram_style = "distributed" *) reg [31:0] data [0:63]; reg [4:0] tag [0:15]; reg [1:0] msi [0:15];
 wire [3:0] idx={owner,addr[6:4]}; wire [3:0] peer={~owner,addr[6:4]};
 wire [4:0] target=addr[11:7]; wire [1:0] word_sel=addr[3:2];
 wire match=(msi[idx]!=I && tag[idx]==target);
 wire peer_match=(msi[peer]!=I && tag[peer]==target);
 wire [9:0] old_mem={tag[idx],addr[6:4],pos}; wire [9:0] new_mem={addr[11:4],pos};
 wire [31:0] byte_mask={{8{mask[3]}},{8{mask[2]}},{8{mask[1]}},{8{mask[0]}}};
 assign ready0=(state==RESP && !owner); assign ready1=(state==RESP && owner);
 assign busy=initialized && state!=IDLE;
 assign line0=(tag[0]==0)?msi[0]:2'd0; assign line1=(tag[8]==0)?msi[8]:2'd0;
 integer k;
 // v0.1.1: Explicit single-port, synchronous, no-change BRAM template.
 // CLEAR, EVICT, PEER_WB and FILL_RD are mutually exclusive FSM states.
 // Mux the address/data BEFORE the RAM, rather than infer three write ports.
 wire mem_we = (state==CLEAR) || (state==EVICT) || (state==PEER_WB);
 wire mem_en = !reset && (mem_we || (state==FILL_RD));
 wire [9:0] mem_addr = (state==CLEAR) ? clear_index :
                       (state==EVICT) ? old_mem : new_mem;
 // v0.1.2: one cache data RAM access per cycle (serialized controller).
 // EVICT/PEER_WB read a writeback word; FILL_WR writes a fill word;
 // APPLY reads the requested word and optionally writes the merged value.
 wire [5:0] cache_addr = (state==APPLY) ? {idx,word_sel} :
                         (state==PEER_WB) ? {peer,pos} : {idx,pos};
 wire [31:0] cache_q = data[cache_addr];
 wire cache_we = !reset && ((state==FILL_WR) || ((state==APPLY) && wr));
 wire [31:0] cache_d = (state==FILL_WR) ? mem_q :
                        ((cache_q & ~byte_mask) | (wd & byte_mask));
 always @(posedge clk) begin
  if(cache_we) data[cache_addr] <= cache_d;
 end
 wire [31:0] mem_d = (state==CLEAR) ? 32'b0 : cache_q;
 always @(posedge clk) begin
  if(mem_en) begin
   if(mem_we) memory[mem_addr] <= mem_d;
   else mem_q <= memory[mem_addr];
  end
 end
 always @(posedge clk) begin
  if(reset) begin
   state<=CLEAR; owner<=0; turn<=0; wr<=0; addr<=0; wd<=0; mask<=0; pos<=0; clear_index<=0;
   initialized<=0; rd<=0; hits<=0; misses<=0; invalidations<=0; writebacks<=0; busy_cycles<=0; event_addr<=0; event_code<=0;
   for(k=0;k<16;k=k+1) begin msi[k]<=I; tag[k]<=0; end
  end else begin
   if(busy) busy_cycles<=busy_cycles+1;
   case(state)
    CLEAR: if(clear_index==1023) begin initialized<=1; state<=IDLE; end else clear_index<=clear_index+1;
    IDLE: if(req0 || req1) begin
     if(req1 && (!req0 || turn)) begin owner<=1; turn<=0; wr<=wr1; addr<=addr1[11:0]; wd<=wd1; mask<=strb1; end
     else begin owner<=0; turn<=1; wr<=wr0; addr<=addr0[11:0]; wd<=wd0; mask<=strb0; end
     state<=LOOK;
    end
    LOOK: begin
     event_addr<={20'b0,addr};
     if(match) begin hits<=hits+1; event_code<=1;
      if(wr && msi[idx]==S) state<=SNOOP; else state<=APPLY;
     end else begin
      misses<=misses+1; event_code<=2; pos<=0;
      if(msi[idx]==M) begin writebacks<=writebacks+1; state<=EVICT; end
      else begin msi[idx]<=I; state<=SNOOP; end
     end
    end
    EVICT: if(pos==3) begin msi[idx]<=I; pos<=0; state<=SNOOP; end else pos<=pos+1;
    SNOOP: begin
     pos<=0;
     if(peer_match && msi[peer]==M) begin writebacks<=writebacks+1; event_code<=3; state<=PEER_WB; end
     else begin
      if(peer_match && wr) begin msi[peer]<=I; invalidations<=invalidations+1; event_code<=4; end
      if(match) state<=APPLY; else state<=FILL_RD;
     end
    end
    PEER_WB: if(pos==3) begin
      if(wr) begin msi[peer]<=I; invalidations<=invalidations+1; event_code<=4; end
      else begin msi[peer]<=S; event_code<=3; end
      pos<=0; state<=FILL_RD;
     end else pos<=pos+1;
    FILL_RD: state<=FILL_WR;
    FILL_WR: begin
     if(pos==3) begin tag[idx]<=target; msi[idx]<=S; state<=APPLY; end
     else begin pos<=pos+1; state<=FILL_RD; end
    end
    APPLY: begin
     rd<=cache_q;
     if(wr) msi[idx]<=M;
     state<=RESP;
    end
    RESP: state<=IDLE;
    default: state<=CLEAR;
   endcase
  end
 end
endmodule
