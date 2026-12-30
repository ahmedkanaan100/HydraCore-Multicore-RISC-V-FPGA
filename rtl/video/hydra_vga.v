// 640x480 nominal 25 MHz pixel clock derived from 50 MHz. All logic on clk.
// Display is driven by real counters. Rows are hex digits, no framebuffer.
module hydra_vga(input clk,reset,input padded,initialized,input [1:0] halted,fault,line0,line1,
 input [31:0] cycles,ret0,ret1,hits,misses,invalidations,writebacks,busy_cycles,result0,result1,
 output reg Hsync,Vsync,DAC_Clk,output reg [7:0] Rout,Gout,Bout);
 reg [9:0] x,y;
 wire [9:0] row_offset = y - 10'd112;
 wire [9:0] col_offset = x - 10'd96;
 wire [3:0] row_id = row_offset[8:5];
 wire [2:0] digit_index = col_offset[8:6];
 wire [5:0] dx = col_offset[5:0];
 wire [4:0] dy = row_offset[4:0];
 reg [31:0] number;
 reg [3:0] digit;
 wire [6:0] seg;
 wire on;
 function [6:0] hexseg; input [3:0] d; begin case(d)
 0:hexseg=7'b1111110;1:hexseg=7'b0110000;2:hexseg=7'b1101101;3:hexseg=7'b1111001;
 4:hexseg=7'b0110011;5:hexseg=7'b1011011;6:hexseg=7'b1011111;7:hexseg=7'b1110000;
 8:hexseg=7'b1111111;9:hexseg=7'b1111011;10:hexseg=7'b1110111;11:hexseg=7'b0011111;
 12:hexseg=7'b1001110;13:hexseg=7'b0111101;14:hexseg=7'b1001111;15:hexseg=7'b1000111;
 default:hexseg=7'b0000000;
 endcase end endfunction
 function [23:0] state_color; input [1:0] st; begin case(st) 2:state_color=24'hf3a526;1:state_color=24'h27d6a0;default:state_color=24'h334155;endcase end endfunction
 // Explicit widths and fixed nibble slices avoid a variable arithmetic shifter.
 always @* begin
  case(row_id)
   4'd0:number=cycles;4'd1:number=ret0;4'd2:number=ret1;4'd3:number=hits;4'd4:number=misses;
   4'd5:number=invalidations;4'd6:number=writebacks;4'd7:number=busy_cycles;
   4'd8:number=result0;4'd9:number=result1;default:number=32'd0;
  endcase
 end
 always @* begin
  case(digit_index)
   3'd0:digit=number[31:28];3'd1:digit=number[27:24];
   3'd2:digit=number[23:20];3'd3:digit=number[19:16];
   3'd4:digit=number[15:12];3'd5:digit=number[11:8];
   3'd6:digit=number[7:4];3'd7:digit=number[3:0];
   default:digit=4'd0;
  endcase
 end
 assign seg=hexseg(digit);
 assign on=(seg[6] && dy>=2 && dy<5 && dx>=12 && dx<43) ||
           (seg[5] && dy>=4 && dy<15 && dx>=42 && dx<46) ||
           (seg[4] && dy>=16 && dy<27 && dx>=42 && dx<46) ||
           (seg[3] && dy>=26 && dy<29 && dx>=12 && dx<43) ||
           (seg[2] && dy>=16 && dy<27 && dx>=8 && dx<12) ||
           (seg[1] && dy>=4 && dy<15 && dx>=8 && dx<12) ||
           (seg[0] && dy>=14 && dy<17 && dx>=12 && dx<43);
 reg [23:0] rgb;
 always @* begin
  rgb=24'h0b1626;
  if(x<640 && y<480) begin
   if(y<12) rgb=padded?24'h27d6a0:24'hf3a526;
   else if(y>=20 && y<70 && x>=24 && x<300) rgb=fault[0]?24'hff3344:!initialized?24'h334155:halted[0]?24'h27d6a0:24'h1479d0;
   else if(y>=20 && y<70 && x>=340 && x<616) rgb=fault[1]?24'hff3344:!initialized?24'h334155:halted[1]?24'h27d6a0:24'h1479d0;
   else if(y>=78 && y<104 && x>=24 && x<300) rgb=state_color(line0);
   else if(y>=78 && y<104 && x>=340 && x<616) rgb=state_color(line1);
   else if(y>=112 && y<432) begin
    if(x>=24 && x<80 && dy<26) rgb=(row_id==5)?24'hf3a526:24'h1479d0;
    if(x>=96 && x<608 && on) rgb=24'hc9f4ff;
   end
   if(y>=448 && y<464 && x>=24 && x<616) rgb=(halted==3 && fault==0)?24'h27d6a0:24'h334155;
  end else rgb=0;
 end
 always @(posedge clk) begin
  if(reset) begin x<=0;y<=0;DAC_Clk<=0;Hsync<=1;Vsync<=1;Rout<=0;Gout<=0;Bout<=0; end
  else begin
   DAC_Clk<=~DAC_Clk;
   // Present data at falling DAC edge, capture at following rising edge.
   if(DAC_Clk) begin
    {Rout,Gout,Bout}<=rgb;
    Hsync<=!(x>=656 && x<752); Vsync<=!(y>=490 && y<492);
    if(x==799) begin x<=0;if(y==524)y<=0;else y<=y+1;end else x<=x+1;
   end
  end
 end
endmodule
