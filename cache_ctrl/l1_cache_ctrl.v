`include "l1cache_define.vh"
`include "l2cache_define.vh"

module l1_cache_ctrl (
  input clk,
  input rst_n,
  
  input write_policy, 
  
  output reg                            l1_mpu_rd_valid      ,
  output reg [`DATA_WIDTH-1:0]          l1_mpu_rd_data       ,
  input                                 reqbuf_ctrl_valid    ,
  input  [`PACKET_WIDTH:0]              reqbuf_ctrl_packets  , 
  output                                ctrl_reqbuf_block    , 
  
  output wire [`WAY_NUM-1:0]            ctrl_dsram_rd_en     ,
  output wire [`SETADDR_WIDTH-1:0]      ctrl_dsram_rd_addr   ,
  output reg                            ctrl_dsram_wr_flag   , 
  output reg  [`WAY_NUM-1:0]            ctrl_dsram_wr_en     ,
  output reg  [`SETADDR_WIDTH-1:0]      ctrl_dsram_wr_addr   ,
  output reg  [`MASK_WIDTH-1:0]         ctrl_dsram_wr_mask   ,
  output reg  [`L1CACHELINE_SIZE-1:0]   ctrl_dsram_wr_data   ,
  input  [`L1CACHELINE_SIZE-1:0]        dsram_ctrl_rd_data   , 
  
  output wire                           ctrl_tsram_rd_en     ,
  output wire [`SETADDR_WIDTH-1:0]      ctrl_tsram_rd_addr   ,
  output reg  [`WAY_NUM-1:0]            ctrl_tsram_wr_en     ,
  output reg  [`SETADDR_WIDTH-1:0]      ctrl_tsram_wr_addr   ,
  output reg  [`TAG_WIDTH-1:0]          ctrl_tsram_wr_data   ,
  input  [(`TAG_SRAM_WIDTH<<2)-1:0]     tsram_ctrl_rd_data   ,
  
  output wire                           ctrl_vd_rd_en        ,
  output wire [`SETADDR_WIDTH-1:0]      ctrl_vd_rd_addr      ,
  input  [22:0]                         vd_ctrl_rd_data      , // 【修改】扩宽到23位
  output reg                            ctrl_vd_wr_en        , // 【修改】合并为1位使能
  output reg  [`SETADDR_WIDTH-1:0]      ctrl_vd_wr_addr      ,
  output reg  [22:0]                    ctrl_vd_wr_data      , // 【修改】扩宽到23位
  
  output reg                            ctrl_replace_miss    ,
  output wire [4:0]                     global_rd            , // 【新增】抛给替换算法的RD
  output reg  [`SETADDR_WIDTH-1:0]      ctrl_replace_set     ,
  output reg  [19:0]                    ctrl_replace_vd      , // 【修改】抛出4组Way的信息
  input  [`WAY_NUM-1:0]                 replace_ctrl_selway  ,  
  
  output reg                            ctrl_wb_wr_en        ,
  output reg  [`ADDR_WIDTH-1:0]         ctrl_wb_addr         ,
  output reg  [`L1CACHELINE_SIZE-1:0]   ctrl_wb_data         ,
  output reg                            ctrl_wb_is_evict     ,
  input                                 wb_ctrl_wr_rdy       ,
  
  output reg                            ctrl_mb_vld          ,
  output reg[`ID_WIDTH+`ADDR_WIDTH-1:0] ctrl_mb_packets      ,
  input                                 mb_ctrl_ready        ,
  input                                 mb_ctrl_rd_vld       ,
  input  [`L1CACHELINE_SIZE-1:0]        mb_ctrl_rd_data      ,
  input  [`ADDR_WIDTH-1:0]              mb_ctrl_rd_addr      
);

    wire                       req_type  = reqbuf_ctrl_valid ? reqbuf_ctrl_packets[`ADDR_WIDTH+`DATA_WIDTH+`ID_WIDTH+`MASK_WIDTH+2] : 0; 
    wire [`MASK_WIDTH-1:0]     req_be    = reqbuf_ctrl_valid ? reqbuf_ctrl_packets[`ADDR_WIDTH+`DATA_WIDTH+`ID_WIDTH +: `MASK_WIDTH] : 0;
    wire [`ID_WIDTH-1:0]       req_id    = reqbuf_ctrl_valid ? reqbuf_ctrl_packets[`ADDR_WIDTH+`DATA_WIDTH +: `ID_WIDTH] : 0;
    wire [`DATA_WIDTH-1:0]     req_data  = reqbuf_ctrl_valid ? reqbuf_ctrl_packets[`ADDR_WIDTH +: `DATA_WIDTH] : 0;
    wire [`ADDR_WIDTH-1:0]     req_addr  = reqbuf_ctrl_valid ? reqbuf_ctrl_packets[0 +: `ADDR_WIDTH] : 0;

    wire [`TAG_WIDTH-1:0]      req_tag    = req_addr[`ADDR_WIDTH-1 -: `TAG_WIDTH];
    wire [`SETADDR_WIDTH-1:0]  req_set    = req_addr[`OFFSET_WIDTH +: `SETADDR_WIDTH];
    wire [`OFFSET_WIDTH-3:0]   req_offset = req_addr[`OFFSET_WIDTH-1:2];

    assign ctrl_tsram_rd_en   = reqbuf_ctrl_valid;
    assign ctrl_tsram_rd_addr = req_set;
    assign ctrl_vd_rd_en      = reqbuf_ctrl_valid;
    assign ctrl_vd_rd_addr    = req_set;

    reg                          hit_valid;
    reg                          rw_type_ff1;
    reg [`MASK_WIDTH-1:0]        be_ff1;
    reg [`ID_WIDTH-1:0]          id_ff1;
    reg [`DATA_WIDTH-1:0]        wr_data_ff1;
    reg [`TAG_WIDTH-1:0]         tag_ff1;
    reg [`SETADDR_WIDTH-1:0]     set_ff1;
    reg [`OFFSET_WIDTH-3:0]      offset_ff1;
    
    wire pipe_stall;
    wire refill_stall; 
    
    reg [(`TAG_SRAM_WIDTH<<2)-1:0] tsram_rdata_latched;
    reg [22:0]                     vd_rdata_latched; // 【修改】
    reg                            rdata_latched_flag;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            hit_valid   <= 1'b0;
            rw_type_ff1 <= 1'b0; be_ff1 <= 0; id_ff1 <= 0; wr_data_ff1 <= 0;
            tag_ff1 <= 0; set_ff1 <= 0; offset_ff1 <= 0;
            rdata_latched_flag  <= 1'b0;
            tsram_rdata_latched <= {(`TAG_SRAM_WIDTH<<2){1'b0}};
            vd_rdata_latched    <= 23'd0;
        end else begin
            if (mb_ctrl_rd_vld) begin
                hit_valid <= 1'b0;
                rdata_latched_flag <= 1'b0;
            end else if (pipe_stall) begin
                hit_valid <= hit_valid;
                if (!rdata_latched_flag && !refill_stall) begin 
                    tsram_rdata_latched <= tsram_ctrl_rd_data;
                    vd_rdata_latched    <= vd_ctrl_rd_data;
                    rdata_latched_flag  <= 1'b1;
                end
            end else begin
                hit_valid   <= reqbuf_ctrl_valid;
                rw_type_ff1 <= req_type; be_ff1 <= req_be; id_ff1 <= req_id;
                wr_data_ff1 <= req_data; tag_ff1 <= req_tag; set_ff1 <= req_set;
                offset_ff1  <= req_offset;
                rdata_latched_flag <= 1'b0; 
            end
        end
    end

    wire [(`TAG_SRAM_WIDTH<<2)-1:0] cur_tsram_rdata = rdata_latched_flag ? tsram_rdata_latched : tsram_ctrl_rd_data;
    wire [22:0]                     cur_vd_rdata    = rdata_latched_flag ? vd_rdata_latched    : vd_ctrl_rd_data;

    reg [`WAY_NUM-1:0] req_hitway;
    integer i;
    always @(*) begin
        req_hitway = 0;
        if (hit_valid) begin
            for (i = 0; i < `WAY_NUM; i = i + 1) begin
                // 【修改】Valid 位处于每个 Way (5 bits) 的第 4 位偏移处：i*5 + 4
                if (cur_vd_rdata[i*5 + 4] && (tag_ff1 == cur_tsram_rdata[i*(`TAG_SRAM_WIDTH) +: `TAG_WIDTH])) begin
                    req_hitway[i] = 1'b1;
                end
            end
        end
    end

    wire rdreq_hit  = hit_valid && !rw_type_ff1 && (|req_hitway);
    wire wrreq_hit  = hit_valid &&  rw_type_ff1 && (|req_hitway);
    
    wire is_miss    = hit_valid && !(|req_hitway) && (write_policy == 1'b1 || !rw_type_ff1);
    wire is_write   = hit_valid && rw_type_ff1;

    // =======================================================================
    // RLR 全局 RD 维护机制 (核心数据通路)
    // =======================================================================
    reg [4:0] hit_counter;
    reg [7:0] age_accum;
    reg [4:0] global_rd_reg;
    assign global_rd = global_rd_reg;
    
    // 只有非阻塞周期的命中才会被采纳进入计数
    wire hit_fire = (rdreq_hit || wrreq_hit) && !pipe_stall;
    
    // 提取命中 Way 的当前 Age 进行累加
    wire [1:0] hit_way_age = req_hitway[0] ? cur_vd_rdata[0*5 + 1 : 0*5] :
                             req_hitway[1] ? cur_vd_rdata[1*5 + 1 : 1*5] :
                             req_hitway[2] ? cur_vd_rdata[2*5 + 1 : 2*5] :
                             req_hitway[3] ? cur_vd_rdata[3*5 + 1 : 3*5] : 2'b00;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            hit_counter   <= 0;
            age_accum     <= 0;
            global_rd_reg <= 5'd2; // 给一个小的初始重用距离
        end else if (hit_fire) begin
            if (hit_counter == 5'd31) begin
                hit_counter   <= 0;
                // 右移 4 位等同于先求平均(>>5)再翻倍(<<1)，完美符合论文硬件设计
                global_rd_reg <= (age_accum + hit_way_age) >> 4; 
                age_accum     <= 0;
            end else begin
                hit_counter   <= hit_counter + 1;
                age_accum     <= age_accum + hit_way_age;
            end
        end
    end

    // =======================================================================
    // 脏块替换 (Eviction) 检测
    // =======================================================================
    reg victim_valid;
    reg victim_dirty;
    reg [`TAG_WIDTH-1:0] victim_tag;
    integer v;
    always @(*) begin
        victim_valid = 1'b0;
        victim_dirty = 1'b0;
        victim_tag   = 0;
        for (v = 0; v < `WAY_NUM; v = v + 1) begin
            if (replace_ctrl_selway[v]) begin
                // 【修改】映射关系
                victim_valid = cur_vd_rdata[v*5 + 4]; 
                victim_dirty = cur_vd_rdata[v*5 + 3];     
                victim_tag   = cur_tsram_rdata[v*`TAG_SRAM_WIDTH +: `TAG_WIDTH];
            end
        end
    end

    reg evict_done_reg; 
    wire need_evict = is_miss && (write_policy == 1'b1) && victim_valid && victim_dirty && !evict_done_reg;

    localparam EVICT_IDLE  = 2'b00;
    localparam EVICT_READ  = 2'b01;
    localparam EVICT_WRITE = 2'b10;
    reg [1:0] evict_state;
    reg [`L1CACHELINE_SIZE-1:0] evict_data_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            evict_state    <= EVICT_IDLE;
            evict_done_reg <= 1'b0;
        end else begin
            if (mb_ctrl_rd_vld) begin
                evict_done_reg <= 1'b0;
            end else begin
                case (evict_state)
                    EVICT_IDLE: begin
                        if (need_evict && !miss_block_reg) 
                            evict_state <= EVICT_READ;
                    end
                    EVICT_READ: begin
                        evict_data_reg <= dsram_ctrl_rd_data; 
                        evict_state <= EVICT_WRITE;
                    end
                    EVICT_WRITE: begin
                        if (wb_ctrl_wr_rdy) begin
                            evict_done_reg <= 1'b1;
                            evict_state <= EVICT_IDLE;
                        end
                    end
                endcase
            end
        end
    end

    // =======================================================================

    reg miss_block_reg;
    reg wb_sent_reg;    
    
    reg [1:0] refill_stall_reg; 
    assign refill_stall = refill_stall_reg[0] | refill_stall_reg[1]; 
    
    wire wt_wb_req_fire    = is_write && (write_policy == 1'b0) && !wb_sent_reg && wb_ctrl_wr_rdy;
    wire evict_wb_req_fire = (evict_state == EVICT_WRITE) && wb_ctrl_wr_rdy;
    wire wb_stall = is_write && (write_policy == 1'b0) && !wb_sent_reg && !wb_ctrl_wr_rdy;
    
    wire mb_req_fire = is_miss && !miss_block_reg && mb_ctrl_ready && !need_evict && (evict_state == EVICT_IDLE);
    wire mb_stall = is_miss && !miss_block_reg && (!mb_ctrl_ready || need_evict || evict_state != EVICT_IDLE);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            miss_block_reg <= 1'b0;
            wb_sent_reg    <= 1'b0;
            refill_stall_reg <= 2'b00;
        end else begin
            refill_stall_reg <= {refill_stall_reg[0], mb_ctrl_rd_vld};
            
            if (mb_req_fire) miss_block_reg <= 1'b1;
            else if (mb_ctrl_rd_vld) miss_block_reg <= 1'b0; 

            if (!pipe_stall) wb_sent_reg <= 1'b0;
            else if (wt_wb_req_fire) wb_sent_reg <= 1'b1; 
        end
    end

    assign pipe_stall = wb_stall | mb_stall | miss_block_reg | is_miss | refill_stall;
    assign ctrl_reqbuf_block = pipe_stall;

    reg [`L1CACHELINE_SIZE-1:0] merged_refill_data;
    integer b;
    always @(*) begin
        merged_refill_data = mb_ctrl_rd_data;
        if (rw_type_ff1) begin 
            for (b = 0; b < `MASK_WIDTH; b = b + 1) begin
                if (be_ff1[b]) begin
                    merged_refill_data[(offset_ff1 * 32) + (b * 8) +: 8] = wr_data_ff1[b * 8 +: 8];
                end
            end
        end
    end

    assign ctrl_dsram_rd_en   = (evict_state == EVICT_IDLE && need_evict && !miss_block_reg) ? replace_ctrl_selway :
                                (rdreq_hit && !pipe_stall) ? req_hitway : 0;
    assign ctrl_dsram_rd_addr = set_ff1;

    always @(*) begin
        ctrl_dsram_wr_flag = 1'b0;
        ctrl_dsram_wr_en   = 0;
        ctrl_dsram_wr_addr = 0;
        ctrl_dsram_wr_mask = 0;
        ctrl_dsram_wr_data = 0;
        if (mb_ctrl_rd_vld) begin
            ctrl_dsram_wr_flag = 1'b1;
            ctrl_dsram_wr_en   = replace_ctrl_selway;
            ctrl_dsram_wr_addr = set_ff1;
            ctrl_dsram_wr_mask = {`MASK_WIDTH{1'b1}};
            ctrl_dsram_wr_data = merged_refill_data;
        end else if (wrreq_hit && !pipe_stall) begin
            ctrl_dsram_wr_flag = 1'b0;
            ctrl_dsram_wr_en   = req_hitway;
            ctrl_dsram_wr_addr = set_ff1;
            ctrl_dsram_wr_mask = be_ff1; 
            ctrl_dsram_wr_data = {(`L1CACHELINE_SIZE/`DATA_WIDTH){wr_data_ff1}};
        end
    end

    // =======================================================================
    // 核心状态调度：VD SRAM 数据打入与 RLR 年龄老化机制
    // =======================================================================
    reg [22:0] next_vd_miss;
    reg [22:0] next_vd_hit;
    integer w;

    // A. 在 L2 数据装配返回时的状态刷新 (Miss Refill)
    always @(*) begin
        next_vd_miss = cur_vd_rdata;
        // 核心：发生Miss，当前Set的Miss计数器自增 (高3位)
        next_vd_miss[22:20] = cur_vd_rdata[22:20] + 3'd1;
        
        for (w = 0; w < `WAY_NUM; w = w + 1) begin
            if (replace_ctrl_selway[w]) begin 
                // 装配新行：Valid=1, Dirty=(按策略), Hit=0, Age=0
                next_vd_miss[w*5 +: 5] = {1'b1, (write_policy == 1'b1) ? rw_type_ff1 : 1'b0, 1'b0, 2'b00};
            end else begin
                // 对其余仍然 Valid 的旧行，如果 Set Miss Counter 即将溢出 (达到8次) 且 Age 未饱和
                if (cur_vd_rdata[w*5 + 4] && (cur_vd_rdata[22:20] == 3'b111) && (cur_vd_rdata[w*5 +: 2] != 2'b11)) begin
                    next_vd_miss[w*5 +: 2] = cur_vd_rdata[w*5 +: 2] + 2'd1; // Age老化 +1
                end
            end
        end
    end

    // B. 在常规缓存命中时的状态刷新 (Hit Update)
    always @(*) begin
        next_vd_hit = cur_vd_rdata;
        for (w = 0; w < `WAY_NUM; w = w + 1) begin
            if (req_hitway[w]) begin
                next_vd_hit[w*5 + 4] = 1'b1; // Valid=1
                next_vd_hit[w*5 + 3] = (write_policy == 1'b1 && rw_type_ff1) ? 1'b1 : cur_vd_rdata[w*5 + 3];
                next_vd_hit[w*5 + 2] = 1'b1; // 核心：只要命中过，无论读写，Hit位强制拉起
                // Age保持不变
            end
        end
    end

    always @(*) begin
        ctrl_tsram_wr_en   = 0;
        ctrl_tsram_wr_addr = 0; 
        ctrl_tsram_wr_data = 0;
        ctrl_vd_wr_en      = 0; 
        ctrl_vd_wr_addr    = 0;
        ctrl_vd_wr_data    = 0;

        if (mb_ctrl_rd_vld) begin
            ctrl_tsram_wr_en   = replace_ctrl_selway;
            ctrl_tsram_wr_addr = set_ff1;
            ctrl_tsram_wr_data = tag_ff1;
            // 处理 Miss 填充写入
            ctrl_vd_wr_en   = 1'b1; 
            ctrl_vd_wr_addr = set_ff1;
            ctrl_vd_wr_data = next_vd_miss;
        end else if (hit_fire) begin 
            // 处理命中的状态烙印
            ctrl_vd_wr_en   = 1'b1;
            ctrl_vd_wr_addr = set_ff1;
            ctrl_vd_wr_data = next_vd_hit;
        end
    end

    // =======================================================================
    // CPU Response 等后级逻辑
    // =======================================================================
    reg rdreq_hit_ff2;
    reg is_write_ff2;
    reg [`OFFSET_WIDTH-3:0] offset_ff2;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rdreq_hit_ff2 <= 1'b0;
            is_write_ff2  <= 1'b0;
            offset_ff2    <= 0;
        end else if (!pipe_stall) begin
            rdreq_hit_ff2 <= rdreq_hit;
            is_write_ff2  <= is_write;
            offset_ff2    <= offset_ff1;
        end else begin
            rdreq_hit_ff2 <= 1'b0;
            is_write_ff2  <= 1'b0;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            l1_mpu_rd_valid <= 1'b0;
            l1_mpu_rd_data  <= 0;
        end else begin
            l1_mpu_rd_valid <= 1'b0;
            if (rdreq_hit_ff2 || is_write_ff2) begin
                l1_mpu_rd_valid <= 1'b1;
                l1_mpu_rd_data  <= dsram_ctrl_rd_data[offset_ff2 * `DATA_WIDTH +: `DATA_WIDTH];
            end 
            else if (mb_ctrl_rd_vld) begin
                l1_mpu_rd_valid <= 1'b1;
                l1_mpu_rd_data  <= mb_ctrl_rd_data[offset_ff1 * `DATA_WIDTH +: `DATA_WIDTH];
            end
        end
    end

    // 抛出低 20 位纯数据给替换算法壳子
    always @(*) begin
        if (is_miss) begin
            ctrl_replace_miss = 1'b1;
            ctrl_replace_set  = set_ff1;     
            ctrl_replace_vd   = cur_vd_rdata[19:0]; 
        end else begin
            ctrl_replace_miss = 1'b0;
            ctrl_replace_set  = 0;
            ctrl_replace_vd   = 0;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ctrl_mb_vld     <= 0;
            ctrl_mb_packets <= 0;
        end else if (mb_req_fire) begin
            ctrl_mb_vld     <= 1'b1;
            ctrl_mb_packets <= {id_ff1, tag_ff1, set_ff1, offset_ff1, 2'b00};
        end else begin
            ctrl_mb_vld     <= 0;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ctrl_wb_wr_en    <= 0;
            ctrl_wb_addr     <= 0; 
            ctrl_wb_data     <= 0;
            ctrl_wb_is_evict <= 0;
        end else if (wt_wb_req_fire) begin
            ctrl_wb_wr_en    <= 1'b1;
            ctrl_wb_addr     <= {tag_ff1, set_ff1, offset_ff1, 2'b00};
            ctrl_wb_data     <= { {(`L1CACHELINE_SIZE-`DATA_WIDTH){1'b0}}, wr_data_ff1 }; 
            ctrl_wb_is_evict <= 1'b0;
        end else if (evict_wb_req_fire) begin
            ctrl_wb_wr_en    <= 1'b1;
            ctrl_wb_addr     <= {victim_tag, set_ff1, {`OFFSET_WIDTH{1'b0}}}; 
            ctrl_wb_data     <= evict_data_reg; 
            ctrl_wb_is_evict <= 1'b1;
        end else begin
            ctrl_wb_wr_en    <= 0;
        end
    end

endmodule