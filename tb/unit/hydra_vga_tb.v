`timescale 1ns/1ps
module hydra_vga_tb;
 reg clk=0; always #10 clk=~clk;
 reg reset=1,padded=0;
 reg [1:0] line0=0,line1=2;
 reg [31:0] words [0:9];
 wire Hsync,Vsync,DAC_Clk; wire [7:0] R,G,B;
 integer frame,n,px,py,h,v,row,col,dx,dy,segid,checks,failures;
 reg [3:0] nibble; reg [6:0] glyph; reg [23:0] expected;
 hydra_vga dut(clk,reset,padded,1'b1,2'b11,2'b00,line0,line1,
  words[0],words[1],words[2],words[3],words[4],words[5],words[6],words[7],words[8],words[9],Hsync,Vsync,DAC_Clk,R,G,B);
 // Independent reference: mask bit 0=top, bit 6=middle.
 function [6:0] glyph_ref;
 input [3:0] d;
 begin case(d)
  0:glyph_ref=7'h3f;1:glyph_ref=7'h06;2:glyph_ref=7'h5b;3:glyph_ref=7'h4f;
  4:glyph_ref=7'h66;5:glyph_ref=7'h6d;6:glyph_ref=7'h7d;7:glyph_ref=7'h07;
  8:glyph_ref=7'h7f;9:glyph_ref=7'h6f;10:glyph_ref=7'h77;11:glyph_ref=7'h7c;
  12:glyph_ref=7'h39;13:glyph_ref=7'h5e;14:glyph_ref=7'h79;15:glyph_ref=7'h71;
  default:glyph_ref=0;
 endcase end endfunction
 task check_pixel;
 input [23:0] want;
 begin
  checks=checks+1;
  if ({R,G,B} !== want) begin
   failures=failures+1;
   if(failures<=12) $display("FAIL pixel frame=%0d x=%0d y=%0d expected=%h actual=%h",frame,px,py,want,{R,G,B});
  end
 end endtask
 task set_frame;
 input integer f;
 begin
  padded=(f==2); line0=padded?2:0; line1=padded?0:2;
  case(f)
  0:begin
   words[0]=32'h01234567;words[1]=32'h89abcdef;words[2]=32'hfedcba98;
   words[3]=32'h76543210;words[4]=32'h13579bdf;words[5]=32'h02468ace;
   words[6]=32'hdeadbeef;words[7]=32'h12345678;words[8]=32'habcdef01;words[9]=32'h98765432;
  end
  1:begin
   words[0]=5521;words[1]=643;words[2]=643;words[3]=255;words[4]=257;
   words[5]=256;words[6]=255;words[7]=4997;words[8]=128;words[9]=128;
  end
  2:begin
   words[0]=2334;words[1]=643;words[2]=643;words[3]=510;words[4]=2;
   words[5]=0;words[6]=0;words[7]=1556;words[8]=128;words[9]=128;
  end
  endcase
 end endtask
 initial begin
  checks=0; failures=0;set_frame(0);
  repeat(4) @(negedge clk);reset=0;
  // First DAC rising edge precedes the first registered pixel. Skip it.
  @(posedge DAC_Clk);
  for(frame=0;frame<3;frame=frame+1) begin
   h=0;v=0;
   for(n=0;n<420000;n=n+1) begin
    @(posedge DAC_Clk);#1;
    px=n%800;py=n/800;
    if(Hsync===1'b0) h=h+1;
    if(Vsync===1'b0) v=v+1;
    if(Hsync !== !(px>=656 && px<752) || Vsync !== !(py>=490 && py<492)) begin
     failures=failures+1;
     if(failures<=12) $display("FAIL sync frame=%0d x=%0d y=%0d",frame,px,py);
    end
    // Sample seven independent non-overlapping segment centers per digit.
    if(px>=96 && px<608 && py>=112 && py<432) begin
     row=(py-112)/32;col=(px-96)/64;dx=(px-96)%64;dy=(py-112)%32;
     segid=-1;
     if(dx==26 && dy==3) segid=0;
     if(dx==44 && dy==9) segid=1;
     if(dx==44 && dy==21) segid=2;
     if(dx==26 && dy==27) segid=3;
     if(dx==10 && dy==21) segid=4;
     if(dx==10 && dy==9) segid=5;
     if(dx==26 && dy==15) segid=6;
     if(segid>=0) begin
      nibble=(words[row] >> (4*(7-col))) & 32'hf;
      glyph=glyph_ref(nibble);
      expected=glyph[segid]?24'hc9f4ff:24'h0b1626;
      check_pixel(expected);
     end
     if(dx==26 && dy==9) check_pixel(24'h0b1626);
    end
    if(px==100 && py==5) check_pixel(padded?24'h27d6a0:24'hf3a526);
    if(px==100 && py==40) check_pixel(24'h27d6a0);
    if(px==400 && py==40) check_pixel(24'h27d6a0);
    if(px==100 && py==90) check_pixel(padded?24'hf3a526:24'h334155);
    if(px==400 && py==90) check_pixel(padded?24'h334155:24'hf3a526);
    if(px==100 && py==455) check_pixel(24'h27d6a0);
    if(px==799 && py==524) check_pixel(24'h000000);
   end
   if(h!=50400 || v!=1600) begin failures=failures+1;$display("FAIL VGA h=%0d v=%0d",h,v);end
   $display("VGA FRAME %0d h=%0d v=%0d cumulative_pixel_checks=%0d failures=%0d",frame,h,v,checks,failures);
   if(frame<2) set_frame(frame+1);
  end
  if(failures==0 && checks==1941) $display("HYDRA VGA: PASS (3 frames, 1941 pixel checks, all hexadecimal glyphs, both benchmark modes)");
  else $display("HYDRA VGA: FAIL checks=%0d failures=%0d",checks,failures);
  $finish;
 end
 initial begin #52000000;$display("HYDRA VGA: FAIL timeout");$finish;end
endmodule
