module l1_round_robin_arbiter #(
parameter N = 4
)(
input clk,
input rst_n,
input[N-1:0] req,
output wire[N-1:0] grant  // 改为wire,组合逻辑输出
);

reg [N-1:0] rotate_ptr;   // 寄存轮转指针
wire[N-1:0] mask_req;
wire[N-1:0] mask_grant;
wire[N-1:0] nomask_grant;
wire        no_mask_req;
wire        update_ptr;
wire[N-1:0] rotate_ptr_next;  // 下一个轮转指针
genvar i;

// mask grant generation logic
assign mask_req[N-1:0] = req[N-1:0] & rotate_ptr[N-1:0];
assign mask_grant[0] = mask_req[0];
generate
for(i=1;i<N;i=i+1)begin:Z
  assign mask_grant[i] = (~|mask_req[i-1:0]) & mask_req[i];
end
endgenerate

// non-mask grant generation logic
assign nomask_grant[0] = req[0];
generate
for (i=1;i<N;i=i+1)begin:F
  assign nomask_grant[i] = (~|req[i-1:0]) & req[i];
end
endgenerate

// grant generation logic - 组合逻辑直接输出
assign no_mask_req = ~|mask_req[N-1:0];
assign grant[N-1:0] = mask_grant[N-1:0] | (nomask_grant[N-1:0] & {N{no_mask_req}});

// rotate pointer next value calculation
assign update_ptr = |grant[N-1:0];
assign rotate_ptr_next[0] = grant[N-1];
generate
for(i=1;i<N;i=i+1)begin:PTR
  assign rotate_ptr_next[i] = grant[N-1] | (|grant[i-1:0]);
end
endgenerate

// rotate pointer register
always @(posedge clk or negedge rst_n) begin
  if (!rst_n) begin
    rotate_ptr[N-1:0] <= {N{1'b1}};  // 复位时所有位都可用
  end
  else if (update_ptr) begin
    rotate_ptr[N-1:0] <= rotate_ptr_next[N-1:0];
  end
end

endmodule