`timescale 1ns / 1ps
`include "l1cache_define.vh"

module l1_wb_arbiter #(
    parameter ADDR_WIDTH = `ADDR_WIDTH,
    parameter DATA_WIDTH = `DATA_WIDTH
)(
    input  wire clk,
    input  wire rst_n,

    // -----------------------------------------------------------
    // 接收 4 个 Bank 的写通/换出请求
    // -----------------------------------------------------------
    input  wire                    ctrl_wb0_wr_en,
    input  wire                    ctrl_wb0_is_evict, // 【新增】
    input  wire [DATA_WIDTH-1:0]   ctrl_wb0_data,
    input  wire [ADDR_WIDTH-1:0]   ctrl_wb0_addr,
    output wire                    wb0_ctrl_buf_full,
    output wire                    wb0_ctrl_buf_empty,

    input  wire                    ctrl_wb1_wr_en,
    input  wire                    ctrl_wb1_is_evict, // 【新增】
    input  wire [DATA_WIDTH-1:0]   ctrl_wb1_data,
    input  wire [ADDR_WIDTH-1:0]   ctrl_wb1_addr,
    output wire                    wb1_ctrl_buf_full,
    output wire                    wb1_ctrl_buf_empty,

    input  wire                    ctrl_wb2_wr_en,
    input  wire                    ctrl_wb2_is_evict, // 【新增】
    input  wire [DATA_WIDTH-1:0]   ctrl_wb2_data,
    input  wire [ADDR_WIDTH-1:0]   ctrl_wb2_addr,
    output wire                    wb2_ctrl_buf_full,
    output wire                    wb2_ctrl_buf_empty,

    input  wire                    ctrl_wb3_wr_en,
    input  wire                    ctrl_wb3_is_evict, // 【新增】
    input  wire [DATA_WIDTH-1:0]   ctrl_wb3_data,
    input  wire [ADDR_WIDTH-1:0]   ctrl_wb3_addr,
    output wire                    wb3_ctrl_buf_full,
    output wire                    wb3_ctrl_buf_empty,

    // -----------------------------------------------------------
    // 发送给外界 L2 Cache 的接口
    // -----------------------------------------------------------
    input  wire                    l2_l1_wr_rdy,
    output reg                     l1_l2_wr_en,
    output reg                     l1_l2_is_evict,    // 【新增】
    output reg  [ADDR_WIDTH-1:0]   l1_l2_wr_addr,
    output reg  [DATA_WIDTH-1:0]   l1_l2_wr_data
);

    // =======================================================================
    // 内部 1-Deep 缓存 (去除二维数组，采用独立寄存器和一维向量)
    // =======================================================================
    reg [DATA_WIDTH-1:0] buf_data_0, buf_data_1, buf_data_2, buf_data_3;
    reg [ADDR_WIDTH-1:0] buf_addr_0, buf_addr_1, buf_addr_2, buf_addr_3;
    reg                  buf_is_evict_0, buf_is_evict_1, buf_is_evict_2, buf_is_evict_3; // 【新增】缓存evict标志
    reg [3:0]            buf_valid;

    // 反压信号直连
    assign wb0_ctrl_buf_full = buf_valid[0];
    assign wb1_ctrl_buf_full = buf_valid[1];
    assign wb2_ctrl_buf_full = buf_valid[2];
    assign wb3_ctrl_buf_full = buf_valid[3];

    assign wb0_ctrl_buf_empty = !buf_valid[0];
    assign wb1_ctrl_buf_empty = !buf_valid[1];
    assign wb2_ctrl_buf_empty = !buf_valid[2];
    assign wb3_ctrl_buf_empty = !buf_valid[3];

    // =======================================================================
    // 组合逻辑：基于优先级的路由 (Bank 0 > 1 > 2 > 3)
    // =======================================================================
    reg [1:0] grant_id;

    always @(*) begin
        l1_l2_wr_en    = 1'b0;
        l1_l2_wr_addr  = {ADDR_WIDTH{1'b0}};
        l1_l2_wr_data  = {DATA_WIDTH{1'b0}};
        l1_l2_is_evict = 1'b0; // 【新增】
        grant_id       = 2'b00;

        if (buf_valid[0]) begin
            l1_l2_wr_en    = 1'b1;
            l1_l2_wr_addr  = buf_addr_0;
            l1_l2_wr_data  = buf_data_0;
            l1_l2_is_evict = buf_is_evict_0; // 【新增】
            grant_id       = 2'b00;
        end else if (buf_valid[1]) begin
            l1_l2_wr_en    = 1'b1;
            l1_l2_wr_addr  = buf_addr_1;
            l1_l2_wr_data  = buf_data_1;
            l1_l2_is_evict = buf_is_evict_1; // 【新增】
            grant_id       = 2'b01;
        end else if (buf_valid[2]) begin
            l1_l2_wr_en    = 1'b1;
            l1_l2_wr_addr  = buf_addr_2;
            l1_l2_wr_data  = buf_data_2;
            l1_l2_is_evict = buf_is_evict_2; // 【新增】
            grant_id       = 2'b10;
        end else if (buf_valid[3]) begin
            l1_l2_wr_en    = 1'b1;
            l1_l2_wr_addr  = buf_addr_3;
            l1_l2_wr_data  = buf_data_3;
            l1_l2_is_evict = buf_is_evict_3; // 【新增】
            grant_id       = 2'b11;
        end
    end

    // =======================================================================
    // 时序逻辑：缓存的压入与弹出
    // =======================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            buf_valid <= 4'b0000;
            buf_data_0 <= {DATA_WIDTH{1'b0}}; buf_addr_0 <= {ADDR_WIDTH{1'b0}}; buf_is_evict_0 <= 1'b0;
            buf_data_1 <= {DATA_WIDTH{1'b0}}; buf_addr_1 <= {ADDR_WIDTH{1'b0}}; buf_is_evict_1 <= 1'b0;
            buf_data_2 <= {DATA_WIDTH{1'b0}}; buf_addr_2 <= {ADDR_WIDTH{1'b0}}; buf_is_evict_2 <= 1'b0;
            buf_data_3 <= {DATA_WIDTH{1'b0}}; buf_addr_3 <= {ADDR_WIDTH{1'b0}}; buf_is_evict_3 <= 1'b0;
        end else begin
            // 1. 数据弹出 (如果 L2 握手成功，清空对应 Bank 的 Valid)
            if (l1_l2_wr_en && l2_l1_wr_rdy) begin
                if (grant_id == 2'b00) buf_valid[0] <= 1'b0;
                if (grant_id == 2'b01) buf_valid[1] <= 1'b0;
                if (grant_id == 2'b10) buf_valid[2] <= 1'b0;
                if (grant_id == 2'b11) buf_valid[3] <= 1'b0;
            end

            // 2. 数据压入 (接收来自 Cache Controller 的脉冲)
            if (ctrl_wb0_wr_en) begin buf_valid[0] <= 1'b1;
                buf_data_0 <= ctrl_wb0_data; buf_addr_0 <= ctrl_wb0_addr; buf_is_evict_0 <= ctrl_wb0_is_evict; end
            if (ctrl_wb1_wr_en) begin buf_valid[1] <= 1'b1;
                buf_data_1 <= ctrl_wb1_data; buf_addr_1 <= ctrl_wb1_addr; buf_is_evict_1 <= ctrl_wb1_is_evict; end
            if (ctrl_wb2_wr_en) begin buf_valid[2] <= 1'b1;
                buf_data_2 <= ctrl_wb2_data; buf_addr_2 <= ctrl_wb2_addr; buf_is_evict_2 <= ctrl_wb2_is_evict; end
            if (ctrl_wb3_wr_en) begin buf_valid[3] <= 1'b1;
                buf_data_3 <= ctrl_wb3_data; buf_addr_3 <= ctrl_wb3_addr; buf_is_evict_3 <= ctrl_wb3_is_evict; end
        end
    end

endmodule