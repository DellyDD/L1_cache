module crossbar_read #(
    parameter CHANNEL_NUM       = 1,
    parameter BANK_NUM          = 4,
    parameter FIFO_DEPTH        = 8,
    parameter ID_WIDTH          = 8,
    parameter ADDR_WIDTH        = 32,
    parameter CACHELINE_SIZE    = 512,
    parameter L1CACHE_SIZE      = 65536,
    parameter WAY_NUM           = 4 
)(  
    input           clk,
    input           rst_n,
    
    // ��������
    input           [(ID_WIDTH + ADDR_WIDTH) * CHANNEL_NUM - 1:0] ch_req_packets,
    input           [CHANNEL_NUM - 1:0] ch_req_valid,
    output          [CHANNEL_NUM - 1:0] ch_req_ready,
    
    // Bank�����ź�
    input           [BANK_NUM - 1:0] bank_block, 
    
    // �����Bank
    output          [(ID_WIDTH + ADDR_WIDTH) * BANK_NUM - 1:0] bank_out_packets,
    output          [BANK_NUM - 1:0] bank_out_valid 
); 
    
localparam DIN_WIDTH = ID_WIDTH + ADDR_WIDTH;
localparam DOUT_WIDTH = DIN_WIDTH;
localparam BANK_SEL_WIDTH = $clog2(BANK_NUM);
localparam OFFSET_WIDTH   = $clog2(CACHELINE_SIZE>>3);
localparam SET_NUMS       = (L1CACHE_SIZE>>$clog2(BANK_NUM)>>$clog2(WAY_NUM)>>$clog2(CACHELINE_SIZE>>3));
localparam SETADDR_WIDTH  = $clog2(SET_NUMS);

// FIFO�ӿ��źţ���Ϊ wire ���������� assign��
wire                     fifo_wr    [CHANNEL_NUM * BANK_NUM - 1:0];
wire                     fifo_rd    [CHANNEL_NUM * BANK_NUM - 1:0];
wire [DIN_WIDTH - 1:0]   fifo_din   [CHANNEL_NUM * BANK_NUM - 1:0];
wire                     fifo_full  [CHANNEL_NUM * BANK_NUM - 1:0];
wire                     fifo_empty [CHANNEL_NUM * BANK_NUM - 1:0];
wire [DIN_WIDTH - 1:0]   fifo_dout  [CHANNEL_NUM * BANK_NUM - 1:0];
 
// �ٲ��ź�
wire [CHANNEL_NUM - 1:0] bank_req   [BANK_NUM - 1:0];
wire [CHANNEL_NUM - 1:0] bank_grant [BANK_NUM - 1:0];

// Bankѡ���ź�
wire [BANK_SEL_WIDTH - 1:0] ch_bank_sel [CHANNEL_NUM - 1:0];

// ����Ĵ���
reg [DOUT_WIDTH - 1:0] bank_out_packets_reg [BANK_NUM - 1:0];
reg [BANK_NUM - 1:0] bank_out_valid_reg;

// ���������������ά����
function integer idx_2d;
    input integer ch;
    input integer bank;
    begin
        idx_2d = ch * BANK_NUM + bank;
    end
endfunction

// ==================== ����/�������չ�� ====================
wire [DIN_WIDTH - 1:0] ch_req_packets_array [CHANNEL_NUM - 1:0];
genvar ch, bank;

generate
    for(ch = 0; ch < CHANNEL_NUM; ch = ch + 1) begin : input_unpack
        assign ch_req_packets_array[ch] = ch_req_packets[ch*DIN_WIDTH +: DIN_WIDTH];
    end
endgenerate

generate
    for(bank = 0; bank < BANK_NUM; bank = bank + 1) begin : output_pack
        assign bank_out_packets[bank*DOUT_WIDTH +: DOUT_WIDTH] = bank_out_packets_reg[bank];
    end
endgenerate

assign bank_out_valid = bank_out_valid_reg;

// ==================== Bankѡ���߼� ====================
generate 
    for(ch = 0; ch < CHANNEL_NUM; ch = ch + 1) begin : ch_bank_sel_gen
        if(BANK_NUM > 1)
            assign ch_bank_sel[ch] = ch_req_packets_array[ch][SETADDR_WIDTH + OFFSET_WIDTH +: BANK_SEL_WIDTH];
        else
            assign ch_bank_sel[ch] = 0;
    end
endgenerate

// ==================== FIFOд���߼����޸�Ϊ assign�� ====================
// �����޸ģ��Ƴ� always @(*) �飬ʹ�� assign �������澺��
generate
    for(ch = 0; ch < CHANNEL_NUM; ch = ch + 1) begin : fifo_write_logic
        for(bank = 0; bank < BANK_NUM; bank = bank + 1) begin : bank_logic
            localparam idx = ch * BANK_NUM + bank;
            
            // 1. ����ֱ�����ӣ�����д��д�������߶����ϣ��� fifo_wr �����Ƿ����
            assign fifo_din[idx] = ch_req_packets_array[ch];
            
            // 2. дʹ�ܣ�������Ч + Ŀ��Bankƥ�� + FIFO����
            assign fifo_wr[idx] = ch_req_valid[ch] && (ch_bank_sel[ch] == bank) && !fifo_full[idx];
        end
        
        // 3. Ready�źţ�����һ����·ѡ����������Ŀ��Bankѡ���Ӧ�� Full �ź�
        wire target_full;
        // �ռ��� Channel ��Ӧ������ FIFO �� full �ź�
        wire [BANK_NUM-1:0] current_ch_fifos_full;
        for(bank = 0; bank < BANK_NUM; bank = bank + 1) begin
            assign current_ch_fifos_full[bank] = fifo_full[ch * BANK_NUM + bank];
        end
        
        if(BANK_NUM > 1)
            assign target_full = current_ch_fifos_full[ch_bank_sel[ch]];
        else
            assign target_full = current_ch_fifos_full[0];
            
        // �����ǰĿ��� FIFO ���ˣ��� Ready ���ͣ���ѹ��
        // ע�⣺����� valid��ready ״̬ͨ���޹ؽ�Ҫ�������� !target_full �ǰ�ȫ��
        assign ch_req_ready[ch] = !target_full;
    end
endgenerate

// ==================== FIFOʵ���� ====================
generate
    for(ch = 0; ch < CHANNEL_NUM; ch = ch + 1) begin : ch_fifo_array
        for(bank = 0; bank < BANK_NUM; bank = bank + 1) begin : bank_fifo_array
            localparam idx = ch * BANK_NUM + bank;
            l1_cache_fifo #(
                .FIFO_DEPTH(FIFO_DEPTH),
                .DATA_WIDTH(DIN_WIDTH)
            ) fifo_inst (
                .clk          (clk),
                .rst_n        (rst_n),
                .push         (fifo_wr[idx]),
                .pop          (fifo_rd[idx]),
                .data_in      (fifo_din[idx]),
                .full         (fifo_full[idx]),
                .empty        (fifo_empty[idx]),
                .almost_full  (),
                .almost_empty (),
                .error        (),
                .data_out     (fifo_dout[idx])
            );
        end
    end
endgenerate

// ==================== FIFO��ȡ�߼� ====================
generate
    for(ch = 0; ch < CHANNEL_NUM; ch = ch + 1) begin : fifo_read_ch
        for(bank = 0; bank < BANK_NUM; bank = bank + 1) begin : fifo_read_bank
            localparam idx = ch * BANK_NUM + bank;
            assign fifo_rd[idx] = !fifo_empty[idx] 
                                && bank_grant[bank][ch] 
                                && !bank_block[bank];
        end
    end
endgenerate

// ==================== �ٲ����߼� ====================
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
        
        l1_round_robin_arbiter #(
            .N(CHANNEL_NUM)
        ) arbiter_inst (
            .clk   (clk),
            .rst_n (rst_n),
            .req   (bank_req[bank]),
            .grant (bank_grant[bank])  
        ); 
    end
endgenerate

// ==================== ����߼���ʱ�� ====================
integer b, c, out_idx;
always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        for(b = 0; b < BANK_NUM; b = b + 1) begin
            bank_out_packets_reg[b] <= {DOUT_WIDTH{1'b0}};
        end
        bank_out_valid_reg <= {BANK_NUM{1'b0}};
    end else begin
        for(b = 0; b < BANK_NUM; b = b + 1) begin
            // Ĭ�ϸ�λ Valid���������ݣ�������������Ҳ�ɣ�
            bank_out_valid_reg[b] <= 1'b0;
            bank_out_packets_reg[b] <= {DOUT_WIDTH{1'b0}}; // ��ѡ������
            
            for(c = 0; c < CHANNEL_NUM; c = c + 1) begin
                out_idx = idx_2d(c, b);
                if(bank_grant[b][c] && !bank_block[b]) begin
                    bank_out_packets_reg[b] <= fifo_dout[out_idx];
                    bank_out_valid_reg[b] <= 1'b1; 
                end
            end
        end
    end
end
           
endmodule