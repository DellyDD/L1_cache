/////////////////////////////////////////////////////////////////////
//                                                             
//   l1_data_sram module                            
//                                                             
//   Author       :  Xing Lidong                                  
//   Email        :  xld@xupt.edu.cn                                 
//   Date         :  12/03/2023
//   Copyright    :  
//   Description  :  cache data sram
//=====================================================================
//   Revision History:
// 
//=====================================================================
`include "l1cache_define.vh"
module l1_data_sram
(
input                            clk               ,
input                            rst_n             ,
input                            ctrl_dsram_wr_flag, //1:write a cacheline,0:write a word 
input [`DSRAM_ADDR_WIDTH-1:0]    ctrl_dsram_wr_addr, //write address(set、offset)
input [`DSRAM_ADDR_WIDTH-1:0]    ctrl_dsram_rd_addr, //read address(set、offset)
input [`WAY_NUM-1:0]             ctrl_dsram_rd_en  , //read enable:0001:way0;0010:way1;
                                                     //0100:way2;1000:way3   
input [`WAY_NUM-1:0]             ctrl_dsram_wr_en  , //read enable:0001:way0;0010:way1;
                                                     //0100:way2;1000:way3;  
input [`MASK_WIDTH-1:0]          ctrl_dsram_wr_mask, //write byte mask,default:4'b1111
input [`CACHELINE_SIZE-1:0]      ctrl_dsram_wr_data, //1 cacheline
output reg [`CACHELINE_SIZE-1:0] dsram_ctrl_rd_data  
);
wire [`CACHELINE_SIZE-1:0] rd_data_way[3:0];
wire [`SETADDR_WIDTH-1:0] ram_way_rd_addr;
assign ram_way_rd_addr = ctrl_dsram_rd_addr[`OFFSET_WIDTH +:`SETADDR_WIDTH];
//4 ways ram
genvar i;
generate for(i = 0;i < `WAY_NUM;i = i + 1)
begin:ram_1_way
l1_ram_way ram_1way(
  .clk       (clk                   ),
  .rst_n     (rst_n                 ),
  .addra     (ctrl_dsram_wr_addr    ),
  .addrb     (ram_way_rd_addr       ),
  .read_en   (ctrl_dsram_rd_en[i]   ),
  .write_en  (ctrl_dsram_wr_en[i]   ),
  .write_mask(ctrl_dsram_wr_mask    ),
  .write_data(ctrl_dsram_wr_data    ),
  .switch    (ctrl_dsram_wr_flag    ),
  .read_data (rd_data_way[i]        )
);
end
endgenerate
reg[`WAY_NUM-1:0] read_en_d0;
//reg[`WAY_NUM-1:0] read_en_d1;
always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin
    read_en_d0 <= 'b0;
  //read_en_d1 <= 'b1;
  end
  else begin
    read_en_d0 <= ctrl_dsram_rd_en;
  //read_en_d1 <= read_en_d0;
  end
end
/* reg [`CACHELINE_SIZE-1 : 0] rd_data_way_d0[`WAY_NUM-1:0];
genvar j;
generate for(j = 0;j < `WAY_NUM;j = j + 1)
begin:data_sync
always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin
    rd_data_way_d0[j] <= 4'b0;
  end
  else begin
    rd_data_way_d0[j] <= rd_data_way[j];  
  end
end
end
endgenerate */

always @(*)begin
  case(read_en_d0)
      4'b0001: dsram_ctrl_rd_data = rd_data_way[0];
      4'b0010: dsram_ctrl_rd_data = rd_data_way[1];
      4'b0100: dsram_ctrl_rd_data = rd_data_way[2];
      4'b1000: dsram_ctrl_rd_data = rd_data_way[3];
      default: dsram_ctrl_rd_data = {`CACHELINE_SIZE{1'b0}};
    endcase
end

endmodule
