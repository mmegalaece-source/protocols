
module axi_slave #(
    parameter ADDR_WIDTH = 32,
    parameter DATA_WIDTH = 32,
    parameter ID_WIDTH   = 4,
    parameter MEM_DEPTH  = 256
)(
    input logic clk,
    input logic aresetn,

    // Write address channel
    input logic [ID_WIDTH-1:0] s_axi_awid,
    input logic [ADDR_WIDTH-1:0] s_axi_awaddr,
    input logic [7:0] s_axi_awlen,
    input logic [2:0] s_axi_awsize,
    input logic [1:0] s_axi_awburst,
    input logic s_axi_awvalid,
    output logic s_axi_awready,

    // Write data channel
    input logic [DATA_WIDTH-1:0] s_axi_wdata,
    input logic [DATA_WIDTH/8-1:0] s_axi_wstrb,
    input logic s_axi_wlast,
    input logic s_axi_wvalid,
    output logic s_axi_wready,

    // Write response channel
    output logic [ID_WIDTH-1:0] s_axi_bid,
    output logic [1:0] s_axi_bresp,
    output logic s_axi_bvalid,
    input logic s_axi_bready,

    // Read address channel
    input logic [ID_WIDTH-1:0] s_axi_arid,
    input logic [ADDR_WIDTH-1:0] s_axi_araddr,
    input logic [7:0] s_axi_arlen,
    input logic [2:0] s_axi_arsize,
    input logic [1:0] s_axi_arburst,
    input logic s_axi_arvalid,
    output logic s_axi_arready,

    // Read data channel
    output logic [ID_WIDTH-1:0] s_axi_rid,
    output logic [DATA_WIDTH-1:0] s_axi_rdata,
    output logic [1:0] s_axi_rresp,
    output logic s_axi_rlast,
    output logic s_axi_rvalid,
    input logic s_axi_rready
);

    // Parameters
    localparam integer BYTE_LANES = DATA_WIDTH / 8;
    localparam integer BYTE_SHIFT = $clog2(BYTE_LANES);

    localparam logic [2:0] AXI_SIZE = BYTE_SHIFT;

    localparam logic [1:0] INCR_BURST = 2'b01;
    localparam logic [1:0] RESP_OKAY = 2'b00;
    localparam logic [1:0] RESP_SLVERR = 2'b10;

    // Memory
    logic [DATA_WIDTH-1:0] mem [0:MEM_DEPTH-1];

    // Invalid transaction checks
    logic aw_invalid;
    logic ar_invalid;

    // Check write address and burst
    always_comb begin
        aw_invalid = 1'b0;

        if ((s_axi_awsize != AXI_SIZE) ||
            (s_axi_awburst != INCR_BURST) ||
            ((s_axi_awaddr % BYTE_LANES) != 0) ||
            (((s_axi_awaddr >> BYTE_SHIFT) + s_axi_awlen)
                >= MEM_DEPTH)) begin

            aw_invalid = 1'b1;
        end
    end

    // Check read address and burst
    always_comb begin
        ar_invalid = 1'b0;

        if ((s_axi_arsize != AXI_SIZE) ||
            (s_axi_arburst != INCR_BURST) ||
            ((s_axi_araddr % BYTE_LANES) != 0) ||
            (((s_axi_araddr >> BYTE_SHIFT) + s_axi_arlen)
                >= MEM_DEPTH)) begin

            ar_invalid = 1'b1;
        end
    end

    // Write FSM states
    localparam logic [1:0] W_IDLE = 2'b00;
    localparam logic [1:0] W_DATA = 2'b01;
    localparam logic [1:0] W_RESP = 2'b10;

    logic [1:0] wr_state;

    logic [ADDR_WIDTH-1:0] wr_addr_reg;
    logic [7:0] wr_len_reg;
    logic [7:0] wr_beat_count;
    logic [ID_WIDTH-1:0] wr_id_reg;
    logic wr_error_reg;

    integer i;

    // Read FSM states
    localparam R_IDLE = 1'b0;
    localparam R_DATA = 1'b1;

    logic rd_state;

    logic [ADDR_WIDTH-1:0] rd_addr_reg;
    logic [7:0] rd_len_reg;
    logic [7:0] rd_beat_count;
    logic [ID_WIDTH-1:0] rd_id_reg;
    logic rd_error_reg;

    // Ready signals
    assign s_axi_awready = (wr_state == W_IDLE);
    assign s_axi_wready  = (wr_state == W_DATA);
    assign s_axi_arready = (rd_state == R_IDLE);

   
    // WRITE FSM
    always @(posedge clk or negedge aresetn) begin

        if (!aresetn) begin

            wr_state <= W_IDLE;
            wr_addr_reg <= '0;
            wr_len_reg <= '0;
            wr_beat_count <= '0;
            wr_id_reg <= '0;
            wr_error_reg <= 1'b0;

            s_axi_bid <= '0;
            s_axi_bresp <= RESP_OKAY;
            s_axi_bvalid <= 1'b0;
        end
        else begin

            case (wr_state)

                // WRITE IDLE
                W_IDLE: begin
                   s_axi_bvalid <= 1'b0;
                    wr_beat_count <= 8'd0;

                    if (s_axi_awvalid && s_axi_awready) begin
                        wr_addr_reg <= s_axi_awaddr;
                        wr_len_reg <= s_axi_awlen;
                        wr_beat_count <= 8'd0;
                        wr_id_reg <= s_axi_awid;

                        // Capture address validation result
                        wr_error_reg <= aw_invalid;
                        wr_state <= W_DATA;
                    end
                end

                // WRITE DATA
                W_DATA: begin
                    if (s_axi_wvalid && s_axi_wready) begin

                        // Write data into memory
                        if (!wr_error_reg &&
                            ((wr_addr_reg >> BYTE_SHIFT) < MEM_DEPTH)) begin

                            for (i = 0; i < BYTE_LANES; i = i + 1) begin
                                if (s_axi_wstrb[i]) begin
                                    mem[wr_addr_reg >> BYTE_SHIFT]
                                        [8*i +: 8] <=
                                        s_axi_wdata[8*i +: 8];
                                end
                            end
                        end
                        else begin
                            wr_error_reg <= 1'b1;
                        end

                        // Check WLAST
                        if (s_axi_wlast !=
                            (wr_beat_count == wr_len_reg)) begin
                            wr_error_reg <= 1'b1;

                        end

                        // Final write beat
                        if (wr_beat_count == wr_len_reg) begin
                            s_axi_bid <= wr_id_reg;

                            // Include errors from the current beat
                            if (wr_error_reg ||
                                (s_axi_wlast != 1'b1) ||
                                (wr_addr_reg >> BYTE_SHIFT >= MEM_DEPTH)) begin
                                s_axi_bresp <= RESP_SLVERR;

                            end
                            else begin
                                s_axi_bresp <= RESP_OKAY;
                            end
                            s_axi_bvalid <= 1'b1;
                            wr_state <= W_RESP;
                        end
                        else begin
                            wr_beat_count <= wr_beat_count + 1'b1;

                            // Increment address for INCR burst
                            wr_addr_reg <= wr_addr_reg + BYTE_LANES;
                        end
                    end
                end

                // WRITE RESPONSE
                W_RESP: begin
                    if (s_axi_bvalid && s_axi_bready) begin
                        s_axi_bvalid <= 1'b0;
                        wr_error_reg <= 1'b0;
                        wr_state <= W_IDLE;
                    end
                end
                default: begin
                    wr_state <= W_IDLE;
                end
            endcase
        end
    end

    // READ FSM
    always @(posedge clk or negedge aresetn) begin
        if (!aresetn) begin

            rd_state <= R_IDLE;
            rd_addr_reg <= '0;
            rd_len_reg <= '0;
            rd_beat_count <= '0;
            rd_id_reg <= '0;
            rd_error_reg <= 1'b0;

            s_axi_rid <= '0;
            s_axi_rdata <= '0;
            s_axi_rresp <= RESP_OKAY;
            s_axi_rlast <= 1'b0;
            s_axi_rvalid <= 1'b0;
        end
        else begin

            case (rd_state)

                // READ IDLE
                R_IDLE: begin
                    s_axi_rvalid <= 1'b0;
                    s_axi_rlast <= 1'b0;
                    rd_beat_count <= 8'd0;

                    if (s_axi_arvalid && s_axi_arready) begin
                        rd_addr_reg <= s_axi_araddr;
                        rd_len_reg <= s_axi_arlen;
                        rd_beat_count <= 8'd0;
                        rd_id_reg <= s_axi_arid;
                        s_axi_rid <= s_axi_arid;

                        // Capture address validation
                        rd_error_reg <= ar_invalid;

                        // First read beat
                        if (!ar_invalid) begin
                            s_axi_rdata <=
                                mem[s_axi_araddr >> BYTE_SHIFT];
                            s_axi_rresp <= RESP_OKAY;
                        end
                        else begin
                            s_axi_rdata <= '0;
                            s_axi_rresp <= RESP_SLVERR;
                        end

                        s_axi_rlast <= (s_axi_arlen == 8'd0);
                        s_axi_rvalid <= 1'b1;
                        rd_state <= R_DATA;
                    end
                end

                // READ DATA
                R_DATA: begin
                    if (s_axi_rvalid && s_axi_rready) begin

                        // Final read beat
                        if (rd_beat_count == rd_len_reg) begin
                            s_axi_rvalid <= 1'b0;
                            s_axi_rlast <= 1'b0;
                            rd_state <= R_IDLE;
                        end
                        else begin
                            rd_beat_count <= rd_beat_count + 1'b1;

                            // Increment address
                            rd_addr_reg <= rd_addr_reg + BYTE_LANES;

                            // Prepare next read beat
                            if (!rd_error_reg) begin
                                s_axi_rdata <= mem[(rd_addr_reg + BYTE_LANES) >> BYTE_SHIFT];
                                s_axi_rresp <= RESP_OKAY;

                            end
                            else begin
                                s_axi_rdata <= '0;
                                s_axi_rresp <= RESP_SLVERR;
                            end

                            // Assert RLAST for next final beat
                            s_axi_rlast <= (rd_beat_count + 1'b1 == rd_len_reg);
                        end
                    end
                end
                default: begin
                    rd_state <= R_IDLE;
                end
            endcase
        end
    end

    // PARAMETER CHECKS

    initial begin

        if (DATA_WIDTH < 8 || DATA_WIDTH % 8 != 0)
            $error("DATA_WIDTH must be a positive multiple of 8");

        if ((BYTE_LANES & (BYTE_LANES - 1)) != 0)
            $error("BYTE_LANES must be a power of 2");

        if (ADDR_WIDTH < 13)
            $error("ADDR_WIDTH must be at least 13");

        if (MEM_DEPTH <= 0)
            $error("MEM_DEPTH must be greater than zero");

    end
endmodule
