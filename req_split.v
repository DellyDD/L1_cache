`include "l1cache_define.vh"

module req_split #(
    // 使用宏定义或参数来确定位宽
    parameter ADDR_WIDTH = `ADDR_WIDTH,
    parameter DATA_WIDTH = `DATA_WIDTH,
    parameter ID_WIDTH   = `ID_WIDTH,
    parameter BE_WIDTH   = `BE_WIDTH,
    // ReqBuf 输出的总包宽 = 3(Type) + BE + ID + Data + Addr
    // 注意：req_buf.v 中定义的是 `PACKET_WIDTH:0`，需确保此处位宽一致
    parameter REQ_PACKET_WIDTH = 3 + BE_WIDTH + ID_WIDTH + DATA_WIDTH + ADDR_WIDTH
)(
    // ==========================================
    // 1. Input Interface (from ReqBuf)
    // ==========================================
    input  wire                         req_valid,
    input  wire [REQ_PACKET_WIDTH-1:0]  req_packet,
    output reg                          req_block,  // 1=Block ReqBuf (Backpressure)

    // ==========================================
    // 2. Output Interface (to Crossbar Read)
    // Packet Format: {ID, ADDR}
    // ==========================================
    output reg                          rd_valid,
    output reg [ID_WIDTH+ADDR_WIDTH-1:0] rd_packet,
    input  wire                         rd_ready,   // From Crossbar (1=Ready)

    // ==========================================
    // 3. Output Interface (to Crossbar Write)
    // Packet Format: {DATA, BE, ID, ADDR}
    // ==========================================
    output reg                          wr_valid,
    output reg [DATA_WIDTH+BE_WIDTH+ID_WIDTH+ADDR_WIDTH-1:0] wr_packet,
    input  wire                         wr_ready    // From Crossbar (1=Ready)
);

    // =========================================================================
    // 1. 解包逻辑 (Unpack ReqBuf Packet)
    // ReqBuf Packet Structure: {Type(3), BE, ID, Data, Addr}
    // =========================================================================
    
    // 定义各字段在包中的偏移量 (LSB First)
    localparam ADDR_LSB = 0;
    localparam DATA_LSB = ADDR_LSB + ADDR_WIDTH;
    localparam ID_LSB   = DATA_LSB + DATA_WIDTH;
    localparam BE_LSB   = ID_LSB   + ID_WIDTH;
    localparam TYPE_LSB = BE_LSB   + BE_WIDTH;

    wire [ADDR_WIDTH-1:0] pkt_addr;
    wire [DATA_WIDTH-1:0] pkt_data;
    wire [ID_WIDTH-1:0]   pkt_id;
    wire [BE_WIDTH-1:0]   pkt_be;
    wire [2:0]            pkt_type;

    assign pkt_addr = req_packet[ADDR_LSB +: ADDR_WIDTH];
    assign pkt_data = req_packet[DATA_LSB +: DATA_WIDTH];
    assign pkt_id   = req_packet[ID_LSB   +: ID_WIDTH];
    assign pkt_be   = req_packet[BE_LSB   +: BE_WIDTH];
    assign pkt_type = req_packet[TYPE_LSB +: 3];

    // 判断请求类型 (req_buf.v: Write=3'b100, Read=3'b000)
    wire is_write;
    assign is_write = pkt_type[2]; // Bit 2 为 1 则是写请求

    // =========================================================================
    // 2. 路由与重打包逻辑 (Routing & Re-pack)
    // =========================================================================

    always @(*) begin
        // 默认状态：无效，不阻塞
        rd_valid  = 1'b0;
        rd_packet = {(ID_WIDTH+ADDR_WIDTH){1'b0}};
        
        wr_valid  = 1'b0;
        wr_packet = {(DATA_WIDTH+BE_WIDTH+ID_WIDTH+ADDR_WIDTH){1'b0}};
        
        req_block = 1'b0;

        if (req_valid) begin
            if (is_write) begin
                // -------------- 写路径 --------------
                wr_valid = 1'b1;
                
                // 重组包以匹配 Crossbar Write 接口: {DATA, BE, ID, ADDR}
                wr_packet = {pkt_data, pkt_be, pkt_id, pkt_addr};
                
                // 流控：如果 Crossbar Write 不 Ready，则阻塞 ReqBuf
                // 注意：req_block 高有效，wr_ready 高有效，逻辑取反
                req_block = ~wr_ready; 
                
            end else begin
                // -------------- 读路径 --------------
                rd_valid = 1'b1;
                
                // 重组包以匹配 Crossbar Read 接口: {ID, ADDR}
                rd_packet = {pkt_id, pkt_addr};
                
                // 流控：如果 Crossbar Read 不 Ready，则阻塞 ReqBuf
                req_block = ~rd_ready;
            end
        end
    end

endmodule