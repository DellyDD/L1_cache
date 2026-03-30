module crossbar_write #(
    parameter CHANNEL_NUM       = 1,
    parameter BANK_NUM          = 4,
    parameter FIFO_DEPTH        = 8,
    parameter ID_WIDTH          = 8,
    parameter ADDR_WIDTH        = 32,
    parameter DATA_WIDTH        = 32, // 注意这里通常是 32 (单次写宽度)
    parameter BE_WIDTH          = 4,  // [新增]
    parameter CACHELINE_SIZE    = 512,
    parameter L1CACHE_SIZE      = 65536,
    parameter WAY_NUM           = 4 
)(  
    input           clk,
    input           rst_n,
    
    // 输入包结构: [DATA | BE | ID | ADDR]
    input           [(DATA_WIDTH + BE_WIDTH + ID_WIDTH + ADDR_WIDTH) * CHANNEL_NUM - 1:0] ch_req_packets,
    input           [CHANNEL_NUM - 1:0] ch_req_valid,
    output          [CHANNEL_NUM - 1:0] ch_req_ready,
    
    input           [BANK_NUM - 1:0] bank_block, 
    
    // 输出到 Bank
    output          [(DATA_WIDTH + BE_WIDTH + ID_WIDTH + ADDR_WIDTH) * BANK_NUM - 1:0] bank_out_packets,
    output          [BANK_NUM - 1:0] bank_out_valid 
);

    localparam CTRL_WIDTH     = ID_WIDTH + ADDR_WIDTH; 
    // [修改] 包包含 BE
    localparam PAYLOAD_WIDTH  = DATA_WIDTH + BE_WIDTH; 
    localparam PACKET_WIDTH   = PAYLOAD_WIDTH + CTRL_WIDTH;

    localparam BANK_SEL_WIDTH = $clog2(BANK_NUM);
    localparam OFFSET_WIDTH   = $clog2(CACHELINE_SIZE>>3);
    localparam SET_NUMS       = (L1CACHE_SIZE>>$clog2(BANK_NUM)>>$clog2(WAY_NUM)>>$clog2(CACHELINE_SIZE>>3));
    localparam SETADDR_WIDTH  = $clog2(SET_NUMS);

    // ==================== 内部信号 ====================
    wire                     fifo_wr    [CHANNEL_NUM * BANK_NUM - 1:0];
    wire                     fifo_rd    [CHANNEL_NUM * BANK_NUM - 1:0];
    wire [CTRL_WIDTH - 1:0]  fifo_din   [CHANNEL_NUM * BANK_NUM - 1:0];
    wire                     fifo_full  [CHANNEL_NUM * BANK_NUM - 1:0];
    wire                     fifo_empty [CHANNEL_NUM * BANK_NUM - 1:0];
    wire [CTRL_WIDTH - 1:0]  fifo_dout  [CHANNEL_NUM * BANK_NUM - 1:0];
    
    // [修改] Data Buffer 宽度增加 BE
    reg [PAYLOAD_WIDTH - 1:0] data_buffer [CHANNEL_NUM * BANK_NUM - 1:0];

    wire [CHANNEL_NUM - 1:0] bank_req   [BANK_NUM - 1:0];
    wire [CHANNEL_NUM - 1:0] bank_grant [BANK_NUM - 1:0];
    wire [BANK_SEL_WIDTH - 1:0] ch_bank_sel [CHANNEL_NUM - 1:0];

    reg [PACKET_WIDTH - 1:0] bank_out_packets_reg [BANK_NUM - 1:0];
    reg [BANK_NUM - 1:0]     bank_out_valid_reg;

    wire [PACKET_WIDTH - 1:0] ch_req_full   [CHANNEL_NUM - 1:0];
    wire [PAYLOAD_WIDTH - 1:0] ch_data_be   [CHANNEL_NUM - 1:0]; // Data + BE
    wire [CTRL_WIDTH - 1:0]   ch_ctrl       [CHANNEL_NUM - 1:0];

    function integer idx_2d;
        input integer ch;
        input integer bank;
    begin
        idx_2d = ch * BANK_NUM + bank;
    end
    endfunction

    // ==================== 输入解包 ====================
    genvar ch, bank;
    generate
        for(ch = 0; ch < CHANNEL_NUM; ch = ch + 1) begin : input_unpack
            assign ch_req_full[ch] = ch_req_packets[ch*PACKET_WIDTH +: PACKET_WIDTH];
            // 拆分: 高位是 Data+BE，低位是 Ctrl
            assign ch_data_be[ch] = ch_req_full[ch][PACKET_WIDTH - 1 : CTRL_WIDTH];
            assign ch_ctrl[ch]    = ch_req_full[ch][CTRL_WIDTH - 1 : 0];
        end
    endgenerate

    // ==================== 输出打包 ====================
    generate
        for(bank = 0; bank < BANK_NUM; bank = bank + 1) begin : output_pack
            assign bank_out_packets[bank*PACKET_WIDTH +: PACKET_WIDTH] = bank_out_packets_reg[bank];
        end
    endgenerate
    assign bank_out_valid = bank_out_valid_reg;

    // ==================== Bank 选择 ====================
    generate 
        for(ch = 0; ch < CHANNEL_NUM; ch = ch + 1) begin : ch_bank_sel_gen
             if(BANK_NUM > 1)
                // 提取 Tag 的低位
                assign ch_bank_sel[ch] = ch_ctrl[ch][SETADDR_WIDTH + OFFSET_WIDTH +: BANK_SEL_WIDTH];
            else
                assign ch_bank_sel[ch] = 0;
        end
    endgenerate

    // ==================== FIFO 写入控制 ====================
    generate
        for(ch = 0; ch < CHANNEL_NUM; ch = ch + 1) begin : fifo_write_logic
            for(bank = 0; bank < BANK_NUM; bank = bank + 1) begin : bank_logic
                localparam idx = ch * BANK_NUM + bank;
                assign fifo_din[idx] = ch_ctrl[ch];
                assign fifo_wr[idx]  = ch_req_valid[ch] && (ch_bank_sel[ch] == bank) && !fifo_full[idx];
            end
            
            wire target_full;
            wire [BANK_NUM-1:0] current_ch_fifos_full;
            for(bank = 0; bank < BANK_NUM; bank = bank + 1) begin
                assign current_ch_fifos_full[bank] = fifo_full[ch * BANK_NUM + bank];
            end
            if(BANK_NUM > 1)
                assign target_full = current_ch_fifos_full[ch_bank_sel[ch]];
            else
                assign target_full = current_ch_fifos_full[0];
            
            assign ch_req_ready[ch] = !target_full;
        end
    endgenerate

    // ==================== Data+BE 缓存逻辑 ====================
    integer ch_idx, bank_idx, buf_idx;
    integer target_bank;
    integer target_idx;

    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            for(ch_idx = 0; ch_idx < CHANNEL_NUM; ch_idx = ch_idx + 1) begin
                for(bank_idx = 0; bank_idx < BANK_NUM; bank_idx = bank_idx + 1) begin
                    buf_idx = idx_2d(ch_idx, bank_idx);
                    data_buffer[buf_idx] <= {PAYLOAD_WIDTH{1'b0}};
                end
            end
        end else begin
            for(ch_idx = 0; ch_idx < CHANNEL_NUM; ch_idx = ch_idx + 1) begin
                if(ch_req_valid[ch_idx] && ch_req_ready[ch_idx]) begin
                  
                    target_bank = ch_bank_sel[ch_idx];
                    target_idx = idx_2d(ch_idx, target_bank);
                    // 缓存 Data 和 BE
                    data_buffer[target_idx] <= ch_data_be[ch_idx];
                end
            end
        end
    end

    // ==================== FIFO 实例化 ====================
    generate
        for(ch = 0; ch < CHANNEL_NUM; ch = ch + 1) begin : ch_fifo_array
            for(bank = 0; bank < BANK_NUM; bank = bank + 1) begin : bank_fifo_array
                localparam idx = ch * BANK_NUM + bank;
                l1_cache_fifo #(.FIFO_DEPTH(FIFO_DEPTH), .DATA_WIDTH(CTRL_WIDTH)) fifo_inst (
                    .clk(clk), .rst_n(rst_n),
                    .push(fifo_wr[idx]), .pop(fifo_rd[idx]),
                    .data_in(fifo_din[idx]), .full(fifo_full[idx]), .empty(fifo_empty[idx]),
                    .data_out(fifo_dout[idx])
                );
            end
        end
    endgenerate

    // ==================== FIFO 读取 & 仲裁 (与原版相同) ====================
    generate
        for(ch = 0; ch < CHANNEL_NUM; ch = ch + 1) begin : fifo_read_ch
            for(bank = 0; bank < BANK_NUM; bank = bank + 1) begin : fifo_read_bank
                localparam idx = ch * BANK_NUM + bank;
                assign fifo_rd[idx] = !fifo_empty[idx] && bank_grant[bank][ch] && !bank_block[bank];
            end
        end
    endgenerate

    genvar y;
    generate
        for(bank = 0; bank < BANK_NUM; bank = bank + 1) begin: bank_arbiter_logic
            wire [CHANNEL_NUM - 1:0] bank_req_raw;
            for(y = 0; y < CHANNEL_NUM; y = y + 1) begin : req_gen
                localparam idx = y * BANK_NUM + bank;
                assign bank_req_raw[y] = !fifo_empty[idx];
            end
            wire [CHANNEL_NUM - 1:0] bank_unblock_mask;
            assign bank_unblock_mask = {CHANNEL_NUM{!bank_block[bank]}};
            assign bank_req[bank] = bank_req_raw & bank_unblock_mask;
            
            l1_round_robin_arbiter #(.N(CHANNEL_NUM)) arbiter_inst (
                .clk(clk), .rst_n(rst_n), .req(bank_req[bank]), .grant(bank_grant[bank])  
            );
        end
    endgenerate

    // ==================== 输出逻辑 ====================
    integer b, c, out_idx;
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            for(b = 0; b < BANK_NUM; b = b + 1) begin
                bank_out_packets_reg[b] <= {PACKET_WIDTH{1'b0}};
                bank_out_valid_reg[b]   <= 1'b0;
            end
        end else begin
            for(b = 0; b < BANK_NUM; b = b + 1) begin
                bank_out_packets_reg[b] <= {PACKET_WIDTH{1'b0}};
                bank_out_valid_reg[b] <= 1'b0;
                for(c = 0; c < CHANNEL_NUM; c = c + 1) begin
                    out_idx = idx_2d(c, b);
                    if(bank_grant[b][c] && !bank_block[b]) begin
                        // 重组: [DATA | BE | ID | ADDR]
                        bank_out_packets_reg[b] <= {data_buffer[out_idx], fifo_dout[out_idx]};
                        bank_out_valid_reg[b] <= 1'b1; 
                    end
                end
            end
        end
    end
endmodule