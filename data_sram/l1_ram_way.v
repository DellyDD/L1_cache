/////////////////////////////////////////////////////////////////////
//                                                             
//   l1_ram_way module                            
//                                                             
//   Author       :  Xing Lidong                                  
//   Email        :  xld@xupt.edu.cn                                 
//   Date         :  11/07/2023
//   Copyright    :  
//   Description  :  1 way data memory
//=====================================================================
//   Revision History:
// 
//=====================================================================
`include "l1cache_define.vh"
module l1_ram_way
(
  input                                    clk,     
  input                                    rst_n,    
  input[`SETADDR_WIDTH+`OFFSET_WIDTH-1:0]  addra,      //write addr(set、offset)
  input[`SETADDR_WIDTH-1:0]                addrb,      //read addr(set)
  input                                    read_en,    //read enable
  input                                    write_en,   //write enable
  input[`MASK_WIDTH-1:0]                   write_mask, //write byte mask
  input[`CACHELINE_SIZE-1:0]               write_data, 
  input                                    switch,     //1:write a cacheline,0:write a word.
  output wire [`CACHELINE_SIZE-1:0]        read_data     //
);
reg[(`CACHELINE_SIZE>>5)-1:0] word_wren;
always @(*) begin
  word_wren = {(`CACHELINE_SIZE>>5){1'b0}};
  if(write_en && switch==0) begin
    word_wren[addra[`OFFSET_WIDTH-1:2]] = 1'b1;
  end
  else if(write_en && switch==1) begin
    word_wren = {(`CACHELINE_SIZE>>5){1'b1}};
  end
  else begin
    word_wren = {(`CACHELINE_SIZE>>5){1'b0}};
  end
end

wire[(`CACHELINE_SIZE>>3)-1:0] byte_wren;
// 必须根据 write_mask 和 offset 动态生成 byte_wren
genvar k;
generate
  for (k=0; k<16; k=k+1) begin : gen_byte_we
    // 如果该字被选中，则应用外部传来的 4位 mask，否则为 0
    assign byte_wren[k*4 +: 4] = word_wren[k] ? write_mask : 4'b0000;
  end
endgenerate

genvar RAM_NUM;
generate
  for(RAM_NUM=0;RAM_NUM<4;RAM_NUM=RAM_NUM+1)begin
    ram2p_64_128_bm u0_ram2p_64_128_bm (
      .clk  (clk)    ,
      .waddr(addra[`OFFSET_WIDTH +:`SETADDR_WIDTH])  ,
      .raddr(addrb)  ,
      .datai(write_data[128*RAM_NUM +: 128])   ,
      .wr   (write_en)    ,
      .we   (byte_wren[16*RAM_NUM +: 16])    ,
      .rd   (read_en)    ,
      .datao(read_data[128*RAM_NUM +: 128])       
    );
  end
endgenerate
endmodule
