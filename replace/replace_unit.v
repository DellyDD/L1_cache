`include "l1cache_define.vh"
module replace_unit(
    input                          clk                 ,
    input                          rst_n               ,
    input                          ctrl_replace_miss   ,
    input  [4:0]                   global_rd           , // 【新增】从 Cache Ctrl 传入的全局 RD
    input  [19:0]                  ctrl_replace_vd     , // 【修改】传入 20-bit 的 RLR 状态信息
    output [`WAY_NUM - 1:0]        replace_ctrl_selway    
);

    wire [`WAY_NUM-1:0] sel_way0;

    l1_rlr_replace u_rlr_replace(
        .global_rd      (global_rd),
        .vd_info        (ctrl_replace_vd),
        .replace_selway (sel_way0)
    );

    // 完全依赖纯组合逻辑实时输出当前最优解给控制器
    assign replace_ctrl_selway = sel_way0; 

endmodule