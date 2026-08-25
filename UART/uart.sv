/**
 * uart.sv — Full-Duplex UART Top Level
 * ─────────────────────────────────────────────────────────────────────────────
 * Wraps uart_tx and uart_rx, sharing the baud_div configuration input.
 * Both TX and RX are fully independent — they can operate simultaneously.
 * ─────────────────────────────────────────────────────────────────────────────
 */
// Added sample code to get you started. Feel free to modify as needed!

module uart (
  input  logic        clk,
  input  logic        rst_n,

  // ── TX ────────────────────────────────────────────────────────────────────
  input  logic [7:0]  tx_data,
  input  logic        tx_valid,
  output logic        tx_ready,
  output logic        tx_out,

  // ── RX ────────────────────────────────────────────────────────────────────
  input  logic        rx_in,
  output logic [7:0]  rx_data,
  output logic        rx_valid,

  // ── Shared baud configuration ─────────────────────────────────────────────
  // baud_div = clk_freq / baud_rate
  // Example: 50 MHz clock, 115200 baud → baud_div = 434
  input  logic [15:0] baud_div
);

  uart_tx u_tx (
    .clk      (clk),
    .rst_n    (rst_n),
    .tx_data  (tx_data),
    .tx_valid (tx_valid),
    .tx_ready (tx_ready),
    .tx_out   (tx_out),
    .baud_div (baud_div)
  );

  uart_rx u_rx (
    .clk      (clk),
    .rst_n    (rst_n),
    .rx_in    (rx_in),
    .rx_data  (rx_data),
    .rx_valid (rx_valid),
    .baud_div (baud_div)
  );

endmodule
