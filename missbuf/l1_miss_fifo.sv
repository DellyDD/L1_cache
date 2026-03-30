/////////////////////////////////////////////////////////////////////
//                                                             
//   miss_fifo(mf) module                            
//                                                               
//   Author       :  Xing Lidong                                 
//   Email        :                                   
//   Date         :  12/03/2023
//   Copyright    :  
//   Description  :  Buffer the read requests which not hit.
//        data_in(44bits):31:0:address,35:32:num,37:36:id,39:38:mpu label,43:40:replace result
//        data_out(95bits):43:0:the address that can't combine with others;
//                         60:44(17bits):the fist relate info that can combine with others,
//                                       include:16:13:replace result
//                                               12:11:mpu label
//                                               10:9:id
//                                               8:5:num
//                                               4:0:offset[6:2]
//                         77:61(17bits):the second relate info that can combine with others,
//                         94:78(17bits):the third relate info that can combine with others.
//=====================================================================
//   Revision History:
// 
//=====================================================================
`include "l1cache_define.vh"
module l1_miss_fifo #(
  parameter FIFO_DEPTH = 4,
  parameter ALMOST_CNT = 1
)
(
  input clk,
  input rst_n, 
  input push,  
  input pop,
  input[`MB_DIN_WIDTH-1:0] data_in, 
  output full,
  output empty,
  output almost_full,
  output almost_empty,
  output logic error,
  output logic[`MB_DOUT_WIDTH-1:0] data_out,
  output  cls_flg                       //coalesce flag
);
// FIFO memory
reg[`MB_DIN_WIDTH-1:0]   data_mem[FIFO_DEPTH];
reg[`MB_TAGM_WIDTH-1:0]  tag1_mem[FIFO_DEPTH];//4:0:offset[6:2]
                                                                           //8:5:num
                                                                           //10:9:id
                                                                           //12:11:mpu label
                                                                           //16:13:replace result
reg[`MB_TAGM_WIDTH-1:0]  tag2_mem[FIFO_DEPTH];
reg[`MB_TAGM_WIDTH-1:0]  tag3_mem[FIFO_DEPTH];
reg[3:0] vld_mem;
// Maximum FIFO depth 64
localparam FIFO_DEPTH_A = FIFO_DEPTH - 1;
localparam A_WIDTH = (FIFO_DEPTH>32)?6:((FIFO_DEPTH>16)?5:((FIFO_DEPTH>8)?4:((FIFO_DEPTH>4)?3:2)));

//-----------Internal variables-------------------
logic[A_WIDTH:0] counter;
logic[A_WIDTH:0] wr_pointer;
logic[A_WIDTH:0] rd_pointer;
logic[A_WIDTH-1:0] cnt0,cnt1,cnt2,cnt3;
logic full0,full1,full2,full3;
logic[FIFO_DEPTH-1:0] comp;
//-----------Variable assignments---------------
assign full0 = (cnt0 == FIFO_DEPTH_A);
assign full1 = (cnt1 == FIFO_DEPTH_A);
assign full2 = (cnt2 == FIFO_DEPTH_A);
assign full3 = (cnt3 == FIFO_DEPTH_A);
assign full_h = (counter == FIFO_DEPTH);
assign full = full_h || full0 || full1 || full2 || full3;
assign empty = (counter == 0);
assign almost_full = ((counter+ALMOST_CNT) >= FIFO_DEPTH);
assign almost_empty = (counter <= ALMOST_CNT);


logic pop_push_equal;
assign pop_push_equal = pop && push &&(data_mem[rd_pointer][`ADDR_WIDTH-1:`OFFSET_WIDTH]== 
                                       data_in[`ADDR_WIDTH-1:`OFFSET_WIDTH]);
always_ff @(posedge clk or negedge rst_n)
begin
  if (!rst_n) begin
    data_out <= {`MB_DOUT_WIDTH{1'b0}};
  end
  else if(pop_push_equal)begin
    case(rd_pointer[1:0])
      2'b00: begin
        case(cnt0)
          2'b00: begin 
            data_out <= {{(`MB_TAGM_WIDTH*2){1'b0}},
                         data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2],
                         data_mem[rd_pointer]};
          end
          2'b01: begin 
            data_out <= {{`MB_TAGM_WIDTH{1'b0}},
                         data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2],
                         tag1_mem[rd_pointer],data_mem[rd_pointer]};
          end
          2'b10: begin 
            data_out <= {data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2],
                         tag2_mem[rd_pointer],tag1_mem[rd_pointer],data_mem[rd_pointer]};
          end
          default:begin 
            data_out <= {`MB_DOUT_WIDTH{1'b0}};
          end
        endcase
      end
      2'b01:begin
        case(cnt1)
          2'b00: begin 
            data_out <= {{(`MB_TAGM_WIDTH*2){1'b0}},
                         data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2],
                         data_mem[rd_pointer]};
          end
          2'b01: begin 
            data_out <= {{`MB_TAGM_WIDTH{1'b0}},
                         data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2],
                         tag1_mem[rd_pointer],data_mem[rd_pointer]};
          end
          2'b10: begin 
            data_out <= {data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2],
                         tag2_mem[rd_pointer],tag1_mem[rd_pointer],data_mem[rd_pointer]};
          end
          default:begin 
            data_out <= {`MB_DOUT_WIDTH{1'b0}};
          end
        endcase
      end
      2'b10:begin
        case(cnt2)
          2'b00: begin 
            data_out <= {{(`MB_TAGM_WIDTH*2){1'b0}},
                         data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2],
                         data_mem[rd_pointer]};
          end
          2'b01: begin 
            data_out <= {{`MB_TAGM_WIDTH{1'b0}},
                         data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2],
                         tag1_mem[rd_pointer],data_mem[rd_pointer]};
          end
          2'b10: begin 
            data_out <= {data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2],
                         tag2_mem[rd_pointer],tag1_mem[rd_pointer],data_mem[rd_pointer]};
          end
          default:begin 
            data_out <= {`MB_DOUT_WIDTH{1'b0}};
          end
        endcase
      end
      2'b11:begin
        case(cnt3)
          2'b00: begin 
            data_out <= {{(`MB_TAGM_WIDTH*2){1'b0}},
                         data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2],
                         data_mem[rd_pointer]};
          end
          2'b01: begin 
            data_out <= {{`MB_TAGM_WIDTH{1'b0}},
                         data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2],
                         tag1_mem[rd_pointer],data_mem[rd_pointer]};
          end
          2'b10: begin 
            data_out <= {data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2],
                         tag2_mem[rd_pointer],tag1_mem[rd_pointer],data_mem[rd_pointer]};
          end
          default:begin 
            data_out <= {`MB_DOUT_WIDTH{1'b0}};
          end
        endcase
      end
      default:begin
        data_out <= {`MB_DOUT_WIDTH{1'b0}};
      end
    endcase
  end
  else if(pop)begin
    data_out <= {tag3_mem[rd_pointer],tag2_mem[rd_pointer], tag1_mem[rd_pointer],data_mem[rd_pointer]};
  end
end

assign cls_flg = |comp;
always_ff @(posedge clk or negedge rst_n) 
begin
  if (!rst_n) error <= 1'b0;
  else error <= (push && full) || (pop && empty);
end

genvar i;
generate for(i = 0;i < FIFO_DEPTH;i = i + 1)
begin:compare
assign comp[i] = push && vld_mem[i] &&
                (data_mem[i][`ADDR_WIDTH-1:`OFFSET_WIDTH]== 
                 data_in[`ADDR_WIDTH-1:`OFFSET_WIDTH]);
end
endgenerate

logic[A_WIDTH:0] wr_pointer_tmp;
assign wr_pointer_tmp = (wr_pointer==FIFO_DEPTH_A) ? 
                        {(A_WIDTH+1){1'b0}} : (wr_pointer + 1);
always @(posedge clk or negedge rst_n)
begin
  if (!rst_n) begin
    wr_pointer <= {(A_WIDTH+1){1'b0}};
    vld_mem <= 4'b0;
    foreach(data_mem[i]) data_mem[i]<={(`MB_DIN_WIDTH){1'b0}};
  end
  else if (push && !full && !(|comp)) begin
    //if(pop &&(rd_pointer[A_WIDTH-1:0] != wr_pointer[A_WIDTH-1:0])) begin
    if(pop) begin
       data_mem[rd_pointer[A_WIDTH-1:0]]<={(`MB_DIN_WIDTH){1'b0}}; 
       vld_mem[rd_pointer[A_WIDTH-1:0]]<=1'b0;
    end
    wr_pointer <= wr_pointer_tmp;
    vld_mem[wr_pointer[A_WIDTH-1:0]] <= 1'b1;
    data_mem[wr_pointer[A_WIDTH-1:0]] <= data_in;
  end
  else if(pop) begin
    case(rd_pointer[1:0])
      2'b00: begin 
        data_mem[0]<={(`MB_DIN_WIDTH){1'b0}}; 
        vld_mem[0]<=1'b0; 
      end
      2'b01: begin 
        data_mem[1]<={(`MB_DIN_WIDTH){1'b0}}; 
        vld_mem[1]<=1'b0; 
      end
      2'b10: begin 
        data_mem[2]<={(`MB_DIN_WIDTH){1'b0}}; 
        vld_mem[2]<=1'b0; 
      end
      2'b11: begin 
        data_mem[3]<={(`MB_DIN_WIDTH){1'b0}}; 
        vld_mem[3]<=1'b0; 
      end
    endcase  
  end 
end
wire merge;
assign merge = push && !full && (|comp) && !pop_push_equal;
always_ff @(posedge clk or negedge rst_n)
begin
  if (!rst_n) begin
    cnt0 <= 'b0;
    cnt1 <= 'b0;
    cnt2 <= 'b0;
    cnt3 <= 'b0;
    foreach(tag1_mem[i]) tag1_mem[i]<='b0;
    foreach(tag2_mem[i]) tag2_mem[i]<='b0;
    foreach(tag3_mem[i]) tag3_mem[i]<='b0;    
  end
  else if(merge) begin
    if(pop) begin
	  case(rd_pointer[1:0])
	  2'b00 : begin cnt0 <= 'b0;tag1_mem[0]<='b0;tag2_mem[0]<='b0;tag3_mem[0]<='b0;end
	  2'b01 : begin cnt1 <= 'b0;tag1_mem[1]<='b0;tag2_mem[1]<='b0;tag3_mem[1]<='b0;end
	  2'b10 : begin cnt2 <= 'b0;tag1_mem[2]<='b0;tag2_mem[2]<='b0;tag3_mem[2]<='b0;end
	  2'b11 : begin cnt3 <= 'b0;tag1_mem[3]<='b0;tag2_mem[3]<='b0;tag3_mem[3]<='b0;end
	  endcase
	end
	else begin
      case(comp)
        4'b0001: begin
          case(cnt0)
            2'b00: begin 
              tag1_mem[0] <= {data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2]};    
              tag2_mem[0] <= tag2_mem[0]; 
              tag3_mem[0] <= tag3_mem[0]; 
            end
            2'b01: begin 
              tag1_mem[0] <= tag1_mem[0];
              tag2_mem[0] <= {data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2]};     
              tag3_mem[0] <= tag3_mem[0]; 
            end
            2'b10: begin 
              tag1_mem[0] <= tag1_mem[0];
              tag2_mem[0] <= tag2_mem[0]; 
              tag3_mem[0] <= {data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2]}; 
            end
            default:begin 
              tag1_mem[0] <= tag1_mem[0];
              tag2_mem[0] <= tag2_mem[0]; 
              tag3_mem[0] <= tag3_mem[0]; 
            end
          endcase
          cnt0 <= cnt0 + 'b1;
        end
        4'b0010:begin
          case(cnt1)
            2'b00: begin 
              tag1_mem[1] <= {data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2]};    
              tag2_mem[1] <= tag2_mem[1]; 
              tag3_mem[1] <= tag3_mem[1]; 
            end
            2'b01: begin 
              tag1_mem[1] <= tag1_mem[1];
              tag2_mem[1] <= {data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2]};     
              tag3_mem[1] <= tag3_mem[1]; 
            end
            2'b10: begin 
              tag1_mem[1] <= tag1_mem[1];
              tag2_mem[1] <= tag2_mem[1]; 
              tag3_mem[1] <= {data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2]}; 
            end
            default:begin 
              tag1_mem[1] <= tag1_mem[1];
              tag2_mem[1] <= tag2_mem[1]; 
              tag3_mem[1] <= tag3_mem[1]; 
            end
          endcase
          cnt1 <= cnt1 + 'b1;
        end
        4'b0100:begin
          case(cnt2)
            2'b00: begin 
              tag1_mem[2] <= {data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2]};    
              tag2_mem[2] <= tag2_mem[2]; 
              tag3_mem[2] <= tag3_mem[2]; 
            end
            2'b01: begin 
              tag1_mem[2] <= tag1_mem[2];
              tag2_mem[2] <= {data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2]};     
              tag3_mem[2] <= tag3_mem[2]; 
            end
            2'b10: begin 
              tag1_mem[2] <= tag1_mem[2];
              tag2_mem[2] <= tag2_mem[2]; 
              tag3_mem[2] <= {data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2]}; 
            end
            default:begin 
              tag1_mem[2] <= tag1_mem[2];
              tag2_mem[2] <= tag2_mem[2]; 
              tag3_mem[2] <= tag3_mem[2]; 
            end
          endcase
          cnt2 <= cnt2 + 'b1;
        end
        4'b1000:begin
          case(cnt3)
            2'b00: begin 
              tag1_mem[3] <= {data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2]};    
              tag2_mem[3] <= tag2_mem[3]; 
              tag3_mem[3] <= tag3_mem[3]; 
            end
            2'b01: begin 
              tag1_mem[3] <= tag1_mem[3];
              tag2_mem[3] <= {data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2]};     
              tag3_mem[3] <= tag3_mem[3]; 
            end
            2'b10: begin 
              tag1_mem[3] <= tag1_mem[3];
              tag2_mem[3] <= tag2_mem[3]; 
              tag3_mem[3] <= {data_in[`MB_DIN_WIDTH-1:`ADDR_WIDTH],data_in[`OFFSET_WIDTH-1:2]}; 
            end
            default:begin 
              tag1_mem[3] <= tag1_mem[3];
              tag2_mem[3] <= tag2_mem[3]; 
              tag3_mem[3] <= tag3_mem[3]; 
            end
          endcase
          cnt3 <= cnt3 + 'b1;
        end
        default:begin
          cnt0 <= cnt0;
          cnt1 <= cnt1;
          cnt2 <= cnt2;
          cnt3 <= cnt3;                
        end
      endcase
	end
  end   
  else if(pop) begin
      case(rd_pointer[1:0])
        2'b00 : begin cnt0 <= 'b0;tag1_mem[0]<='b0;tag2_mem[0]<='b0;tag3_mem[0]<='b0;end
        2'b01 : begin cnt1 <= 'b0;tag1_mem[1]<='b0;tag2_mem[1]<='b0;tag3_mem[1]<='b0;end
        2'b10 : begin cnt2 <= 'b0;tag1_mem[2]<='b0;tag2_mem[2]<='b0;tag3_mem[2]<='b0;end
        2'b11 : begin cnt3 <= 'b0;tag1_mem[3]<='b0;tag2_mem[3]<='b0;tag3_mem[3]<='b0;end
      endcase  
    end
  end
  
logic[A_WIDTH:0] rd_pointer_tmp;
assign rd_pointer_tmp = (rd_pointer==FIFO_DEPTH_A) ? 0 : (rd_pointer + 1);
always_ff @(posedge clk or negedge rst_n)
begin
  if (!rst_n) rd_pointer <= 0;
  else if (pop && !empty) 
    //rd_pointer <= rd_pointer + 1;
    rd_pointer <= rd_pointer_tmp;
end
wire pop_cnt_en;
assign pop_cnt_en = (pop && !empty && !push) || (pop && !empty && push && (|comp));
wire push_cnt_en;
assign push_cnt_en = push && !full && !(|comp) && !pop;
always_ff @(posedge clk or negedge rst_n)
begin
  if (!rst_n) counter <= 0;
  else if(pop_cnt_en) counter <= counter - 1; // Read but no write or read with write merge.
  else if(push_cnt_en) counter <= counter + 1;  // Write and no merge and no read.
end 
endmodule
