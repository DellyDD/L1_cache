`include "l1cache_define.vh"
module l1_tag_sram
(
input                               clk                   , 
input                               rst_n                 , 
input                               clr_en                , 
input                               ctrl_tag_rdreq_rd_en  ,
input     [`SETADDR_WIDTH-1:0]      ctrl_tag_rdreq_rd_addr,
output    [(`TAG_SRAM_WIDTH<<2)-1:0]tag_ctrl_rdreq_rd_data,
input                               ctrl_tag_wrreq_rd_en  ,
input     [`SETADDR_WIDTH-1:0]      ctrl_tag_wrreq_rd_addr,
output    [(`TAG_SRAM_WIDTH<<2)-1:0]tag_ctrl_wrreq_rd_data,
input     [`WAY_NUM-1:0]            ctrl_tag_wr_en        ,
input     [`SETADDR_WIDTH-1:0]      ctrl_tag_wr_addr      ,
input     [`TAG_SRAM_WIDTH-1:0]     ctrl_tag_wr_data     //21bits 
);
wire[95:0]     rdata1;
wire[95:0]     rdata2;

reg  ctrl_tag_rdreq_rd_en_d0;
reg  ctrl_tag_wrreq_rd_en_d0;

always @(posedge clk or negedge rst_n) begin
  if(!rst_n) begin
    ctrl_tag_rdreq_rd_en_d0 <= 1'b0;
  end
  else begin
    ctrl_tag_rdreq_rd_en_d0 <= ctrl_tag_rdreq_rd_en;
  end
end

always @(posedge clk or negedge rst_n) begin
  if(!rst_n) begin
    ctrl_tag_wrreq_rd_en_d0 <= 1'b0;
  end
  else begin
    ctrl_tag_wrreq_rd_en_d0 <= ctrl_tag_wrreq_rd_en;
  end
end

wire[11:0] we;
wire [95 : 0] din;
assign we = {{3{ctrl_tag_wr_en[3]}},{3{ctrl_tag_wr_en[2]}},{3{ctrl_tag_wr_en[1]}},{3{ctrl_tag_wr_en[0]}}};
// 数据完美对齐到底层的 24-bit 槽位
assign din = {4{3'b0,ctrl_tag_wr_data}};

// 👇 终极修复：直接按纯净的 TAG_SRAM_WIDTH 步长提取，拒绝任何截断位移和 Z 态混入！
assign tag_ctrl_rdreq_rd_data = ctrl_tag_rdreq_rd_en_d0 ? 
                                {rdata1[72 +: `TAG_SRAM_WIDTH],
                                 rdata1[48 +: `TAG_SRAM_WIDTH],
                                 rdata1[24 +: `TAG_SRAM_WIDTH],
                                 rdata1[0  +: `TAG_SRAM_WIDTH]} : {(`TAG_SRAM_WIDTH<<2){1'b0}};

assign tag_ctrl_wrreq_rd_data = ctrl_tag_wrreq_rd_en_d0 ? 
                                {rdata2[72 +: `TAG_SRAM_WIDTH],
                                 rdata2[48 +: `TAG_SRAM_WIDTH],
                                 rdata2[24 +: `TAG_SRAM_WIDTH],
                                 rdata2[0  +: `TAG_SRAM_WIDTH]} : {(`TAG_SRAM_WIDTH<<2){1'b0}};

ram2p_64_96_bm u0_ram2p_64_96_bm (
  .clk  (clk)                     ,
  .waddr(ctrl_tag_wr_addr)        ,
  .raddr(ctrl_tag_rdreq_rd_addr)  ,
  .datai(din)                     ,
  .wr   (|ctrl_tag_wr_en)         ,
  .we   (we)                      ,
  .rd   (ctrl_tag_rdreq_rd_en)    ,
  .datao(rdata1)
);
ram2p_64_96_bm u1_ram2p_64_96_bm (
  .clk  (clk)                      ,
  .waddr(ctrl_tag_wr_addr)         ,
  .raddr(ctrl_tag_wrreq_rd_addr)   ,
  .datai(din)                      ,
  .wr   (|ctrl_tag_wr_en)          ,
  .we   (we)                       ,
  .rd   (ctrl_tag_wrreq_rd_en)     ,
  .datao(rdata2)
);
endmodule