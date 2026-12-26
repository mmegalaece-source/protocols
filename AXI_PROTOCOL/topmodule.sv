`include "axi_master.sv"
`include "axi_slave.sv"
module axi4_top #(
    parameter ADDR_WIDTH = 32,
    parameter DATA_WIDTH = 32,
    parameter ID_WIDTH   = 4,
    parameter MEM_DEPTH  = 256
)(
    input logic clk,
    input logic aresetn,

    // User write interface
    input logic init_write,
    input logic [ADDR_WIDTH-1:0] wr_addr,
    input logic [7:0] wr_len,
    input logic [DATA_WIDTH-1:0] wr_data_in,
    input logic wr_data_valid,
    output logic wr_data_ready,
    output logic wr_done,
    output logic wr_error,

    // User read interface
    input logic init_read,
    input logic [ADDR_WIDTH-1:0] rd_addr,
    input logic [7:0] rd_len,
    output logic [DATA_WIDTH-1:0] rd_data_out,
    output logic rd_data_valid,
    input logic rd_data_ready,
    output logic rd_done,
    output logic rd_error
);

    // =========================================
    // AXI WRITE ADDRESS CHANNEL
    // =========================================

    logic [ID_WIDTH-1:0] m_axi_awid;
    logic [ADDR_WIDTH-1:0] m_axi_awaddr;
  logic [7:0] m_axi_awlen;
    logic [2:0] m_axi_awsize;
    logic [1:0] m_axi_awburst;
    logic m_axi_awvalid;
    logic m_axi_awready;

    // =========================================
    // AXI WRITE DATA CHANNEL
    // =========================================

    logic [DATA_WIDTH-1:0] m_axi_wdata;
    logic [DATA_WIDTH/8-1:0] m_axi_wstrb;
    logic m_axi_wlast;
    logic m_axi_wvalid;
    logic m_axi_wready;

    // =========================================
    // AXI WRITE RESPONSE CHANNEL
    // =========================================

    logic [ID_WIDTH-1:0] m_axi_bid;
    logic [1:0] m_axi_bresp;
    logic m_axi_bvalid;
    logic m_axi_bready;

    // =========================================
    // AXI READ ADDRESS CHANNEL
    // =========================================

    logic [ID_WIDTH-1:0] m_axi_arid;
    logic [ADDR_WIDTH-1:0] m_axi_araddr;
    logic [7:0] m_axi_arlen;
    logic [2:0] m_axi_arsize;
    logic [1:0] m_axi_arburst;
    logic m_axi_arvalid;
    logic m_axi_arready;

    // =========================================
    // AXI READ DATA CHANNEL
    // =========================================

    logic [ID_WIDTH-1:0] m_axi_rid;
    logic [DATA_WIDTH-1:0] m_axi_rdata;
    logic [1:0] m_axi_rresp;
    logic m_axi_rlast;
    logic m_axi_rvalid;
    logic m_axi_rready;


    // =========================================
    // AXI MASTER INSTANCE
    // =========================================

    axi_master #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH),
        .ID_WIDTH(ID_WIDTH)
    ) master_inst (

        .clk(clk),
        .aresetn(aresetn),

        // User write interface
        .init_write(init_write),
        .wr_addr(wr_addr),
        .wr_len(wr_len),
        .wr_data_in(wr_data_in),
        .wr_data_valid(wr_data_valid),
        .wr_data_ready(wr_data_ready),
        .wr_done(wr_done),
        .wr_error(wr_error),

        // User read interface
        .init_read(init_read),
        .rd_addr(rd_addr),
        .rd_len(rd_len),
        .rd_data_out(rd_data_out),
        .rd_data_valid(rd_data_valid),
        .rd_data_ready(rd_data_ready),
        .rd_done(rd_done),
        .rd_error(rd_error),

        // AW channel
        .m_axi_awid(m_axi_awid),
        .m_axi_awaddr(m_axi_awaddr),
      .m_axi_awlen(m_axi_awlen),
        .m_axi_awsize(m_axi_awsize),
        .m_axi_awburst(m_axi_awburst),
        .m_axi_awvalid(m_axi_awvalid),
        .m_axi_awready(m_axi_awready),

        // W channel
        .m_axi_wdata(m_axi_wdata),
        .m_axi_wstrb(m_axi_wstrb),
        .m_axi_wlast(m_axi_wlast),
        .m_axi_wvalid(m_axi_wvalid),
        .m_axi_wready(m_axi_wready),

        // B channel
        .m_axi_bid(m_axi_bid),
        .m_axi_bresp(m_axi_bresp),
        .m_axi_bvalid(m_axi_bvalid),
        .m_axi_bready(m_axi_bready),

        // AR channel
        .m_axi_arid(m_axi_arid),
        .m_axi_araddr(m_axi_araddr),
        .m_axi_arlen(m_axi_arlen),
        .m_axi_arsize(m_axi_arsize),
        .m_axi_arburst(m_axi_arburst),
        .m_axi_arvalid(m_axi_arvalid),
        .m_axi_arready(m_axi_arready),

        // R channel
        .m_axi_rid(m_axi_rid),
        .m_axi_rdata(m_axi_rdata),
        .m_axi_rresp(m_axi_rresp),
        .m_axi_rlast(m_axi_rlast),
        .m_axi_rvalid(m_axi_rvalid),
        .m_axi_rready(m_axi_rready)
    );


    // =========================================
    // AXI SLAVE INSTANCE
    // =========================================

    axi_slave #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH),
        .ID_WIDTH(ID_WIDTH),
        .MEM_DEPTH(MEM_DEPTH)
    ) slave_inst (

        .clk(clk),
        .aresetn(aresetn),

        // AW channel
        .s_axi_awid(m_axi_awid),
        .s_axi_awaddr(m_axi_awaddr),
      .s_axi_awlen(m_axi_awlen),
        .s_axi_awsize(m_axi_awsize),
        .s_axi_awburst(m_axi_awburst),
        .s_axi_awvalid(m_axi_awvalid),
        .s_axi_awready(m_axi_awready),

        // W channel
        .s_axi_wdata(m_axi_wdata),
        .s_axi_wstrb(m_axi_wstrb),
        .s_axi_wlast(m_axi_wlast),
        .s_axi_wvalid(m_axi_wvalid),
        .s_axi_wready(m_axi_wready),

        // B channel
        .s_axi_bid(m_axi_bid),
        .s_axi_bresp(m_axi_bresp),
        .s_axi_bvalid(m_axi_bvalid),
        .s_axi_bready(m_axi_bready),

        // AR channel
        .s_axi_arid(m_axi_arid),
        .s_axi_araddr(m_axi_araddr),
        .s_axi_arlen(m_axi_arlen),
        .s_axi_arsize(m_axi_arsize),
        .s_axi_arburst(m_axi_arburst),
        .s_axi_arvalid(m_axi_arvalid),
        .s_axi_arready(m_axi_arready),

        // R channel
        .s_axi_rid(m_axi_rid),
        .s_axi_rdata(m_axi_rdata),
        .s_axi_rresp(m_axi_rresp),
        .s_axi_rlast(m_axi_rlast),
        .s_axi_rvalid(m_axi_rvalid),
        .s_axi_rready(m_axi_rready)
    );

endmodule
