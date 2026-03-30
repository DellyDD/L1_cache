
//////////////////////////////////////////////////////////////////////
// Module:  ram2r1w
// File:    ram2r1w.v
// Author:  xld
// E-mail:  
// Description: ram with 1 write port 2 read ports
// Revision: 1.0
//////////////////////////////////////////////////////////////////////

module l1_ram2r1w #(
    parameter DEPTH = 32,
    parameter DATA_WIDTH = 32,
    parameter ADDR_WIDTH = $clog2(DEPTH)
)(
input     clk,
input     rst_n,
input     clr_en,
//write ports
input                  wr_en,    
input[ADDR_WIDTH-1:0]  waddr, 
input[DATA_WIDTH-1:0]  wdata, 
//read ports 1
input                     rd1_en,
input[ADDR_WIDTH-1:0]     raddr1, 
output reg[DATA_WIDTH-1:0]rdata1,
//read ports 2
input                     rd2_en,
input[ADDR_WIDTH-1:0]     raddr2,  
output reg[DATA_WIDTH-1:0]rdata2
);

reg [DATA_WIDTH*DEPTH -1 :0] regfile;
//Write operation
always @(posedge clk or negedge rst_n) begin
  if(!rst_n) begin
    regfile <= {(DATA_WIDTH*DEPTH){1'b0}};
  end
  else if(clr_en) begin
    regfile <= {(DATA_WIDTH*DEPTH){1'b0}};
  end
  else if(wr_en) begin
    regfile[waddr*DATA_WIDTH +: DATA_WIDTH] <= wdata;
  end
end
//Port1 Read  operation
always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin
    rdata1 <= {(DATA_WIDTH){1'b0}};
  end
  else if(rd1_en)begin
    if(wr_en && raddr1==waddr)begin
      rdata1 <= wdata;
    end
    else begin
      rdata1 <= regfile[raddr1*DATA_WIDTH +: DATA_WIDTH];
    end
  end
end
 //Port2 Read operation 
always @(posedge clk or negedge rst_n)begin
  if(!rst_n)begin
    rdata2 <= {(DATA_WIDTH){1'b0}};
  end
  else if(rd2_en)begin
    if(wr_en && raddr2==waddr)begin
      rdata2 <= wdata;
    end
    else begin
      rdata2 <= regfile[raddr2*DATA_WIDTH +: DATA_WIDTH];
    end
  end
end
endmodule
