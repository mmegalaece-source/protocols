// Code your design here
module axi_master #(
  parameter DATA_WIDTH=32,
  parameter ADDR_WIDTH=32,
  parameter ID_WIDTH=4)
  
(
  input logic clk,
  input logic  aresetn,
  
  //write interface signal
  input logic init_write,
  input logic [ADDR_WIDTH-1:0] wr_addr,
  input logic [7:0] wr_len,
  input logic [DATA_WIDTH-1:0] wr_data_in,
  input logic wr_data_valid,
  output logic wr_data_ready,   
  output logic wr_done,
  output logic wr_error,
  
  //read interface signal
  input logic init_read,
  input logic [ADDR_WIDTH-1:0] rd_addr,
  input logic [7:0] rd_len,
  output logic [DATA_WIDTH-1:0] rd_data_out,
  output logic rd_data_valid,
  input logic rd_data_ready,
  output logic rd_done,
  output logic rd_error,
  
  //write address channel
  
  output logic [ID_WIDTH-1:0] m_axi_awid,
  output logic [ADDR_WIDTH-1:0] m_axi_awaddr,
  output logic [7:0] m_axi_awlen,
  output logic [2:0] m_axi_awsize,
  output logic [1:0] m_axi_awburst,
  output logic m_axi_awvalid,
  input logic m_axi_awready,
  
  //write data channel
  output logic [DATA_WIDTH-1:0] m_axi_wdata,
  output logic [DATA_WIDTH/8-1:0] m_axi_wstrb,
  output logic m_axi_wlast,
  output logic m_axi_wvalid,
  input logic m_axi_wready,
  
  //write response channel
  
  input logic [ID_WIDTH-1:0]  m_axi_bid,
  input logic [1:0] m_axi_bresp,
  input logic m_axi_bvalid,
  output logic m_axi_bready,
  
  //read  address channel
  output logic [ID_WIDTH-1:0] m_axi_arid,
  output logic [ADDR_WIDTH-1:0] m_axi_araddr,
  output logic [7:0] m_axi_arlen,
  output logic [2:0] m_axi_arsize,
  output logic [1:0] m_axi_arburst,
  output logic m_axi_arvalid,
  input logic m_axi_arready,
  
  //read data channel
  
  input logic [ID_WIDTH-1:0] m_axi_rid,
  input logic [DATA_WIDTH-1:0] m_axi_rdata,
  input logic [1:0] m_axi_rresp,
  input logic m_axi_rlast,
  input logic m_axi_rvalid,
  output logic m_axi_rready);
  
  
  localparam integer BYTE_LANES = DATA_WIDTH / 8;
  localparam integer SIZE_VALUE = $clog2(BYTE_LANES);
  
  localparam logic [ID_WIDTH-1:0] AXI_ID=0;//
  localparam logic [1:0] INCR_BURST = 2'b01;
  localparam logic [1:0] RESP_OKAY = 2'b00;
  
  //write fsm states
  localparam W_IDLE=2'b00;
  localparam W_ADDR=2'b01;
  localparam W_DATA=2'b10;
  localparam W_RESP=2'b11;
  
  logic [1:0] wr_state;
  logic [7:0] wr_len_reg;
  logic [7:0] wr_beat_count;
  
  //read fsm states
  localparam R_IDLE=2'b00;
  localparam R_ADDR=2'b01;
  localparam R_DATA=2'b10;
  
  logic [1:0] rd_state;
  logic [7:0] rd_len_reg;
  logic [7:0] rd_beat_count;
  
  //write channel connections
  
  assign m_axi_awvalid=(wr_state == W_ADDR);
  assign m_axi_wdata=wr_data_in;
  assign m_axi_wvalid=(wr_state == W_DATA) && wr_data_valid;
  assign m_axi_wstrb={BYTE_LANES{1'b1}};
  assign m_axi_wlast=(wr_beat_count == wr_len_reg);
  assign m_axi_bready=(wr_state == W_RESP);
  assign m_axi_rready = (rd_state == R_DATA) && rd_data_ready;
  assign wr_data_ready=(wr_state==W_DATA) && m_axi_wready;
 
  //read channel connection
  
  assign m_axi_arvalid=(rd_state == R_ADDR);
  assign m_axi_arsize=SIZE_VALUE;
  assign m_axi_arburst=INCR_BURST;
  assign m_axi_rready=(rd_state == R_DATA) && rd_data_ready;
  assign rd_data_out=m_axi_rdata;
  assign rd_data_valid=(rd_state == R_DATA && m_axi_rvalid);
                        
  
                      //write fsm
                        
                        always@(posedge clk or negedge aresetn)begin
                          if(!aresetn)begin
                            wr_state <= W_IDLE;
                            wr_beat_count <= 8'd0;
                            wr_len_reg <= 8'd0;
                            wr_done <= 1'b0;                
                            m_axi_awid <= {ID_WIDTH{1'b0}};
                            m_axi_awaddr <= {ADDR_WIDTH{1'b0}};
                            m_axi_awlen <= 8'd0;
                            m_axi_awsize <= 3'b010;  // 4 bytes per beat (32 bits)
                            m_axi_awburst <= 2'b01;   // INCR burst type
                            //m_axi_awvalid <= 1'b0;
                            //m_axi_wstrb <= 4'b1111; // Enable all 4 byte lanes
                            //m_axi_wlast <= 1'b0;
                            //m_axi_wvalid <= 1'b0;
                          end
                          else begin
                            wr_done <= 1'b0;
                            wr_error <= 1'b0;
                            
                            case (wr_state)
                              
                              //idle
                              W_IDLE:begin
                                  wr_beat_count <= 8'd0;
                                  m_axi_wlast <= 1'b0;
                                
                                if(init_write)begin
                                  m_axi_awid <= 4'b0001;    //axi_id
                                  m_axi_awaddr <= wr_addr;
                                  m_axi_awlen <= wr_len;
                                  wr_len_reg <= wr_len;
                                  m_axi_awsize <= 3'b010;
                                  m_axi_awburst <= 2'b01;
                                 // m_axi_awvalid <= 2'b01;
                                  
                                  wr_state <= W_ADDR;
                                end
                              end
                              
                              //address
                              W_ADDR:begin
                                if(m_axi_awvalid && m_axi_awready)begin
                                  m_axi_awvalid <= 1'b1;
                                  m_axi_wstrb <= 4'b1111;
                                  wr_beat_count <= 8'b0;
                                  
                                  /*if(m_axi_awlen == 8'd0)
                                    m_axi_wlast <= 1'b1;
                                  else
                                    m_axi_wlast <= 1'b0; */
                                  
                                  wr_state <= W_DATA;
                                end
                              end
                              
                              //write data
                              W_DATA:begin
                                /*if(wr_data_valid && wr_data_ready)begin
                                  if(m_axi_wlast)begin
                                    m_axi_awvalid <= 1'b0;
                                    m_axi_wlast <= 1'b0;
                                    //m_axi_bready <= 1'b1; */
                                if(m_axi_wvalid && m_axi_wready)begin                       
                                  if(wr_beat_count == wr_len_reg)begin
                                    wr_state <= W_RESP;
                                  end
                                  else begin
                                    wr_beat_count <= wr_beat_count + 1'b1;
                                    
                                    // When the next beat is going to be the last beat, assert WLAST:
                                  /*  if (wr_beat_count + 1'b1 == m_axi_awlen) begin
                                    m_axi_wlast <= 1'b1;  // Inform Slave: Next beat is the LAST!
                                    
                                  end */
                                end
                              end
                              end
                              
                              //write response
                              W_RESP:begin
                                 if (m_axi_bvalid && m_axi_bready) begin
                                   
                                    // Check response and transaction ID
                                   if ((m_axi_bresp != RESP_OKAY) ||
                                      (m_axi_bid != AXI_ID)) begin
                                    wr_error <= 1'b1;
                                  end
                                   
                                    m_axi_bready <= 1'b0;         // Handshake complete, drop BREADY
                                    wr_done <= 1'b1;        
                                    wr_state <= W_IDLE;    // Return to IDLE, ready for next command
                        
                                 end
                              end

                              default: wr_state <= W_IDLE;
                            endcase
                          end
                        end
                        
                        
                        //read fsm
                        always@(posedge clk or negedge aresetn)begin
                          if(!aresetn)begin
                            rd_state <= R_IDLE;
                            rd_len_reg <= 8'd0;
                            rd_beat_count <= 8'd0;
                            rd_done <= 1'b0;
                            rd_error <= 1'b0;
                            
                            m_axi_araddr <= {ADDR_WIDTH{1'b0}};
                            m_axi_arid <= {ID_WIDTH{1'b0}};
                            m_axi_arlen <= 8'd0;
                            //m_axi_arsize <= 3'b010;  //4bytes per beat
                            //m_axi_arburst <= 2'b01;  //INCR burst
                            //m_axi_arvalid <= 1'b0;
                            //m_axi_rready <= 1'b0;
                            
                          end
                          else begin
                            rd_done <= 1'b0;
                            rd_error <= 1'b0;
                            
                            case (rd_state)
                              
                              //idle
                              R_IDLE: begin
                                rd_beat_count <= 8'd0;
                                
                                if(init_read)begin
                                  m_axi_arid <= 4'b0001;  //axi_id
                                  m_axi_araddr <= rd_addr;
                                  m_axi_arlen <= rd_len;
                                  rd_len_reg <= rd_len;
                                  //m_axi_arsize <= 3'b010;
                                  //m_axi_arburst <= 2'b01;
                                  m_axi_arvalid <= 1'b1;
                                  
                                  rd_state <= R_ADDR;
                                end
                              end
                              
                              //read address
                              R_ADDR: begin
                                if(m_axi_arvalid && m_axi_arready)begin
                                  //m_axi_arvalid <= 1'b0;
                                  //m_axi_rready <= 1'b1;
                                  rd_beat_count <= 8'd0;
                                  rd_state <= R_DATA;
                                end
                              end
                              
                              //read data
                              R_DATA: begin
                                if(m_axi_rvalid && m_axi_rready)begin
                                  
                                   // Check response and transaction ID
                                  if((m_axi_rresp != RESP_OKAY)||(m_axi_rid  != AXI_ID)||(m_axi_rlast !=(rd_beat_count == rd_len_reg)))begin
                                    rd_error <= 1'b1;
                                  end
                                  
                                  // Check whether RLAST matches
                                  // the expected final beat

                               /* if(m_axi_rlast != (rd_beat_count == rd_len_reg))begin
                                    rd_error <= 1'b1;
                                  end
                                     
                                    // Complete on expected final beat
                                    // or early RLAST 
                                  if ((rd_beat_count == rd_len_reg) ||
                                       m_axi_rlast) begin */
                                  if(rd_beat_count == rd_len_reg)begin

                                      rd_done <= 1'b1;
                                      rd_state <= R_IDLE;
                                  end
                                  else begin
                                    rd_beat_count <= rd_beat_count + 1'b1;
                                  end
                                end
                              end
                              default: rd_state <= R_IDLE;
                              
                            endcase
                          end
                        end
                        endmodule
                                    
                                  
                        
                            
  
  
  
  
