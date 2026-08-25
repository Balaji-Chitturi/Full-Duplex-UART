/**
 * uart_tb.sv — Loopback Testbench for uart
 * ─────────────────────────────────────────────────────────────────────────────
 * Wires tx_out → rx_in. Every byte transmitted should be received correctly.
 * Uses a fast baud_div=10 so the simulation completes in microseconds.
 * ─────────────────────────────────────────────────────────────────────────────
 */

`timescale 1ns/1ps

module uart_tb;

  localparam logic [15:0] BAUD_DIV = 16'd10;

  logic        clk, rst_n;
  logic [7:0]  tx_data;
  logic        tx_valid, tx_ready, tx_out;
  logic [7:0]  rx_data;
  logic        rx_valid;

  logic rx_in_wire;
  assign /* rx_in = */ rx_in_wire = tx_out;  // Loopback

  uart dut (
    .clk      (clk),
    .rst_n    (rst_n),
    .tx_data  (tx_data),
    .tx_valid (tx_valid),
    .tx_ready (tx_ready),
    .tx_out   (tx_out),
    .rx_in    (rx_in_wire),
    .rx_data  (rx_data),
    .rx_valid (rx_valid),
    .baud_div (BAUD_DIV)
  );

  always #5 clk = ~clk;

  int pass_cnt = 0, fail_cnt = 0;
  logic [7:0] sent_q[$];

  // Monitor: check every rx_valid pulse
  always @(posedge clk) begin
    if (rx_valid) begin
      if (sent_q.size() == 0) begin

        $display("  FAIL  Unexpected rx_valid");
        fail_cnt++;
      end else begin
        logic [7:0] exp;
        exp = sent_q.pop_front();
        if (rx_data === exp) begin
          $display("  PASS  rx=0x%02h matches tx=0x%02h", rx_data, exp);
          pass_cnt++;
        end else begin
          $display("  FAIL  rx=0x%02h expected=0x%02h", rx_data, exp);
          fail_cnt++;
        end
      end
    end
  end

  task automatic send(input logic [7:0] data);
    wait (tx_ready);
    @(posedge clk); #1;
    tx_data  = data;
    tx_valid = 1;
    @(posedge clk); #1;
    tx_valid = 0;
    sent_q.push_back(data);
  endtask

  initial begin
    clk=0; rst_n=0; tx_valid=0; tx_data=0;
    // ── VCD waveform dump (generates waveform viewer data) ───────────────────
    $dumpfile("dump.vcd");
    $dumpvars(0, uart_tb);
    // ─────────────────────────────────────────────────────────────────────────
    $display("=== uart loopback testbench (baud_div=%0d) ===", BAUD_DIV);
    repeat(5) @(posedge clk); rst_n=1;

    $display("-- Basic bytes --");
    send(8'hA5);
    send(8'h00);
    send(8'hFF);

    $display("-- Sequential --");
    for (int i = 1; i <= 4; i++) send(8'(i));

    // Wait for all bytes to propagate (10 bits * BAUD_DIV * num_bytes extra)
    repeat(10 * BAUD_DIV * 10) @(posedge clk);

    if (sent_q.size() != 0)
      $display("  FAIL  %0d bytes never received", sent_q.size());

    $display("\n=== %0d passed, %0d failed ===", pass_cnt, fail_cnt);
    if (fail_cnt == 0) $display("PASS");
    else               $display("FAIL");
    $finish;
  end

endmodule
