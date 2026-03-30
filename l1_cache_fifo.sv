`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/11/05 16:52:10
// Design Name: 
// Module Name: l1_cache_fifo
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

module l1_cache_fifo #(
  parameter FIFO_DEPTH = 4,
  parameter DATA_WIDTH = 32,
  parameter ALMOST_CNT = 1
)
(
  input logic clk,
  input logic rst_n, 
  input logic push,  
  input logic pop,
  input[DATA_WIDTH-1:0] data_in,
  output logic full,
  output logic empty,
  output logic almost_full,
  output logic almost_empty,
  output logic error,
  output[DATA_WIDTH-1:0] data_out
);

// FIFO memory
(* ram_style = "block" *) reg[DATA_WIDTH-1:0] data_mem[FIFO_DEPTH];
// Maximum FIFO depth 64
localparam FIFO_DEPTH_A = FIFO_DEPTH - 1;
localparam ADDR_WIDTH = (FIFO_DEPTH>32)?6:((FIFO_DEPTH>16)?5:
                        ((FIFO_DEPTH>8)?4:((FIFO_DEPTH>4)?3:2)));

//-----------Internal variables-------------------
logic[ADDR_WIDTH:0] counter;
logic[ADDR_WIDTH:0] wr_pointer;
logic[ADDR_WIDTH:0] rd_pointer;

//-----------Variable assignments---------------
assign full = (counter == FIFO_DEPTH);
assign empty = (counter == 0);
assign almost_full = ((counter+ALMOST_CNT) >= FIFO_DEPTH);
assign almost_empty = (counter <= ALMOST_CNT);
assign data_out = data_mem[rd_pointer];
always @(posedge clk or negedge rst_n) 
begin
  if (!rst_n) error <= 1'b0;
  else error <= (push && full) || (pop && empty);
end

//-----------Code Start---------------------------
logic[ADDR_WIDTH:0] wr_pointer_tmp;
assign wr_pointer_tmp = (wr_pointer==FIFO_DEPTH_A) ? {(ADDR_WIDTH+1){1'b0}} : (wr_pointer + 1);
always @(posedge clk or negedge rst_n)
begin
  if (!rst_n) begin
    wr_pointer <= {(ADDR_WIDTH+1){1'b0}};
    //modified by xld at 2023/11/15 16:48
    foreach(data_mem[i]) data_mem[i]<={(DATA_WIDTH){1'b0}};
  end
  else if (push && !full) begin
    //wr_pointer <= wr_pointer + 1;
    wr_pointer <= wr_pointer_tmp;
    data_mem[wr_pointer[ADDR_WIDTH-1:0]] <= data_in;
  end
end
logic[ADDR_WIDTH:0] rd_pointer_tmp;
assign rd_pointer_tmp = (rd_pointer==FIFO_DEPTH_A) ? {(ADDR_WIDTH+1){1'b0}} : (rd_pointer + 1);
always @(posedge clk or negedge rst_n)
begin
  if (!rst_n) rd_pointer <= {(ADDR_WIDTH+1){1'b0}};
  else if (pop && !empty) 
    //rd_pointer <= rd_pointer + 1;
    rd_pointer <= rd_pointer_tmp;
end

always @(posedge clk or negedge rst_n)
begin
  if (!rst_n) counter <= {(ADDR_WIDTH+1){1'b0}};
  else if (pop && !empty && !push) counter <= counter - 1; // Read but no write.
  else if (push && !full && !pop) counter <= counter + 1;  // Write but no read.
end 
endmodule
