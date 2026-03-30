`include "l1cache_define.vh"

module obi_to_reqbuf_adapter (
    // -------------------------------------
    // 1. CV32E40P OBI Data Interface (Slave Side)
    // -------------------------------------
    input  wire                   clk,
    input  wire                   rst_n,

    input  wire                   data_req_o,    // CPU 请求
    input  wire                   data_we_o,     // CPU 写使能
    input  wire [3:0]             data_be_o,     // CPU 字节使能
    input  wire [`ADDR_WIDTH-1:0] data_addr_o,   // CPU 地址
    input  wire [`DATA_WIDTH-1:0] data_wdata_o,  // CPU 写数据
    
    output reg                    data_gnt_i,    // 返回给 CPU 的 Grant

    // -------------------------------------
    // 2. Req_Buf Interface (Master Side)
    // -------------------------------------
    // 写通道
    output reg                    mpu_l1_wr_en,
    output reg [`ADDR_WIDTH-1:0]  mpu_l1_wr_addr,
    output reg [`DATA_WIDTH-1:0]  mpu_l1_wr_data,
    output reg [`BE_WIDTH-1:0]    mpu_l1_wr_be,   // [新增] 传递 BE
    input  wire                   reqbuf_mpu_wr_ready,

    // 读通道
    output reg                    mpu_l1_rd_en,
    output reg [`ADDR_WIDTH-1:0]  mpu_l1_rd_addr,
    output reg [`ID_WIDTH-1:0]    mpu_l1_rd_id,
    input  wire                   reqbuf_mpu_rd_ready
);

    // ============================================================
    // 1. 信号直连 (Pass-through)
    // ============================================================
    always @(*) begin
        // 写信号直连
        mpu_l1_wr_addr = data_addr_o;
        mpu_l1_wr_data = data_wdata_o;
        mpu_l1_wr_be   = data_be_o;

        // 读信号直连
        mpu_l1_rd_addr = data_addr_o;
        mpu_l1_rd_id   = {`ID_WIDTH{1'b0}}; // CV32 不用 ID，这里填 0
    end

    // ============================================================
    // 2. 请求分流 (Steering Logic)
    // ============================================================
    always @(*) begin
        mpu_l1_wr_en = 1'b0;
        mpu_l1_rd_en = 1'b0;

        if (data_req_o) begin
            if (data_we_o) begin
                mpu_l1_wr_en = 1'b1; // 写请求
            end else begin
                mpu_l1_rd_en = 1'b1; // 读请求
            end
        end
    end

    // ============================================================
    // 3. 握手生成 (Grant Logic)
    // ============================================================
    always @(*) begin
        data_gnt_i = 1'b0;
        
        if (data_req_o) begin
            if (data_we_o) begin
                // 写请求：看写 FIFO 是否满
                data_gnt_i = reqbuf_mpu_wr_ready;
            end else begin
                // 读请求：看读 FIFO 是否满
                data_gnt_i = reqbuf_mpu_rd_ready;
            end
        end
    end

endmodule