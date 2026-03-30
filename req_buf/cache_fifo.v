module	cache_fifo
#(
	parameter   FIFO_DEPTH = 'd4,
    parameter   DATA_WIDTH = 'd67  	
)
(
	input										clk		,
	input										rst_n	,    
	input	[DATA_WIDTH-1:0]					data_in	,     
	input										rd_en	,     
	input										wr_en	,     
	output	reg	[DATA_WIDTH-1:0]				data_out,	  
	output										empty	,	  
	output										full		  
);                                                            
 

reg [DATA_WIDTH - 1 : 0]			fifo_buffer[FIFO_DEPTH - 1 : 0];	
reg [$clog2(FIFO_DEPTH) : 0]		wr_ptr;		
reg [$clog2(FIFO_DEPTH) : 0]		rd_ptr;		
 
wire [$clog2(FIFO_DEPTH) - 1 : 0]	wr_ptr_true;
wire [$clog2(FIFO_DEPTH) - 1 : 0]	rd_ptr_true;
wire								wr_ptr_msb;	
wire								rd_ptr_msb;	

assign {wr_ptr_msb,wr_ptr_true} = wr_ptr;		
assign {rd_ptr_msb,rd_ptr_true} = rd_ptr;		
 

always @ (posedge clk or negedge rst_n) begin
	if (rst_n == 1'b0)begin
	    data_out <= 0;
		rd_ptr <= 'd0;
	end else if (rd_en && !empty)begin				
		data_out <= fifo_buffer[rd_ptr_true];
		rd_ptr <= rd_ptr + 1'd1;
	end else begin
	    data_out <= 0;
		rd_ptr <= rd_ptr;
	end
end

always @ (posedge clk or negedge rst_n) begin
	if (!rst_n)
		wr_ptr <= 0;
	else if (!full && wr_en)begin							
		wr_ptr <= wr_ptr + 1'd1;
		fifo_buffer[wr_ptr_true] <= data_in;
	end	
end
 
assign	empty = ( wr_ptr == rd_ptr ) ? 1'b1 : 1'b0;
assign	full  = ( (wr_ptr_msb != rd_ptr_msb ) && ( wr_ptr_true == rd_ptr_true ) )? 1'b1 : 1'b0;
 
endmodule