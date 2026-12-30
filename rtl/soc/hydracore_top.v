module hydracore_top(input CLK_50MHZ,BTN_SOUTH,BTN_EAST,input SW0,input UART_RX,
 output UART_TX,Hsync,Vsync,DAC_Clk,output [7:0] Rout,Gout,Bout);
 wire clk=CLK_50MHZ;
 reg [7:0] por=8'hff; always @(posedge clk) por<={por[6:0],1'b0};
 wire power_reset=por[7];
 reg south0,south1,east0,east1,east_last,sw0,sw1; reg padded,run_reset; reg [19:0] east_count; reg east_stable;
 wire command_valid;wire [7:0] command;
 hydra_uart_rx rx(clk,power_reset,UART_RX,command_valid,command);
 always @(posedge clk) begin
  if(power_reset) begin south0<=0;south1<=0;east0<=0;east1<=0;east_last<=0;east_count<=0;east_stable<=0;sw0<=0;sw1<=0;padded<=0;run_reset<=1;end
  else begin
   south0<=BTN_SOUTH;south1<=south0;east0<=BTN_EAST;east1<=east0;east_last<=east_stable;sw0<=SW0;
   if(east1==east_stable) east_count<=0;
   else if(east_count==999999) begin east_stable<=east1;east_count<=0;end
   else east_count<=east_count+1;sw1<=sw0;
   run_reset<=0;
   if(south1) begin padded<=sw1;run_reset<=1;end
   else if(command_valid && (command==8'h30 || command==8'h31)) begin padded<=command[0];run_reset<=1;end
   else if(east_stable && !east_last) begin padded<=~padded;run_reset<=1;end
  end
 end
 wire reset=power_reset || run_reset;
 wire initialized;wire [1:0] halted,fault,line0,line1;
 wire [31:0] pc0,pc1,result0,result1,ret0,ret1,hits,misses,invalidations,writebacks,busy_cycles,cycles,event_addr;
 wire [3:0] event_code;
 hydracore_soc soc(clk,reset,padded,initialized,halted,fault,pc0,pc1,result0,result1,ret0,ret1,hits,misses,invalidations,writebacks,busy_cycles,cycles,line0,line1,event_addr,event_code);
 hydra_vga video(clk,power_reset,padded,initialized,halted,fault,line0,line1,cycles,ret0,ret1,hits,misses,invalidations,writebacks,busy_cycles,result0,result1,Hsync,Vsync,DAC_Clk,Rout,Gout,Bout);
 hydra_telemetry telemetry(clk,reset,padded,initialized,halted,fault,line0,line1,event_code,cycles,ret0,ret1,hits,misses,invalidations,writebacks,busy_cycles,result0,result1,pc0,pc1,UART_TX);
endmodule
