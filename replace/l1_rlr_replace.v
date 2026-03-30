`include "l1cache_define.vh"
module l1_rlr_replace (
    input  wire [4:0]  global_rd,        // 动态计算的重用距离 (Reuse Distance)
    input  wire [19:0] vd_info,          // 4个Way的状态: {Valid, Dirty, Hit, Age[1:0]} * 4
    output wire [3:0]  replace_selway    // 输出独热码作为被替换目标
);
    wire [3:0] p_total [0:3];
    wire valid [0:3];
    wire hit   [0:3];
    wire [1:0] age   [0:3];

    genvar i;
    generate
        for(i=0; i<4; i=i+1) begin : calc_p
            // 提取每个 Way 的状态位 (5-bit 每 Way: [4]Valid, [3]Dirty, [2]Hit, [1:0]Age)
            assign valid[i] = vd_info[i*5 + 4];
            assign hit[i]   = vd_info[i*5 + 2];
            assign age[i]   = vd_info[i*5 + 1 : i*5];

            // P_age: 补位扩展后比较，若年龄 <= RD，得 8 分；否则 0 分
            wire [4:0] ext_age = {3'b000, age[i]};
            wire [3:0] p_age = (ext_age <= global_rd) ? 4'd8 : 4'd0;
            
            // P_hit: 若命中过，得 1 分；否则 0 分
            wire [3:0] p_hit = hit[i] ? 4'd1 : 4'd0;

            assign p_total[i] = p_age + p_hit;
        end
    endgenerate

    // 两两比较寻找优先级最低（分值最小）的 Way。
    // 打破平局策略：Way0 > Way1 > Way2 > Way3 (Index越小越优先踢出)
    wire [3:0] min_val01 = (!valid[0] || !valid[1]) ? 4'd0 : (p_total[0] <= p_total[1]) ? p_total[0] : p_total[1];
    wire [1:0] min_idx01 = (!valid[0]) ? 2'd0 : (!valid[1]) ? 2'd1 : (p_total[0] <= p_total[1]) ? 2'd0 : 2'd1;

    wire [3:0] min_val23 = (!valid[2] || !valid[3]) ? 4'd0 : (p_total[2] <= p_total[3]) ? p_total[2] : p_total[3];
    wire [1:0] min_idx23 = (!valid[2]) ? 2'd2 : (!valid[3]) ? 2'd3 : (p_total[2] <= p_total[3]) ? 2'd2 : 2'd3;

    // 优先剔除 Invalid 行，若都 Valid 则比大小
    wire [1:0] victim_idx = (!valid[0] || !valid[1]) ? min_idx01 :
                            (!valid[2] || !valid[3]) ? min_idx23 :
                            (min_val01 <= min_val23) ? min_idx01 : min_idx23; 

    assign replace_selway = 4'b0001 << victim_idx;
endmodule