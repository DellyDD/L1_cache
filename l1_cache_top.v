`timescale 1ns / 1ps
`include "l1cache_define.vh"

module l1_cache_top (
    input  wire                        clk,
    input  wire                        rst_n,
    input  wire                        write_policy,

    // ===========================================================
    // 1. CPU OBI Interface
    // ===========================================================
    input  wire                        data_req_o,
    input  wire                        data_we_o,
    input  wire [3:0]                  data_be_o,
    input  wire [`ADDR_WIDTH-1:0]      data_addr_o,
    input  wire [`DATA_WIDTH-1:0]      data_wdata_o,
    
    output wire                        data_gnt_i,
    output wire                        data_rvalid_i,
    output wire [`DATA_WIDTH-1:0]      data_rdata_i,

    // ===========================================================
    // 2. L2 Cache / Memory Interface
    // ===========================================================
    input  wire                        l2_l1_wr_rdy,
    output wire                        l1_l2_wr_en,
    output wire                        l1_l2_is_evict, // 【新增】告诉L2这是整行替换
    output wire [`ADDR_WIDTH-1:0]      l1_l2_wr_addr,
    output wire [`L1CACHELINE_SIZE-1:0] l1_l2_wr_data, // 【修改】拓宽到整行

    input  wire                        l2_l1_rd_rdy,
    output wire                        l1_l2_rd_en,
    output wire [`ADDR_WIDTH-1:0]      l1_l2_rd_addr,
    
    input  wire                        l2_l1_rd_vld,
    input  wire [`CACHELINE_SIZE-1:0]  l2_l1_rd_data
);

    // ===========================================================
    // 内部连线信号声明
    // ===========================================================
    wire mpu_l1_wr_en, reqbuf_mpu_wr_ready;
    wire [`ADDR_WIDTH-1:0] mpu_l1_wr_addr;
    wire [`DATA_WIDTH-1:0] mpu_l1_wr_data;
    wire [`BE_WIDTH-1:0]   mpu_l1_wr_be;
    
    wire mpu_l1_rd_en, reqbuf_mpu_rd_ready;
    wire [`ADDR_WIDTH-1:0] mpu_l1_rd_addr;
    wire [`ID_WIDTH-1:0]   mpu_l1_rd_id;

    wire reqbuf_ctrl_valid, ctrl_reqbuf_block;
    wire [`PACKET_WIDTH:0] reqbuf_ctrl_packets;
    
    wire split_rd_valid, split_wr_valid;
    wire split_rd_ready, split_wr_ready;
    wire [`ID_WIDTH+`ADDR_WIDTH-1:0] split_rd_pkt;
    wire [`DATA_WIDTH+`BE_WIDTH+`ID_WIDTH+`ADDR_WIDTH-1:0] split_wr_pkt;
    
    wire [`BANK_NUMS-1:0] cb_bank_rd_block; 
    wire [`BANK_NUMS-1:0] cb_bank_wr_block; 
    wire [`BANK_NUMS-1:0] cb_bank_rd_valid;
    wire [`BANK_NUMS-1:0] cb_bank_wr_valid;
    wire [`BANK_NUMS*(`ID_WIDTH+`ADDR_WIDTH)-1:0] cb_bank_rd_pkts;
    wire [`BANK_NUMS*(`DATA_WIDTH+`BE_WIDTH+`ID_WIDTH+`ADDR_WIDTH)-1:0] cb_bank_wr_pkts;

    wire [`BANK_NUMS-1:0] bank_cpu_rd_valid;
    wire [`BANK_NUMS*`DATA_WIDTH-1:0] bank_cpu_rd_data_flat;
    
    wire [`BANK_NUMS-1:0] wb_wr_en, wb_full, wb_empty, wb_is_evict; // 【新增】wb_is_evict
    wire [`BANK_NUMS*`L1CACHELINE_SIZE-1:0] wb_data_flat; // 【修改】拓宽
    wire [`BANK_NUMS*`ADDR_WIDTH-1:0] wb_addr_flat;
    wire [`BANK_NUMS-1:0] mb_wr_en, mb_full, mb_rd_vld;
    wire [`BANK_NUMS*`MB_DIN_WIDTH-1:0] mb_packets_flat;
    wire [`BANK_NUMS*`MB_DOUT_WIDTH-1:0] mb_out_pkts_flat;
    wire [`BANK_NUMS*`CACHELINE_SIZE-1:0] mb_rd_data_flat;

    // ===========================================================
    // 1. OBI Adapter 
    // ===========================================================
    obi_to_reqbuf_adapter u_wrapper (
        .clk                 (clk),
        .rst_n               (rst_n),
        .data_req_o          (data_req_o),
        .data_we_o           (data_we_o),
        .data_be_o           (data_be_o),
        .data_addr_o         (data_addr_o),
        .data_wdata_o        (data_wdata_o),
        .data_gnt_i          (data_gnt_i),
        .mpu_l1_wr_en        (mpu_l1_wr_en),
        .mpu_l1_wr_addr      (mpu_l1_wr_addr),
        .mpu_l1_wr_data      (mpu_l1_wr_data),
        .mpu_l1_wr_be        (mpu_l1_wr_be),
        .reqbuf_mpu_wr_ready (reqbuf_mpu_wr_ready),
        .mpu_l1_rd_en        (mpu_l1_rd_en),
        .mpu_l1_rd_addr      (mpu_l1_rd_addr),
        .mpu_l1_rd_id        (mpu_l1_rd_id),
        .reqbuf_mpu_rd_ready (reqbuf_mpu_rd_ready)
    );

    // ===========================================================
    // 2. Request Buffer
    // ===========================================================
    req_buf u_req_buf (
        .clk                 (clk),
        .rst_n               (rst_n),
        .mpu_l1_flush        (1'b0), 
        .mpu_l1_wr_en        (mpu_l1_wr_en),
        .mpu_l1_wr_addr      (mpu_l1_wr_addr),
        .mpu_l1_wr_data      (mpu_l1_wr_data),
        .mpu_l1_wr_be        (mpu_l1_wr_be),
        .reqbuf_mpu_wr_ready (reqbuf_mpu_wr_ready),
        .mpu_l1_rd_en        (mpu_l1_rd_en),
        .mpu_l1_rd_id        (mpu_l1_rd_id),
        .mpu_l1_rd_addr      (mpu_l1_rd_addr),
        .reqbuf_mpu_rd_ready (reqbuf_mpu_rd_ready),
        .reqbuf_ctrl_valid   (reqbuf_ctrl_valid),
        .reqbuf_ctrl_packets (reqbuf_ctrl_packets),
        .ctrl_reqbuf_block   (ctrl_reqbuf_block),
        .l1_l2_flush         ()
    );

    // ===========================================================
    // 3. Request Splitter
    // ===========================================================
    req_split u_split (
        .req_valid  (reqbuf_ctrl_valid),
        .req_packet (reqbuf_ctrl_packets),
        .req_block  (ctrl_reqbuf_block), 
        .rd_valid   (split_rd_valid),
        .rd_packet  (split_rd_pkt),
        .rd_ready   (split_rd_ready),
        .wr_valid   (split_wr_valid),
        .wr_packet  (split_wr_pkt),
        .wr_ready   (split_wr_ready)
    );

    // ===========================================================
    // 4. Crossbar (1x4)
    // ===========================================================
    crossbar #(
        .CHANNEL_NUM(1),  
        .BANK_NUM(4)
    ) u_crossbar (
        .clk                 (clk),
        .rst_n               (rst_n),
        .ch_req_packets      (split_rd_pkt),
        .ch_write_packets    (split_wr_pkt),
        .ch_req_valid        (split_rd_valid),
        .ch_write_valid      (split_wr_valid),
        .ch_req_ready        (split_rd_ready),
        .ch_write_ready      (split_wr_ready),
        .bank_rd_block       (cb_bank_rd_block),
        .bank_wr_block       (cb_bank_wr_block),
        .bank_out_packets    (cb_bank_rd_pkts),
        .bank_out_write_packets(cb_bank_wr_pkts),
        .bank_out_valid      (cb_bank_rd_valid),
        .bank_out_write_valid(cb_bank_wr_valid)
    );

    // ===========================================================
    // 5. Generate 4 Banks
    // ===========================================================
    localparam RD_W  = `ID_WIDTH + `ADDR_WIDTH;
    localparam WR_W  = `DATA_WIDTH + `BE_WIDTH + `ID_WIDTH + `ADDR_WIDTH;
    
    genvar i;
    generate
        for (i = 0; i < `BANK_NUMS; i = i + 1) begin : BANK
            wire arb_valid, arb_write, bank_rd_blk, bank_wr_blk;
            wire [`ARB_PACKET_WIDTH-1:0] arb_pkt;
            wire [`ADDR_WIDTH-1:0] b_addr; 
            wire [`ID_WIDTH-1:0]   b_id;   
            wire [`BE_WIDTH-1:0]   b_be;   
            wire [`DATA_WIDTH-1:0] b_data;
            wire [2:0]             b_type; 
            wire [`PACKET_WIDTH:0] ctrl_in_pkt;
            wire pipe_stall;
            wire [`DATA_WIDTH-1:0] cur_bank_rd_data;
            wire [`L1CACHELINE_SIZE-1:0] cur_wb_data;
            wire                         cur_wb_is_evict;
            wire [`ADDR_WIDTH-1:0] cur_wb_addr;
            wire [`MB_DIN_WIDTH-1:0] cur_mb_packet;
            wire [`MB_DOUT_WIDTH-1:0] cur_mb_out_pkt;
            wire [`CACHELINE_SIZE-1:0] cur_mb_rd_data;
            wire [`WAY_NUM-1:0]           dsram_rd_en, dsram_wr_en, tsram_wr_en;
            wire                          dsram_wr_flag, tsram_rd_en, vd_rd_en, vd_wr_en;
            wire [`SETADDR_WIDTH-1:0]     dsram_rd_addr, dsram_wr_addr, tsram_rd_addr, tsram_wr_addr, vd_rd_addr, vd_wr_addr;
            wire [`MASK_WIDTH-1:0]        dsram_wr_mask;
            wire [`L1CACHELINE_SIZE-1:0]  dsram_wr_data, dsram_rd_data;
            wire [`TAG_WIDTH-1:0]         tsram_wr_data;
            wire [(`TAG_SRAM_WIDTH<<2)-1:0] tsram_rd_data;
            
            // 【修改】拓宽VD SRAM数据线宽，适配 RLR
            wire [22:0]                   vd_wr_data, vd_rd_data;
            wire                          rep_miss;
            
            // 【修改】去除了无用的 rep_hit，修改 rep_vd 为 20-bit
            wire [19:0]                   rep_vd;
            wire [`WAY_NUM-1:0]           rep_selway;
            wire [`SETADDR_WIDTH-1:0]     rep_set;
            wire [4:0]                    cur_global_rd; // 【新增】连接Controller和RLR Replace的全局RD
            
            wr_rd_arbiter u_arbiter (
                .clk                         (clk),
                .rst_n                       (rst_n),
                .pipe_stall                  (pipe_stall),
                .cb_ctrl_rdreq_valid         (cb_bank_rd_valid[i]),
                .cb_ctrl_rdreq_packets       (cb_bank_rd_pkts[i*RD_W +: RD_W]),
                .ctrl_cb4x4_rdreq_block      (bank_rd_blk),
                .wrreqbuf_ctrl_wrreq_valid   (cb_bank_wr_valid[i]),
                .wrreqbuf_ctrl_wrreq_packets (cb_bank_wr_pkts[i*WR_W +: WR_W]),
                .ctrl_wrreqbuf_wrreq_block   (bank_wr_blk),
                .arb_req_valid               (arb_valid),
                .arb_req_write               (arb_write),
                .arb_req_packet              (arb_pkt)
            );

            assign cb_bank_rd_block[i] = bank_rd_blk;
            assign cb_bank_wr_block[i] = bank_wr_blk;

            assign b_addr = arb_pkt[0 +: `ADDR_WIDTH];
            assign b_id   = arb_pkt[`ADDR_WIDTH +: `ID_WIDTH];
            assign b_be   = arb_pkt[`ADDR_WIDTH+`ID_WIDTH +: `BE_WIDTH];
            assign b_data = arb_pkt[`ADDR_WIDTH+`ID_WIDTH+`BE_WIDTH +: `DATA_WIDTH];
            assign b_type = arb_write ? 3'b100 : 3'b000;
            assign ctrl_in_pkt = {b_type, b_be, b_id, b_data, b_addr};

            assign bank_cpu_rd_data_flat[i*`DATA_WIDTH +: `DATA_WIDTH] = cur_bank_rd_data;
            assign wb_data_flat[i*`L1CACHELINE_SIZE +: `L1CACHELINE_SIZE] = cur_wb_data;
            assign wb_is_evict[i] = cur_wb_is_evict; // 【新增】映射
            assign wb_addr_flat[i*`ADDR_WIDTH +: `ADDR_WIDTH]          = cur_wb_addr;
            assign mb_packets_flat[i*`MB_DIN_WIDTH +: `MB_DIN_WIDTH]   = cur_mb_packet;
            assign cur_mb_out_pkt = mb_out_pkts_flat[i*`MB_DOUT_WIDTH +: `MB_DOUT_WIDTH];
            assign cur_mb_rd_data = l2_l1_rd_data;

            l1_cache_ctrl u_cache_ctrl (
                .clk                 (clk), .rst_n (rst_n),
                .write_policy        (write_policy),

                .l1_mpu_rd_valid     (bank_cpu_rd_valid[i]),
                .l1_mpu_rd_data      (cur_bank_rd_data),
                .reqbuf_ctrl_valid   (arb_valid),
                .reqbuf_ctrl_packets (ctrl_in_pkt),
                .ctrl_reqbuf_block   (pipe_stall), 
                
                .ctrl_dsram_rd_en    (dsram_rd_en),   .ctrl_dsram_rd_addr  (dsram_rd_addr),
                .ctrl_dsram_wr_flag  (dsram_wr_flag), 
                .ctrl_dsram_wr_en    (dsram_wr_en),   .ctrl_dsram_wr_addr  (dsram_wr_addr), 
                .ctrl_dsram_wr_mask  (dsram_wr_mask), .ctrl_dsram_wr_data  (dsram_wr_data), 
                .dsram_ctrl_rd_data  (dsram_rd_data),
              
                .ctrl_tsram_rd_en    (tsram_rd_en),   .ctrl_tsram_rd_addr  (tsram_rd_addr),
                .ctrl_tsram_wr_en    (tsram_wr_en),   .ctrl_tsram_wr_addr  (tsram_wr_addr),
                .ctrl_tsram_wr_data  (tsram_wr_data), .tsram_ctrl_rd_data  (tsram_rd_data),
                
                .ctrl_vd_rd_en       (vd_rd_en),      .ctrl_vd_rd_addr     (vd_rd_addr),
                .ctrl_vd_wr_en       (vd_wr_en),      .ctrl_vd_wr_addr     (vd_wr_addr),
                .ctrl_vd_wr_data     (vd_wr_data),    .vd_ctrl_rd_data     (vd_rd_data),
             
                .ctrl_replace_miss   (rep_miss),      
                .global_rd           (cur_global_rd),  // 【新增】输出全局 RD 给替换模块
                .ctrl_replace_set    (rep_set),        
                .ctrl_replace_vd     (rep_vd),         
                .replace_ctrl_selway (rep_selway),
                // 【已删除】原有的 ctrl_replace_hit 端口
                
                .ctrl_wb_wr_en       (wb_wr_en[i]),   .ctrl_wb_addr        (cur_wb_addr),
                .ctrl_wb_data        (cur_wb_data),   .wb_ctrl_wr_rdy      (~wb_full[i]),
                .ctrl_wb_is_evict    (cur_wb_is_evict),
                
                .ctrl_mb_vld         (mb_wr_en[i]),   .ctrl_mb_packets     (cur_mb_packet),
                .mb_ctrl_ready       (~mb_full[i]),   .mb_ctrl_rd_vld      (mb_rd_vld[i]),
                .mb_ctrl_rd_data     (cur_mb_rd_data),.mb_ctrl_rd_addr     (cur_mb_out_pkt[`ADDR_WIDTH-1:0])
            );

            l1_data_sram u_data_sram (
                .clk(clk), .rst_n(rst_n),
                .ctrl_dsram_wr_flag (dsram_wr_flag),
                .ctrl_dsram_wr_addr ({dsram_wr_addr, {`OFFSET_WIDTH{1'b0}}}), 
                .ctrl_dsram_rd_addr ({dsram_rd_addr, {`OFFSET_WIDTH{1'b0}}}), 
                .ctrl_dsram_rd_en   (dsram_rd_en),
                .ctrl_dsram_wr_en   (dsram_wr_en),
                .ctrl_dsram_wr_mask (dsram_wr_mask),
                .ctrl_dsram_wr_data (dsram_wr_data),
                .dsram_ctrl_rd_data (dsram_rd_data)
            );

            l1_tag_sram u_tag_sram (
                .clk(clk), .rst_n(rst_n), .clr_en(1'b0),
                .ctrl_tag_rdreq_rd_en   (tsram_rd_en),
                .ctrl_tag_rdreq_rd_addr (tsram_rd_addr),
                .tag_ctrl_rdreq_rd_data (tsram_rd_data),
                .ctrl_tag_wrreq_rd_en   (1'b0), 
                .ctrl_tag_wrreq_rd_addr (0),
                .tag_ctrl_wrreq_rd_data (),
                .ctrl_tag_wr_en         (tsram_wr_en),
                .ctrl_tag_wr_addr       (tsram_wr_addr),
                .ctrl_tag_wr_data       ({1'b1, tsram_wr_data}) 
            );

            l1_vd_sram u_vd_sram (
                .clk(clk), .rst_n(rst_n), .clr_en(1'b0),
                .ctrl_vd_rdreq_rd_en   (vd_rd_en),
                .ctrl_vd_rdreq_rd_addr (vd_rd_addr),
                .vd_ctrl_rdreq_rd_data (vd_rd_data),
                .ctrl_vd_wrreq_rd_en   (1'b0),
                .ctrl_vd_wrreq_rd_addr (0),
                .vd_ctrl_wrreq_rd_data (),
                .ctrl_vd_wr_en         (vd_wr_en), // 【修改】合并为一个 23-bit 写使能 
                .ctrl_vd_wr_addr       (vd_wr_addr),
                .ctrl_vd_wr_data       (vd_wr_data)
            );

            replace_unit u_ru (
                .clk                 (clk), .rst_n (rst_n),
                .ctrl_replace_miss   (rep_miss),
                .global_rd           (cur_global_rd), // 【新增】接上全局 RD 信号
                .ctrl_replace_vd     (rep_vd),
                .replace_ctrl_selway (rep_selway)
                // 【已删除】原有的 ctrl_replace_hit 和 ctrl_replace_set 端口
            );
        end
    endgenerate

    // ===========================================================
    // 6. Output Arbiters 
    // ===========================================================
    l1_mb_rarbiter u_mb_arbiter (
        .clk               (clk), .rst_n (rst_n),
        .ctrl_mb0_wr_en    (mb_wr_en[0]), .ctrl_mb0_packets(mb_packets_flat[0*`MB_DIN_WIDTH +: `MB_DIN_WIDTH]), .ctrl_mb0_block(1'b0),
        .mb0_ctrl_buf_full (mb_full[0]),  .mb0_ctrl_rd_vld (mb_rd_vld[0]),  .mb0_ctrl_rd_data(mb_rd_data_flat[0*`CACHELINE_SIZE +: `CACHELINE_SIZE]), .mb0_ctrl_packets(mb_out_pkts_flat[0*`MB_DOUT_WIDTH +: `MB_DOUT_WIDTH]),
        
        .ctrl_mb1_wr_en    (mb_wr_en[1]), .ctrl_mb1_packets(mb_packets_flat[1*`MB_DIN_WIDTH +: `MB_DIN_WIDTH]), .ctrl_mb1_block(1'b0),
        .mb1_ctrl_buf_full (mb_full[1]),  .mb1_ctrl_rd_vld (mb_rd_vld[1]),  .mb1_ctrl_rd_data(mb_rd_data_flat[1*`CACHELINE_SIZE +: `CACHELINE_SIZE]), .mb1_ctrl_packets(mb_out_pkts_flat[1*`MB_DOUT_WIDTH +: `MB_DOUT_WIDTH]),
        
        .ctrl_mb2_wr_en    (mb_wr_en[2]), .ctrl_mb2_packets(mb_packets_flat[2*`MB_DIN_WIDTH +: `MB_DIN_WIDTH]), .ctrl_mb2_block(1'b0),
        .mb2_ctrl_buf_full (mb_full[2]),  .mb2_ctrl_rd_vld (mb_rd_vld[2]),  .mb2_ctrl_rd_data(mb_rd_data_flat[2*`CACHELINE_SIZE +: `CACHELINE_SIZE]), .mb2_ctrl_packets(mb_out_pkts_flat[2*`MB_DOUT_WIDTH +: `MB_DOUT_WIDTH]),
        
        .ctrl_mb3_wr_en    (mb_wr_en[3]), .ctrl_mb3_packets(mb_packets_flat[3*`MB_DIN_WIDTH +: `MB_DIN_WIDTH]), .ctrl_mb3_block(1'b0),
        .mb3_ctrl_buf_full (mb_full[3]),  .mb3_ctrl_rd_vld (mb_rd_vld[3]),  .mb3_ctrl_rd_data(mb_rd_data_flat[3*`CACHELINE_SIZE +: `CACHELINE_SIZE]), .mb3_ctrl_packets(mb_out_pkts_flat[3*`MB_DOUT_WIDTH +: `MB_DOUT_WIDTH]),
        
        .l2_l1_rd_vld      (l2_l1_rd_vld),
        .l2_l1_rd_data     (l2_l1_rd_data),
        .l2_l1_rd_rdy      (l2_l1_rd_rdy),
        .l1_l2_rd_en       (l1_l2_rd_en),
        .l1_l2_rd_addr     (l1_l2_rd_addr)
    );

    // 【修改】完整展开 Write Buffer Arbiter
    l1_wb_arbiter #(
        .ADDR_WIDTH(`ADDR_WIDTH),
        .DATA_WIDTH(`L1CACHELINE_SIZE) // 传入拓宽后的整行位宽
    ) u_wb_arbiter (
        .clk               (clk),
        .rst_n             (rst_n),
        
        .ctrl_wb0_wr_en    (wb_wr_en[0]), 
        .ctrl_wb0_is_evict (wb_is_evict[0]), 
        .ctrl_wb0_data     (wb_data_flat[0*`L1CACHELINE_SIZE +: `L1CACHELINE_SIZE]), 
        .ctrl_wb0_addr     (wb_addr_flat[0*`ADDR_WIDTH +: `ADDR_WIDTH]),
        .wb0_ctrl_buf_full (wb_full[0]),  
        .wb0_ctrl_buf_empty(wb_empty[0]),
        
        .ctrl_wb1_wr_en    (wb_wr_en[1]), 
        .ctrl_wb1_is_evict (wb_is_evict[1]), 
        .ctrl_wb1_data     (wb_data_flat[1*`L1CACHELINE_SIZE +: `L1CACHELINE_SIZE]), 
        .ctrl_wb1_addr     (wb_addr_flat[1*`ADDR_WIDTH +: `ADDR_WIDTH]),
        .wb1_ctrl_buf_full (wb_full[1]),  
        .wb1_ctrl_buf_empty(wb_empty[1]),
        
        .ctrl_wb2_wr_en    (wb_wr_en[2]), 
        .ctrl_wb2_is_evict (wb_is_evict[2]), 
        .ctrl_wb2_data     (wb_data_flat[2*`L1CACHELINE_SIZE +: `L1CACHELINE_SIZE]), 
        .ctrl_wb2_addr     (wb_addr_flat[2*`ADDR_WIDTH +: `ADDR_WIDTH]),
        .wb2_ctrl_buf_full (wb_full[2]),  
        .wb2_ctrl_buf_empty(wb_empty[2]),
        
        .ctrl_wb3_wr_en    (wb_wr_en[3]), 
        .ctrl_wb3_is_evict (wb_is_evict[3]), 
        .ctrl_wb3_data     (wb_data_flat[3*`L1CACHELINE_SIZE +: `L1CACHELINE_SIZE]), 
        .ctrl_wb3_addr     (wb_addr_flat[3*`ADDR_WIDTH +: `ADDR_WIDTH]),
        .wb3_ctrl_buf_full (wb_full[3]),  
        .wb3_ctrl_buf_empty(wb_empty[3]),
        
        .l2_l1_wr_rdy      (l2_l1_wr_rdy),
        .l1_l2_wr_en       (l1_l2_wr_en),
        .l1_l2_is_evict    (l1_l2_is_evict), // Arbiter 选出的 evict 标志发给 L2
        .l1_l2_wr_addr     (l1_l2_wr_addr),
        .l1_l2_wr_data     (l1_l2_wr_data)
    );

    // ===========================================================
    // 7. CPU Read Response Mux
    // ===========================================================
    assign data_rvalid_i = bank_cpu_rd_valid[0] | bank_cpu_rd_valid[1] | bank_cpu_rd_valid[2] | bank_cpu_rd_valid[3];
    
    assign data_rdata_i  = bank_cpu_rd_valid[0] ? bank_cpu_rd_data_flat[0*`DATA_WIDTH +: `DATA_WIDTH] :
                           bank_cpu_rd_valid[1] ? bank_cpu_rd_data_flat[1*`DATA_WIDTH +: `DATA_WIDTH] :
                           bank_cpu_rd_valid[2] ? bank_cpu_rd_data_flat[2*`DATA_WIDTH +: `DATA_WIDTH] :
                           bank_cpu_rd_valid[3] ? bank_cpu_rd_data_flat[3*`DATA_WIDTH +: `DATA_WIDTH] : {`DATA_WIDTH{1'b0}};

endmodule