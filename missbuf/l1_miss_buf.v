/////////////////////////////////////////////////////////////////////
//                                                             
//   l1_miss_buf(mb) module                            
//                                                             
//   Author       :  Xing Lidong,Peng Xinlong                                 
//   Email        :                                   
//   Date         :  12/03/2023
//   Copyright    :  
//   Description  :  the function include
//                   1)Buffer the read requests infomation which not hit.
//                   2)Buffer the read requests to L2cache.
//                   ctrl_mb_packets: 31:0:address, 35:32:number, 37:36:id, 
//                                    39:38:mpu label, 43:40:replace result
//=====================================================================
//   Revision History:
// 
//=====================================================================
`include "l1cache_define.vh"
module l1_miss_buf(
input                          clk,
input                          rst_n,
// connection to l1_cache_ctrl
input                          ctrl_mb_wr_en,
input[`MB_DIN_WIDTH-1:0]       ctrl_mb_packets, 
output                         mb_ctrl_buf_full,
output[`MB_DOUT_WIDTH-1:0]     mb_ctrl_packets,
//connection to read arbiter
output                         cls_flg,        //coalesce flag
input                          rarbiter_mb_rdmissfifo_en,
input                          rarbiter_mb_rdol2fifo_en,
output                         mb_rarbiter_buf_empty,
output[`ADDR_WIDTH-1:0]        mb_rarbiter_addr
);
wire miss_fifo_empty;
wire ol2_fifo_full;
wire miss_fifo_full;
wire[`ADDR_WIDTH-1:0] ctrl_mb_addr;
assign ctrl_mb_addr = ctrl_mb_packets[`ADDR_WIDTH-1:0];
assign mb_ctrl_buf_full = ol2_fifo_full | miss_fifo_full;


l1_cache_fifo #(.FIFO_DEPTH(4),.DATA_WIDTH(`ADDR_WIDTH))
     ol2_fifo_inst0(.clk(clk),
                    .rst_n(rst_n),
                    .push(ctrl_mb_wr_en && !cls_flg),  
                    .pop(rarbiter_mb_rdol2fifo_en),
                    .data_in(ctrl_mb_addr),
                    .full(ol2_fifo_full),
                    .empty(mb_rarbiter_buf_empty),
                    .almost_full(),
                    .almost_empty(),
                    .error(),
                    .data_out(mb_rarbiter_addr));

l1_miss_fifo #(.FIFO_DEPTH(4))
          miss_fifo_inst0(.clk(clk),
                          .rst_n(rst_n),
                          .push(ctrl_mb_wr_en),  
                          .pop(rarbiter_mb_rdmissfifo_en),
                          .data_in(ctrl_mb_packets),
                          .full(miss_fifo_full),
                          .empty(miss_fifo_empty),
                          .almost_full(),
                          .almost_empty(),
                          .error(),
                          .data_out(mb_ctrl_packets),
                          .cls_flg(cls_flg));
endmodule
 
