/////////////////////////////////////////////////////////////////////
//                                                             
//  l1_mb_rarbiter module                            
//                                                             
//   Author       :  Xing Lidong                                  
//   Email        :  xld@xupt.edu.cn                                 
//   Date         :  12/03/2023
//   Copyright    :  
//   Description  :  4 l1_miss_buf and round robin arbiter.
//=====================================================================
//   Revision History:
// 
//=====================================================================
`include "l1cache_define.vh"
module l1_mb_rarbiter(
input clk,
input rst_n,
// connection to l1_cache_ctrl
input                           ctrl_mb0_wr_en,
input[`MB_DIN_WIDTH-1:0]        ctrl_mb0_packets,
input                           ctrl_mb0_block,
output                          mb0_ctrl_buf_full,
output reg                      mb0_ctrl_rd_vld,
output reg[`CACHELINE_SIZE-1:0] mb0_ctrl_rd_data,
output[`MB_DOUT_WIDTH-1:0]      mb0_ctrl_packets,                
input                           ctrl_mb1_wr_en,
input[`MB_DIN_WIDTH-1:0]        ctrl_mb1_packets,
input                           ctrl_mb1_block,
output                          mb1_ctrl_buf_full,
output reg                      mb1_ctrl_rd_vld,
output reg[`CACHELINE_SIZE-1:0] mb1_ctrl_rd_data,
output[`MB_DOUT_WIDTH-1:0]      mb1_ctrl_packets,                  
input                           ctrl_mb2_wr_en,
input[`MB_DIN_WIDTH-1:0]        ctrl_mb2_packets,
input                           ctrl_mb2_block,
output                          mb2_ctrl_buf_full,
output reg                      mb2_ctrl_rd_vld,
output reg[`CACHELINE_SIZE-1:0] mb2_ctrl_rd_data,
output[`MB_DOUT_WIDTH-1:0]      mb2_ctrl_packets,                  
input                           ctrl_mb3_wr_en,
input[`MB_DIN_WIDTH-1:0]        ctrl_mb3_packets,
input                           ctrl_mb3_block,
output                          mb3_ctrl_buf_full,
output reg                      mb3_ctrl_rd_vld,
output reg[`CACHELINE_SIZE-1:0] mb3_ctrl_rd_data,
output[`MB_DOUT_WIDTH-1:0]      mb3_ctrl_packets,                  
input                           l2_l1_rd_vld,
input[`CACHELINE_SIZE-1:0]      l2_l1_rd_data,
input                           l2_l1_rd_rdy,
output reg                      l1_l2_rd_en,
output reg[`ADDR_WIDTH-1:0]     l1_l2_rd_addr
);
//connection to wr_rarbiter
wire[3:0]                 grant;
wire                      rarbiter_mb0_rd_en;
wire                      mb0_rarbiter_buf_empty;
wire[`ADDR_WIDTH-1:0]     mb0_rarbiter_addr;
wire                      rarbiter_mb1_rd_en;
wire                      mb1_rarbiter_buf_empty;
wire[`ADDR_WIDTH-1:0]     mb1_rarbiter_addr;
wire                      rarbiter_mb2_rd_en;
wire                      mb2_rarbiter_buf_empty;
wire[`ADDR_WIDTH-1:0]     mb2_rarbiter_addr;
wire                      rarbiter_mb3_rd_en;
wire                      mb3_rarbiter_buf_empty;
wire[`ADDR_WIDTH-1:0]     mb3_rarbiter_addr;
wire[3:0] req;
wire mb0_cls_flg;
wire mb1_cls_flg;
wire mb2_cls_flg;
wire mb3_cls_flg;
wire rarbiter_mb0_rdmissfifo_en;
wire rarbiter_mb1_rdmissfifo_en;
wire rarbiter_mb2_rdmissfifo_en;
wire rarbiter_mb3_rdmissfifo_en;

l1_miss_buf mb0(
.clk                      (clk),
.rst_n                    (rst_n),
.ctrl_mb_wr_en            (ctrl_mb0_wr_en),
.ctrl_mb_packets          (ctrl_mb0_packets),
.mb_ctrl_buf_full         (mb0_ctrl_buf_full),
.mb_ctrl_packets          (mb0_ctrl_packets),
.cls_flg                  (mb0_cls_flg),
.rarbiter_mb_rdmissfifo_en(rarbiter_mb0_rdmissfifo_en),
.rarbiter_mb_rdol2fifo_en (rarbiter_mb0_rd_en),
.mb_rarbiter_buf_empty    (mb0_rarbiter_buf_empty),
.mb_rarbiter_addr         (mb0_rarbiter_addr)
);
l1_miss_buf mb1(
.clk                      (clk),
.rst_n                    (rst_n),
.ctrl_mb_wr_en            (ctrl_mb1_wr_en),
.ctrl_mb_packets          (ctrl_mb1_packets),
.mb_ctrl_buf_full         (mb1_ctrl_buf_full),
.mb_ctrl_packets          (mb1_ctrl_packets),       
.cls_flg                  (mb1_cls_flg),
.rarbiter_mb_rdmissfifo_en(rarbiter_mb1_rdmissfifo_en),
.rarbiter_mb_rdol2fifo_en (rarbiter_mb1_rd_en),
.mb_rarbiter_buf_empty    (mb1_rarbiter_buf_empty),
.mb_rarbiter_addr         (mb1_rarbiter_addr)
);
l1_miss_buf mb2(
.clk                      (clk),
.rst_n                    (rst_n),
.ctrl_mb_wr_en            (ctrl_mb2_wr_en),
.ctrl_mb_packets          (ctrl_mb2_packets),
.mb_ctrl_buf_full         (mb2_ctrl_buf_full),
.mb_ctrl_packets          (mb2_ctrl_packets),       
.cls_flg                  (mb2_cls_flg),
.rarbiter_mb_rdmissfifo_en(rarbiter_mb2_rdmissfifo_en),
.rarbiter_mb_rdol2fifo_en (rarbiter_mb2_rd_en),
.mb_rarbiter_buf_empty    (mb2_rarbiter_buf_empty),
.mb_rarbiter_addr         (mb2_rarbiter_addr)
);
l1_miss_buf mb3(
.clk                      (clk),
.rst_n                    (rst_n),
.ctrl_mb_wr_en            (ctrl_mb3_wr_en),
.ctrl_mb_packets          (ctrl_mb3_packets),
.mb_ctrl_buf_full         (mb3_ctrl_buf_full),
.mb_ctrl_packets          (mb3_ctrl_packets),       
.cls_flg                  (mb3_cls_flg),
.rarbiter_mb_rdmissfifo_en(rarbiter_mb3_rdmissfifo_en),
.rarbiter_mb_rdol2fifo_en (rarbiter_mb3_rd_en),
.mb_rarbiter_buf_empty    (mb3_rarbiter_buf_empty),
.mb_rarbiter_addr         (mb3_rarbiter_addr)
);
       
assign req = l2_l1_rd_rdy ? {~mb3_rarbiter_buf_empty,~mb2_rarbiter_buf_empty,
                             ~mb1_rarbiter_buf_empty,~mb0_rarbiter_buf_empty}
                            : 4'b0;

// round robin rarbiter
l1_round_robin_arbiter rarbiter0(
.clk(clk),
.rst_n(rst_n),
.req(req),
.grant(grant)
);  
reg l2_l1_rd_rdy_d0;
always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin
    l2_l1_rd_rdy_d0 <= 1'b0;
  end
  else begin
    l2_l1_rd_rdy_d0 <= l2_l1_rd_rdy;
  end
end
assign rarbiter_mb0_rd_en = (~mb0_rarbiter_buf_empty) && (grant == 4'b0001) && l2_l1_rd_rdy_d0;
assign rarbiter_mb1_rd_en = (~mb1_rarbiter_buf_empty) && (grant == 4'b0010) && l2_l1_rd_rdy_d0;
assign rarbiter_mb2_rd_en = (~mb2_rarbiter_buf_empty) && (grant == 4'b0100) && l2_l1_rd_rdy_d0;
assign rarbiter_mb3_rd_en = (~mb3_rarbiter_buf_empty) && (grant == 4'b1000) && l2_l1_rd_rdy_d0;
wire [3:0] grant_tmp;
assign grant_tmp = grant & ({rarbiter_mb3_rd_en,rarbiter_mb2_rd_en,
                             rarbiter_mb1_rd_en,rarbiter_mb0_rd_en});           
always @(*)begin
  if(l2_l1_rd_rdy_d0)begin
    case(grant_tmp)
      4'b0001: begin 
        l1_l2_rd_en   = 1'b1; 
        l1_l2_rd_addr = mb0_rarbiter_addr[`ADDR_WIDTH-1: 0]; 
      end
      4'b0010: begin 
        l1_l2_rd_en   = 1'b1; 
        l1_l2_rd_addr = mb1_rarbiter_addr[`ADDR_WIDTH-1: 0]; 
      end
      4'b0100: begin 
        l1_l2_rd_en   = 1'b1; 
        l1_l2_rd_addr = mb2_rarbiter_addr[`ADDR_WIDTH-1: 0]; 
      end
      4'b1000: begin 
        l1_l2_rd_en   = 1'b1; 
        l1_l2_rd_addr = mb3_rarbiter_addr[`ADDR_WIDTH-1: 0];
      end
      default: begin 
        l1_l2_rd_en   = 1'b0; 
        l1_l2_rd_addr = {`ADDR_WIDTH{1'b0}};
      end
    endcase
  end
  else begin
    l1_l2_rd_en   = 1'b0;
    l1_l2_rd_addr = {`ADDR_WIDTH{1'b0}};
  end
end
wire[3:0] grant_fifo_dout;
wire[3:0] grant_fifo_din;
wire grant_fifo_full;
wire grant_fifo_empty;
wire push_grant;
wire pop_grant;
assign push_grant = ~grant_fifo_full && l1_l2_rd_en;
assign grant_fifo_din = grant_tmp;
assign pop_grant = ~grant_fifo_empty && l2_l1_rd_vld;

l1_cache_fifo #(.FIFO_DEPTH(16),.DATA_WIDTH(4)) grant_fifo(
  .clk(clk),
  .rst_n(rst_n),
  .push(push_grant),  
  .pop(pop_grant),
  .data_in(grant_fifo_din),
  .full(grant_fifo_full),
  .empty(grant_fifo_empty),
  .almost_full(),
  .almost_empty(),
  .error(),
  .data_out(grant_fifo_dout));  
wire cls_flg_all;
reg  cls_flg_all_d0;
assign cls_flg_all = mb0_cls_flg | mb1_cls_flg |
                     mb2_cls_flg | mb3_cls_flg;
reg [`CACHELINE_SIZE-1:0] l2_l1_rd_data_d0;
reg                       l2_l1_rd_vld_d0;
reg [`CACHELINE_SIZE-1:0] l2_l1_rd_data_d1;
reg                       l2_l1_rd_vld_d1;
reg [3:0]                 grant_fifo_dout_d0;
reg [3:0]                 grant_fifo_dout_d1;
wire mb_ctrl_rd_vld_d0;
reg mb0_ctrl_rd_vld_d0;
reg mb1_ctrl_rd_vld_d0;
reg mb2_ctrl_rd_vld_d0;
reg mb3_ctrl_rd_vld_d0;
assign mb_ctrl_rd_vld_d0 = mb0_ctrl_rd_vld_d0 | mb1_ctrl_rd_vld_d0 |
                        mb2_ctrl_rd_vld_d0 | mb3_ctrl_rd_vld_d0;
always @(posedge clk or negedge rst_n) begin
  if(!rst_n) begin
    l2_l1_rd_vld_d0 <= 1'b0;
    l2_l1_rd_data_d0 <= {`CACHELINE_SIZE{1'b0}};
  end
  else if(mb_ctrl_rd_vld_d0) begin
    l2_l1_rd_vld_d0 <= 1'b0;
    l2_l1_rd_data_d0 <= {`CACHELINE_SIZE{1'b0}};
  end
  else if(l2_l1_rd_vld) begin
    l2_l1_rd_vld_d0 <= l2_l1_rd_vld;
    l2_l1_rd_data_d0 <= l2_l1_rd_data;
  end
  else begin
    l2_l1_rd_vld_d0 <= l2_l1_rd_vld_d0;
    l2_l1_rd_data_d0 <= l2_l1_rd_data_d0;
  end
end
always @(posedge clk or negedge rst_n) begin
  if(!rst_n) begin
    l2_l1_rd_vld_d1 <= 1'b0;
    l2_l1_rd_data_d1 <= {`CACHELINE_SIZE{1'b0}};
  end
  else if(mb_ctrl_rd_vld_d0)begin
    l2_l1_rd_vld_d1 <= 1'b0;
    l2_l1_rd_data_d1 <= {`CACHELINE_SIZE{1'b0}};
  end
  else if(l2_l1_rd_vld_d0)begin
    l2_l1_rd_vld_d1 <= 1'b1;
    l2_l1_rd_data_d1 <= l2_l1_rd_data_d0;
  end
  else begin
    l2_l1_rd_vld_d1 <= l2_l1_rd_vld_d1;
    l2_l1_rd_data_d1 <= l2_l1_rd_data_d1 ;
  end
end
always @(posedge clk or negedge rst_n) begin
  if(!rst_n) begin
    grant_fifo_dout_d0 <= 4'b0;
  end
  else if(mb_ctrl_rd_vld_d0)begin
    grant_fifo_dout_d0 <= 4'b0;
  end
  else if(l2_l1_rd_vld)begin
    grant_fifo_dout_d0 <= grant_fifo_dout;
  end
  else begin
    grant_fifo_dout_d0 <= grant_fifo_dout_d0;
  end
end
always @(posedge clk or negedge rst_n) begin
  if(!rst_n) begin
    grant_fifo_dout_d1 <= 4'b0;
  end
  else if(mb_ctrl_rd_vld_d0) begin
    grant_fifo_dout_d1 <= 4'b0;
  end
  else if(|grant_fifo_dout_d0) begin
    grant_fifo_dout_d1 <= grant_fifo_dout_d0 ;
  end
  else begin
    grant_fifo_dout_d1 <= grant_fifo_dout_d1;
  end
end
always @(posedge clk or negedge rst_n) begin
  if(!rst_n) begin
    cls_flg_all_d0 <= 1'b0;
  end
  else if(mb_ctrl_rd_vld_d0)begin
    cls_flg_all_d0 <= 1'b0;
  end
  else if(cls_flg_all)begin
    cls_flg_all_d0 <= cls_flg_all;
  end
  else begin
    cls_flg_all_d0 <= cls_flg_all_d0;
  end
end
wire ctrl_mb_block;
assign ctrl_mb_block = ctrl_mb0_block | ctrl_mb1_block |
                       ctrl_mb2_block | ctrl_mb3_block; 
reg  [`CACHELINE_SIZE-1:0]  mb0_ctrl_rd_data_d0;
reg  [`CACHELINE_SIZE-1:0]  mb1_ctrl_rd_data_d0;
reg  [`CACHELINE_SIZE-1:0]  mb2_ctrl_rd_data_d0;
reg  [`CACHELINE_SIZE-1:0]  mb3_ctrl_rd_data_d0;
always @(*) begin
  if(l2_l1_rd_vld_d1 && cls_flg_all_d0 &&(!ctrl_mb_block))begin
    mb0_ctrl_rd_vld_d0 = l2_l1_rd_vld_d1&grant_fifo_dout_d1[0];    
    mb1_ctrl_rd_vld_d0 = l2_l1_rd_vld_d1&grant_fifo_dout_d1[1];    
    mb2_ctrl_rd_vld_d0 = l2_l1_rd_vld_d1&grant_fifo_dout_d1[2];    
    mb3_ctrl_rd_vld_d0 = l2_l1_rd_vld_d1&grant_fifo_dout_d1[3];    
    mb0_ctrl_rd_data_d0 = l2_l1_rd_data_d1; 
    mb1_ctrl_rd_data_d0 = l2_l1_rd_data_d1; 
    mb2_ctrl_rd_data_d0 = l2_l1_rd_data_d1; 
    mb3_ctrl_rd_data_d0 = l2_l1_rd_data_d1;   
  end
  else if(l2_l1_rd_vld_d0 && (!cls_flg_all) &&(!ctrl_mb_block))begin
    mb0_ctrl_rd_vld_d0 = l2_l1_rd_vld_d0&grant_fifo_dout_d0[0];    
    mb1_ctrl_rd_vld_d0 = l2_l1_rd_vld_d0&grant_fifo_dout_d0[1];    
    mb2_ctrl_rd_vld_d0 = l2_l1_rd_vld_d0&grant_fifo_dout_d0[2];    
    mb3_ctrl_rd_vld_d0 = l2_l1_rd_vld_d0&grant_fifo_dout_d0[3];    
    mb0_ctrl_rd_data_d0 = l2_l1_rd_data_d0; 
    mb1_ctrl_rd_data_d0 = l2_l1_rd_data_d0; 
    mb2_ctrl_rd_data_d0 = l2_l1_rd_data_d0; 
    mb3_ctrl_rd_data_d0 = l2_l1_rd_data_d0;   
  end
  else begin
    mb0_ctrl_rd_vld_d0 = 1'b0;
    mb1_ctrl_rd_vld_d0 = 1'b0;
    mb2_ctrl_rd_vld_d0 = 1'b0;
    mb3_ctrl_rd_vld_d0 = 1'b0;
    mb0_ctrl_rd_data_d0 = {`CACHELINE_SIZE{1'b0}};
    mb1_ctrl_rd_data_d0 = {`CACHELINE_SIZE{1'b0}};
    mb2_ctrl_rd_data_d0 = {`CACHELINE_SIZE{1'b0}};
    mb3_ctrl_rd_data_d0 = {`CACHELINE_SIZE{1'b0}};
  end
end
assign rarbiter_mb0_rdmissfifo_en = mb0_ctrl_rd_vld_d0;
assign rarbiter_mb1_rdmissfifo_en = mb1_ctrl_rd_vld_d0;
assign rarbiter_mb2_rdmissfifo_en = mb2_ctrl_rd_vld_d0;
assign rarbiter_mb3_rdmissfifo_en = mb3_ctrl_rd_vld_d0;
always @(posedge clk or negedge rst_n) begin
  if(!rst_n) begin
    mb0_ctrl_rd_vld <= 1'b0;
    mb1_ctrl_rd_vld <= 1'b0;
    mb2_ctrl_rd_vld <= 1'b0;
    mb3_ctrl_rd_vld <= 1'b0;
    mb0_ctrl_rd_data <= {`CACHELINE_SIZE{1'b0}};
    mb1_ctrl_rd_data <= {`CACHELINE_SIZE{1'b0}};
    mb2_ctrl_rd_data <= {`CACHELINE_SIZE{1'b0}};
    mb3_ctrl_rd_data <= {`CACHELINE_SIZE{1'b0}};
  end
  else begin
    mb0_ctrl_rd_vld <= mb0_ctrl_rd_vld_d0; 
    mb1_ctrl_rd_vld <= mb1_ctrl_rd_vld_d0; 
    mb2_ctrl_rd_vld <= mb2_ctrl_rd_vld_d0; 
    mb3_ctrl_rd_vld <= mb3_ctrl_rd_vld_d0; 
    mb0_ctrl_rd_data <= mb0_ctrl_rd_data_d0;
    mb1_ctrl_rd_data <= mb1_ctrl_rd_data_d0;
    mb2_ctrl_rd_data <= mb2_ctrl_rd_data_d0;
    mb3_ctrl_rd_data <= mb3_ctrl_rd_data_d0;
  end
end
endmodule
        
