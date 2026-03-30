`include "l1cache_define.vh"

module wr_rd_arbiter #(
    parameter ADDR_WIDTH = `ADDR_WIDTH,
    parameter DATA_WIDTH = `DATA_WIDTH,
    parameter ID_WIDTH   = `ID_WIDTH,
    parameter BE_WIDTH   = `BE_WIDTH
)(
    input  wire clk,
    input  wire rst_n,

    // [关键修复 1] 新增反压信号，防止 Cache 满载时产生错乱
    input  wire                                  pipe_stall,

    // 1. 读请求通道 (来自 Crossbar Read)
    input  wire                                  cb_ctrl_rdreq_valid,
    input  wire [ID_WIDTH + ADDR_WIDTH - 1 : 0]  cb_ctrl_rdreq_packets,
    output wire                                  ctrl_cb4x4_rdreq_block,

    // 2. 写请求通道 (来自 Crossbar Write)
    input  wire                                                      wrreqbuf_ctrl_wrreq_valid,
    input  wire [DATA_WIDTH + BE_WIDTH + ID_WIDTH + ADDR_WIDTH -1:0] wrreqbuf_ctrl_wrreq_packets,
    output reg                                                       ctrl_wrreqbuf_wrreq_block,

    // 3. 仲裁输出 (去往 Pipeline)
    output reg                                                       arb_req_valid,
    output reg                                                       arb_req_write, // 1=Write, 0=Read
    output reg [`ARB_PACKET_WIDTH - 1 : 0]                           arb_req_packet
);

    // =========================================================================
    // 内部解包信号
    // =========================================================================
    wire [ID_WIDTH-1:0]   rd_id;
    wire [ADDR_WIDTH-1:0] rd_addr;
    
    assign rd_id   = cb_ctrl_rdreq_packets[ADDR_WIDTH + ID_WIDTH - 1 : ADDR_WIDTH];
    assign rd_addr = cb_ctrl_rdreq_packets[ADDR_WIDTH - 1 : 0];

    wire [DATA_WIDTH-1:0] wr_data;
    wire [BE_WIDTH-1:0]   wr_be;
    wire [ID_WIDTH-1:0]   wr_id;
    wire [ADDR_WIDTH-1:0] wr_addr;

    assign wr_data = wrreqbuf_ctrl_wrreq_packets[ADDR_WIDTH + ID_WIDTH + BE_WIDTH + DATA_WIDTH - 1 : ADDR_WIDTH + ID_WIDTH + BE_WIDTH];
    assign wr_be   = wrreqbuf_ctrl_wrreq_packets[ADDR_WIDTH + ID_WIDTH + BE_WIDTH - 1 : ADDR_WIDTH + ID_WIDTH];
    assign wr_id   = wrreqbuf_ctrl_wrreq_packets[ADDR_WIDTH + ID_WIDTH - 1 : ADDR_WIDTH];
    assign wr_addr = wrreqbuf_ctrl_wrreq_packets[ADDR_WIDTH - 1 : 0];

    // =========================================================================
    // 仲裁逻辑 ([关键修复 2] 接入反压)
    // =========================================================================
    assign ctrl_cb4x4_rdreq_block = pipe_stall | wrreqbuf_ctrl_wrreq_valid;
    
    always @(*) begin
        ctrl_wrreqbuf_wrreq_block = pipe_stall; 
    end

    always @(*) begin
        arb_req_valid  = 1'b0;
        arb_req_write  = 1'b0;
        arb_req_packet = {`ARB_PACKET_WIDTH{1'b0}};

        if (wrreqbuf_ctrl_wrreq_valid) begin
            arb_req_valid = 1'b1;
            arb_req_write = 1'b1;
            // [关键修复 3] 严格匹配 Top 层期望的打包顺序: {Type(1), DATA, BE, ID, ADDR}
            arb_req_packet = {1'b1, wr_data, wr_be, wr_id, wr_addr};
            
        end else if (cb_ctrl_rdreq_valid) begin
            arb_req_valid = 1'b1;
            arb_req_write = 1'b0;
            // 读操作填 0，低位保持 ID 和 ADDR
            arb_req_packet = {1'b0, {DATA_WIDTH{1'b0}}, {BE_WIDTH{1'b0}}, rd_id, rd_addr};
        end
    end

endmodule