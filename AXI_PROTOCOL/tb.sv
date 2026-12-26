// Code your testbench here
// or browse Examples

`timescale 1ns/1ps

module tb_axi4_top;

  parameter ADDR_WIDTH = 32;
  parameter DATA_WIDTH = 32;
  parameter ID_WIDTH   = 4;

  logic clk;
  logic aresetn;

  // User write interface
  logic init_write;
  logic [ADDR_WIDTH-1:0] wr_addr;
  logic [7:0] wr_len;
  logic [DATA_WIDTH-1:0] wr_data_in;
  logic wr_data_valid;
  logic wr_data_ready;
  logic wr_done;
  logic wr_error;

  // User read interface
  logic init_read;
  logic [ADDR_WIDTH-1:0] rd_addr;
  logic [7:0] rd_len;
  logic [DATA_WIDTH-1:0] rd_data_out;
  logic rd_data_valid;
  logic rd_data_ready;
  logic rd_done;
  logic rd_error;

  logic [DATA_WIDTH-1:0] expected_data [0:255];

  integer i;
  integer read_count;
  integer pass_count;
  integer fail_count;

  // =====================================
  // DUT
  // =====================================

  axi4_top #(
    .ADDR_WIDTH(ADDR_WIDTH),
    .DATA_WIDTH(DATA_WIDTH),
    .ID_WIDTH(ID_WIDTH),
    .MEM_DEPTH(256)
  ) dut (
    .clk(clk),
    .aresetn(aresetn),

    .init_write(init_write),
    .wr_addr(wr_addr),
    .wr_len(wr_len),
    .wr_data_in(wr_data_in),
    .wr_data_valid(wr_data_valid),
    .wr_data_ready(wr_data_ready),
    .wr_done(wr_done),
    .wr_error(wr_error),

    .init_read(init_read),
    .rd_addr(rd_addr),
    .rd_len(rd_len),
    .rd_data_out(rd_data_out),
    .rd_data_valid(rd_data_valid),
    .rd_data_ready(rd_data_ready),
    .rd_done(rd_done),
    .rd_error(rd_error)
  );

  // =====================================
  // CLOCK GENERATION
  // =====================================

  initial clk = 0;
  always #5 clk = ~clk;

  // =====================================
  // RESET
  // =====================================

  task reset_dut;
    begin
      aresetn = 0;

      init_write = 0;
      wr_addr = 0;
      wr_len = 0;
      wr_data_in = 0;
      wr_data_valid = 0;

      init_read = 0;
      rd_addr = 0;
      rd_len = 0;
      rd_data_ready = 0;

      pass_count = 0;
      fail_count = 0;

      repeat (5) @(negedge clk);

      aresetn = 1;

      repeat (2) @(negedge clk);

      $display("RESET COMPLETED");
    end
  endtask

  // =====================================
  // WRITE TRANSACTION
  // =====================================

  task write_burst(
    input [ADDR_WIDTH-1:0] address,
    input [7:0] length
  );

    integer beat;

    begin

      $display("\n--------------------------------");
      $display("WRITE TRANSACTION STARTED");
      $display("Address = %h, LEN = %0d", address, length);
      $display("--------------------------------");

      // Start write
      @(negedge clk);
      wr_addr = address;
      wr_len = length;
      init_write = 1;

      @(negedge clk);
      init_write = 0;

      // Send write data beats
      for (beat = 0; beat <= length; beat = beat + 1) begin

        @(negedge clk);

        wr_data_in = 32'h11110000 + beat;
        wr_data_valid = 1;

        // Wait until master accepts data
        do begin
          @(posedge clk);
        end while (wr_data_ready !== 1'b1);

        expected_data[(address >> 2) + beat] =
            32'h11110000 + beat;

        $display("WRITE BEAT %0d: DATA = %h",
                 beat, wr_data_in);

        @(negedge clk);
        wr_data_valid = 0;

      end

      // Wait for write completion
      wait (wr_done == 1'b1);

      if (wr_error == 1'b0) begin
        $display("WRITE PASS: Address = %h", address);
        pass_count = pass_count + 1;
      end
      else begin
        $error("WRITE ERROR: Address = %h", address);
        fail_count = fail_count + 1;
      end

      @(negedge clk);

    end
  endtask

  // =====================================
  // READ TRANSACTION
  // =====================================

  task read_burst(
    input [ADDR_WIDTH-1:0] address,
    input [7:0] length
  );

    integer beat;

    begin

      $display("\n--------------------------------");
      $display("READ TRANSACTION STARTED");
      $display("Address = %h, LEN = %0d", address, length);
      $display("--------------------------------");

      read_count = 0;

      // Start read
      @(negedge clk);
      rd_addr = address;
      rd_len = length;
      rd_data_ready = 1;
      init_read = 1;

      @(negedge clk);
      init_read = 0;

      // Receive read data
      while (read_count <= length) begin

        @(posedge clk);

        if (rd_data_valid && rd_data_ready) begin

          if (rd_data_out ===
              expected_data[(address >> 2) + read_count]) begin

            $display("READ BEAT %0d PASS: DATA = %h",
                     read_count, rd_data_out);

          end
          else begin

            $error("READ DATA MISMATCH at beat %0d: Expected=%h Actual=%h",
                   read_count,
                   expected_data[(address >> 2) + read_count],
                   rd_data_out);

            fail_count = fail_count + 1;

          end

          read_count = read_count + 1;

        end
      end

      wait (rd_done == 1'b1);

      if (rd_error == 1'b0) begin
        $display("READ TRANSACTION PASS");
        pass_count = pass_count + 1;
      end
      else begin
        $error("READ TRANSACTION ERROR");
        fail_count = fail_count + 1;
      end

      @(negedge clk);
      rd_data_ready = 0;

    end
  endtask

  // =====================================
  // MAIN TEST
  // =====================================

  initial begin

    $dumpfile("axi4_top.vcd");
    $dumpvars(0, tb_axi4_top);

    reset_dut();

    for (i = 0; i < 256; i = i + 1)
      expected_data[i] = 0;

    // TEST 1: Single beat write and read
    $display("\n========== TEST 1 ==========");

    write_burst(32'h00000000, 0);
    read_burst(32'h00000000, 0);

    // TEST 2: Four beat INCR burst
    $display("\n========== TEST 2 ==========");

    write_burst(32'h00000010, 3);
    read_burst(32'h00000010, 3);

    // TEST 3: Two beat INCR burst
    $display("\n========== TEST 3 ==========");

    write_burst(32'h00000020, 1);
    read_burst(32'h00000020, 1);

    // Final report
    $display("\n================================");
    $display("          TEST SUMMARY");
    $display("================================");
    $display("PASS COUNT = %0d", pass_count);
    $display("FAIL COUNT = %0d", fail_count);

    if (fail_count == 0)
      $display("ALL TESTS PASSED");
    else
      $display("SOME TESTS FAILED");

    #30;
    $finish;

  end

  // Timeout protection
  initial begin
    #100000;
    $fatal(1, "TESTBENCH TIMEOUT");
  end

endmodule
