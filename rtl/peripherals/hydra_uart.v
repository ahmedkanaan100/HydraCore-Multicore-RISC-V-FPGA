module hydra_uart_tx(input clk,reset,input start,input [7:0] data,output reg tx,busy);
 localparam DIV=434;
 reg [8:0] count; reg [3:0] bits; reg [9:0] sh;
 always @(posedge clk) begin
  if(reset) begin tx<=1;busy<=0;count<=0;bits<=0;sh<=10'h3ff;end
  else if(!busy) begin
   tx<=1;
   if(start) begin sh<={1'b1,data,1'b0};tx<=0;busy<=1;count<=DIV-1;bits<=0;end
  end else if(count!=0) count<=count-1;
  else if(bits==9) begin busy<=0;tx<=1;end
  else begin sh<={1'b1,sh[9:1]};tx<=sh[1];bits<=bits+1;count<=DIV-1;end
 end
endmodule
module hydra_uart_rx(input clk,reset,rx,output reg valid,output reg [7:0] data);
 localparam DIV=434;
 reg r0,r1; reg [1:0] state; reg [8:0] count; reg [2:0] bit_no; reg [7:0] sh;
 always @(posedge clk) begin
  if(reset) begin r0<=1;r1<=1;state<=0;count<=0;bit_no<=0;sh<=0;valid<=0;data<=0;end
  else begin
   r0<=rx;r1<=r0;valid<=0;
   case(state)
    0: if(!r1) begin count<=DIV/2-1;state<=1;end
    1: if(count!=0)count<=count-1;else if(!r1)begin count<=DIV-1;bit_no<=0;state<=2;end else state<=0;
    2: if(count!=0)count<=count-1;else begin sh[bit_no]<=r1;count<=DIV-1;if(bit_no==7)state<=3;else bit_no<=bit_no+1;end
    3: if(count!=0)count<=count-1;else begin if(r1)begin data<=sh;valid<=1;end state<=0;end
   endcase
  end
 end
endmodule
