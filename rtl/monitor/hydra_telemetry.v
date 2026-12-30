// Snapshot after 20 ms idle, 56-byte frame: A5 5A, version, status, states, event, 12 LE u32, XOR, 0D.
module hydra_telemetry(input clk,reset,padded,initialized,input [1:0] halted,fault,line0,line1,
 input [3:0] event_code,input [31:0] cycles,ret0,ret1,hits,misses,invalidations,writebacks,busy_cycles,result0,result1,pc0,pc1,
 output tx);
 reg [19:0] timer; reg [5:0] index; reg [1:0] state;
 reg [7:0] flags,states,ev,checksum,byte_out; reg [383:0] snapshot;
 reg launch; wire busy;
 hydra_uart_tx uart(clk,reset,launch,byte_out,tx,busy);
 always @* begin
  case(index)
   0:byte_out=8'ha5;1:byte_out=8'h5a;2:byte_out=1;3:byte_out=flags;4:byte_out=states;5:byte_out=ev;
   54:byte_out=checksum;55:byte_out=8'h0d;
   default:byte_out=snapshot>>((index-6)*8);
  endcase
 end
 always @(posedge clk) begin
  if(reset) begin timer<=0;index<=0;state<=0;flags<=0;states<=0;ev<=0;checksum<=0;snapshot<=0;launch<=0;end
  else begin
   launch<=0;
   case(state)
    0: if(timer==999999) begin
       timer<=0;index<=0;checksum<=0;
       flags<={2'b0,fault,halted,initialized,padded};states<={4'b0,line1,line0};ev<={4'b0,event_code};
       snapshot<={pc1,pc0,result1,result0,busy_cycles,writebacks,invalidations,misses,hits,ret1,ret0,cycles};state<=1;
      end else timer<=timer+1;
    1: if(!busy) begin launch<=1; if(index>=2 && index<54)checksum<=checksum^byte_out; state<=2;end
    2: if(busy) state<=3;
    3: if(!busy) begin if(index==55) state<=0;else begin index<=index+1;state<=1;end end
   endcase
  end
 end
endmodule
