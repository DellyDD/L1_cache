`include "l1cache_define.vh"
module l1_vd_sram
(
    input                          clk                  , 
    input                          rst_n                , 
    input                          clr_en               , 
    
    input                          ctrl_vd_rdreq_rd_en  ,
    input [`SETADDR_WIDTH-1:0]     ctrl_vd_rdreq_rd_addr,
    output [22:0]                  vd_ctrl_rdreq_rd_data, // 【修改】拓宽为 23 bits
    
    input                          ctrl_vd_wrreq_rd_en  ,
    input [`SETADDR_WIDTH-1:0]     ctrl_vd_wrreq_rd_addr,
    output [22:0]                  vd_ctrl_wrreq_rd_data, // 【修改】拓宽为 23 bits
    
    input                          ctrl_vd_wr_en        , // 【修改】由于合并为一个，不再需要 4-bit 使能
    input [`SETADDR_WIDTH-1:0]     ctrl_vd_wr_addr      ,
    input [22:0]                   ctrl_vd_wr_data        // 【修改】拓宽为 23 bits
);
    
    wire [22:0] rdata1;
    wire [22:0] rdata2;

    // 调用你参数化写得很好的 RAM
    l1_ram2r1w #(.DEPTH(`SET_NUMS), .DATA_WIDTH(23)) l1_vd_sram_set(
        .clk    (clk), 
        .rst_n  (rst_n),
        .clr_en (clr_en),
        .wr_en  (ctrl_vd_wr_en),
        .waddr  (ctrl_vd_wr_addr),
        .wdata  (ctrl_vd_wr_data),
        .rd1_en (ctrl_vd_rdreq_rd_en),  
        .raddr1 (ctrl_vd_rdreq_rd_addr),  
        .rdata1 (rdata1),
        .rd2_en (ctrl_vd_wrreq_rd_en),  
        .raddr2 (ctrl_vd_wrreq_rd_addr),  
        .rdata2 (rdata2)
    );

    reg  ctrl_vd_rdreq_rd_en_d0;
    reg  ctrl_vd_wrreq_rd_en_d0;

    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            ctrl_vd_rdreq_rd_en_d0 <= 1'b0;
            ctrl_vd_wrreq_rd_en_d0 <= 1'b0;
        end else begin
            ctrl_vd_rdreq_rd_en_d0 <= ctrl_vd_rdreq_rd_en;
            ctrl_vd_wrreq_rd_en_d0 <= ctrl_vd_wrreq_rd_en;
        end
    end

    assign vd_ctrl_rdreq_rd_data = ctrl_vd_rdreq_rd_en_d0 ? rdata1 : 23'd0;
    assign vd_ctrl_wrreq_rd_data = ctrl_vd_wrreq_rd_en_d0 ? rdata2 : 23'd0;

endmodule