`timescale 1ns / 1ps

module crossbar #(
    parameter CHANNEL_NUM       = 1,
    parameter BANK_NUM          = 4,
    parameter FIFO_DEPTH        = 8,
    parameter ID_WIDTH          = 8,
    parameter ADDR_WIDTH        = 32,
    parameter DATA_WIDTH        = 32,
    parameter BE_WIDTH          = 4,     // [关键修复 1] 增加 BE_WIDTH
    parameter CACHELINE_SIZE    = 512,
    parameter L1CACHE_SIZE      = 65536,
    parameter WAY_NUM           = 4 
)(  
    input           clk,
    input           rst_n,
    
    // Channel 输入
    input           [(ID_WIDTH + ADDR_WIDTH) * CHANNEL_NUM - 1:0] ch_req_packets,
    // [关键修复 2] 补齐 BE_WIDTH 
    input           [(DATA_WIDTH + BE_WIDTH + ID_WIDTH + ADDR_WIDTH) * CHANNEL_NUM - 1:0] ch_write_packets,
    input           [CHANNEL_NUM - 1:0] ch_write_valid,
    input           [CHANNEL_NUM - 1:0] ch_req_valid,
    output          [CHANNEL_NUM - 1:0] ch_write_ready,
    output          [CHANNEL_NUM - 1:0] ch_req_ready,
    
    // [关键修复 3] 分离出独立的读写阻塞信号
    input           [BANK_NUM - 1:0] bank_rd_block, 
    input           [BANK_NUM - 1:0] bank_wr_block, 
    
    // Bank 输出
    output          [(ID_WIDTH + ADDR_WIDTH) * BANK_NUM - 1:0] bank_out_packets,
    // [关键修复 4] 补齐 BE_WIDTH，且乘数必须是 BANK_NUM
    output          [(DATA_WIDTH + BE_WIDTH + ID_WIDTH + ADDR_WIDTH) * BANK_NUM - 1:0] bank_out_write_packets, 
    output          [BANK_NUM - 1:0] bank_out_valid, 
    output          [BANK_NUM - 1:0] bank_out_write_valid
);

localparam DIN_WIDTH = ID_WIDTH + ADDR_WIDTH;
localparam DOUT_WIDTH = DIN_WIDTH;
localparam BANK_SEL_WIDTH = $clog2(BANK_NUM);
localparam OFFSET_WIDTH   = $clog2(CACHELINE_SIZE>>3);
localparam SET_NUMS       = (L1CACHE_SIZE>>$clog2(BANK_NUM)>>$clog2(WAY_NUM)>>$clog2(CACHELINE_SIZE>>3));
localparam SETADDR_WIDTH  = $clog2(SET_NUMS);

// ==================== Crossbar Read 实例化 ====================
crossbar_read #(
    .CHANNEL_NUM    (CHANNEL_NUM),
    .BANK_NUM       (BANK_NUM),
    .FIFO_DEPTH     (FIFO_DEPTH),
    .ID_WIDTH       (ID_WIDTH),
    .ADDR_WIDTH     (ADDR_WIDTH),
    .CACHELINE_SIZE (CACHELINE_SIZE),
    .L1CACHE_SIZE   (L1CACHE_SIZE),
    .WAY_NUM        (WAY_NUM)
) u_crossbar_read (
    .clk              (clk),
    .rst_n            (rst_n),
    .ch_req_packets   (ch_req_packets),
    .ch_req_valid     (ch_req_valid),
    .ch_req_ready     (ch_req_ready),
    .bank_block       (bank_rd_block),  // 连接独立的读阻塞
    .bank_out_packets (bank_out_packets),
    .bank_out_valid   (bank_out_valid)
);

// ==================== Crossbar Write 实例化 ====================
crossbar_write #(
    .CHANNEL_NUM    (CHANNEL_NUM),
    .BANK_NUM       (BANK_NUM),
    .FIFO_DEPTH     (FIFO_DEPTH),
    .ID_WIDTH       (ID_WIDTH),
    .ADDR_WIDTH     (ADDR_WIDTH),
    .DATA_WIDTH     (DATA_WIDTH),
    .BE_WIDTH       (BE_WIDTH),      // 传入 BE_WIDTH
    .CACHELINE_SIZE (CACHELINE_SIZE),
    .L1CACHE_SIZE   (L1CACHE_SIZE),
    .WAY_NUM        (WAY_NUM)
 ) u_crossbar_write (
    .clk              (clk),
    .rst_n            (rst_n),
    .ch_req_packets   (ch_write_packets),
    .ch_req_valid     (ch_write_valid),
    .ch_req_ready     (ch_write_ready),
    .bank_block       (bank_wr_block),   // 连接独立的写阻塞
    .bank_out_packets (bank_out_write_packets),
    .bank_out_valid   (bank_out_write_valid)
);

endmodule