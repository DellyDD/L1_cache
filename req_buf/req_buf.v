`include "l1cache_define.vh"

module req_buf (
    input                        clk                 ,
    input                        rst_n               ,
    
    // MPU Write Interface
    input                        mpu_l1_flush        ,
    input                        mpu_l1_wr_en        ,
    input [`ADDR_WIDTH-1:0]      mpu_l1_wr_addr      ,
    input [`DATA_WIDTH-1:0]      mpu_l1_wr_data      ,
    input [`BE_WIDTH-1:0]        mpu_l1_wr_be        , // [新增]
    output                       reqbuf_mpu_wr_ready ,
    
    // MPU Read Interface
    input                        mpu_l1_rd_en        ,
    input [`ID_WIDTH-1:0]        mpu_l1_rd_id        ,
    input [`ADDR_WIDTH-1:0]      mpu_l1_rd_addr      ,
    output                       reqbuf_mpu_rd_ready ,
    
    // Controller Interface
    output reg                   reqbuf_ctrl_valid   ,
    output reg [`PACKET_WIDTH:0] reqbuf_ctrl_packets , // 注意：这里是 WIDTH:0，比 define 多 1 位
    input                        ctrl_reqbuf_block   ,
    output                       l1_l2_flush         
);

    wire [`PACKET_WIDTH:0]  mpu_rdreq     ;
    wire [`PACKET_WIDTH:0]  mpu_wrreq     ;
    
    // 内部连线
    wire                    rdreq_wr_en   ;
    wire                    rdreq_rd_en   ;
    wire                    rdfifo_full   ;
    wire                    rdfifo_empty  ;
    
    wire                    wrreq_wr_en   ;
    wire                    wrreq_rd_en   ;
    wire                    wrfifo_full   ;
    wire                    wrfifo_empty  ;
    
    wire [`PACKET_WIDTH:0]  mpu_rdreq_tmp ;
    wire [`PACKET_WIDTH:0]  mpu_wrreq_tmp ;
    
    wire                    req_rd_en     ;
    wire                    reqbuf_ctrl_valid_tmp ;
    wire                    fifo_empty;
    
    reg                     wr_flush_reg ;
    reg [`PACKET_WIDTH:0]   reqbuf_ctrl_packets_tmp ;
    reg                     wrreq_rd_en_reg ;
    reg                     rdreq_rd_en_reg ;
    reg [`PACKET_WIDTH+1:0] packets_tmp_reg ; // WIDTH+1:0
    reg                     ctrl_reqbuf_block_reg ;
    reg                     shift_sign ; 

    // Ready 信号逻辑
    assign reqbuf_mpu_wr_ready = ~wrfifo_full ;
    assign reqbuf_mpu_rd_ready = ~rdfifo_full ;

    // =========================================================================
    // 包生成逻辑 (Packet Generation)
    // 目标结构: [Type(3)] [BE(4)] [Data(32)] [Addr(32)] = 71 bits
    // =========================================================================
    
    // 读请求包：Type=000, BE=0, Data=0 (Padding), Addr=Valid
    // 注意：Padding 的 0 的数量必须计算准确以匹配 PACKET_WIDTH
   
assign mpu_wrreq = mpu_l1_wr_en ? 
    {3'b100, mpu_l1_wr_be, {`ID_WIDTH{1'b0}}, mpu_l1_wr_data, mpu_l1_wr_addr} : 0;
    // 注意：CV32E40P 写操作通常没有 ID，这里填 0，或者你可以透传 mpu_l1_wr_id (如果你的接口有)

assign mpu_rdreq = mpu_l1_rd_en ? 
    {3'b000, {`BE_WIDTH{1'b0}}, mpu_l1_rd_id, {`DATA_WIDTH{1'b0}}, mpu_l1_rd_addr} : 0;
                   
    assign rdreq_wr_en = mpu_l1_rd_en && (~rdfifo_full) ;
    assign wrreq_wr_en = mpu_l1_wr_en && (~wrfifo_full) ;
    assign req_rd_en   = wrreq_rd_en_reg || rdreq_rd_en_reg ;

    // =========================================================================
    // FIFO 实例化
    // =========================================================================
    cache_fifo #(.FIFO_DEPTH(8), .DATA_WIDTH(`PACKET_WIDTH+1)) 
    rdreq_buf_fifo ( 
        .clk      (clk  ),
        .rst_n    (rst_n),
        .data_in  (mpu_rdreq),
        .rd_en    (rdreq_rd_en),
        .wr_en    (rdreq_wr_en),
        .data_out (mpu_rdreq_tmp),
        .empty    (rdfifo_empty),
        .full     (rdfifo_full )
    );

    cache_fifo #(.FIFO_DEPTH(8), .DATA_WIDTH(`PACKET_WIDTH+1)) 
    wrreq_buf_fifo ( 
        .clk      (clk  ),
        .rst_n    (rst_n),
        .data_in  (mpu_wrreq),
        .rd_en    (wrreq_rd_en),
        .wr_en    (wrreq_wr_en),
        .data_out (mpu_wrreq_tmp),
        .empty    (wrfifo_empty),
        .full     (wrfifo_full )
    );

    // =========================================================================
    // 仲裁与流控逻辑 (Arbitration Logic) - 保持原样
    // =========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            shift_sign <= 1'b0;
        end else if(rdfifo_empty) begin
            shift_sign <= 1'b0;
        end else if(wrfifo_empty) begin
            shift_sign <= 1'b1;
        end else if(ctrl_reqbuf_block) begin
            shift_sign <= shift_sign;
        end else begin
            shift_sign <= ~shift_sign;
        end
    end

    assign wrreq_rd_en = (~ctrl_reqbuf_block) && (~shift_sign) && (~wrfifo_empty) ;
    assign rdreq_rd_en = (~ctrl_reqbuf_block) && shift_sign    && (~rdfifo_empty);

    always@(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            wrreq_rd_en_reg   <= 1'b0 ;
            rdreq_rd_en_reg   <= 1'b0 ;
            ctrl_reqbuf_block_reg <= 1'b0 ;
        end else begin
            wrreq_rd_en_reg   <= wrreq_rd_en;
            rdreq_rd_en_reg   <= rdreq_rd_en;
            ctrl_reqbuf_block_reg <= ctrl_reqbuf_block;
        end
    end

    assign reqbuf_ctrl_valid_tmp = req_rd_en ;

    always@(*) begin
        if (wrreq_rd_en_reg) begin 
            reqbuf_ctrl_packets_tmp = mpu_wrreq_tmp ;
        end else if(rdreq_rd_en_reg) begin           
            reqbuf_ctrl_packets_tmp = mpu_rdreq_tmp ;
        end else begin
            reqbuf_ctrl_packets_tmp = 0 ;
        end
    end

    // 输出级流水线
    always@(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            packets_tmp_reg <= 0 ;
        end else if(ctrl_reqbuf_block && reqbuf_ctrl_valid_tmp) begin
            packets_tmp_reg <= {reqbuf_ctrl_packets_tmp, 1'b1};
        end else if(~ctrl_reqbuf_block && ~reqbuf_ctrl_valid_tmp) begin
            packets_tmp_reg <= 0;
        end else begin
            packets_tmp_reg <= packets_tmp_reg;
        end
    end

    always@(*) begin
        if(ctrl_reqbuf_block && reqbuf_ctrl_valid_tmp) begin
            reqbuf_ctrl_valid = 1'b0 ;
            reqbuf_ctrl_packets = 0 ;
        end else if(~ctrl_reqbuf_block && ctrl_reqbuf_block_reg && packets_tmp_reg[0]) begin
            reqbuf_ctrl_valid = 1'b1;
            // 注意：因为 packets_tmp_reg 是 [WIDTH+1:0]，最低位是有效位，所以数据是 [WIDTH+1:1]
            reqbuf_ctrl_packets = packets_tmp_reg[`PACKET_WIDTH+1:1] ;
        end else begin
            reqbuf_ctrl_valid = reqbuf_ctrl_valid_tmp;
            reqbuf_ctrl_packets = reqbuf_ctrl_packets_tmp;
        end
    end

    assign fifo_empty = rdfifo_empty && wrfifo_empty ;

    always@(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            wr_flush_reg <= 1'b0;
        end else if(mpu_l1_flush) begin
            wr_flush_reg <= 1'b1;
        end else if(fifo_empty && ~ctrl_reqbuf_block) begin
            wr_flush_reg <= 1'b0;
        end else begin
            wr_flush_reg <= wr_flush_reg;
        end
    end

    assign l1_l2_flush = (fifo_empty && ~ctrl_reqbuf_block) ? wr_flush_reg : 1'b0 ;

endmodule