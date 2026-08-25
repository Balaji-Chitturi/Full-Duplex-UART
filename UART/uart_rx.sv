/**
 * uart_rx.sv — UART Receiver
 * ─────────────────────────────────────────────────────────────────────────────
 * Deserializes a UART stream into bytes using 8N1 framing.
 *
 * Key design decisions:
 *   1. rx_in passes through a 2-FF metastability synchronizer before use.
 *   2. The receiver samples in the middle of each bit period (baud_div/2
 *      after the start edge, then every baud_div cycles) to maximize margin.
 *   3. False start detection: if rx_in is high at the sample point for the
 *      start bit, the pulse was a glitch — return to IDLE immediately.
 *   4. Framing error: if the stop bit sample is low, the byte is silently
 *      discarded (no rx_valid pulse).
 *
 * rx_valid is a one-cycle pulse coinciding with valid rx_data.
 * ─────────────────────────────────────────────────────────────────────────────
 */

module uart_rx (
  input  logic        clk,
  input  logic        rst_n,

  // Serial input
  input  logic        rx_in,

  // CPU interface
  output logic [7:0]  rx_data,
  output logic        rx_valid,

  // Baud configuration (same as uart_tx)
  input  logic [15:0] baud_div
);

  typedef enum logic [1:0] {
    RX_IDLE  = 2'd0,
    RX_START = 2'd1,
    RX_DATA  = 2'd2,
    RX_STOP  = 2'd3
  } state_t;

  // ── 2-FF synchronizer ─────────────────────────────────────────────────────
  logic rx_s1, rx_s2;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin rx_s1 <= 1'b1; rx_s2 <= 1'b1; end
    else        begin rx_s1 <= rx_in; rx_s2 <= rx_s1; end
  end

  // ── State machine ─────────────────────────────────────────────────────────
  state_t      state;
  logic [15:0] baud_cnt;
  logic [2:0]  bit_cnt;
  logic [7:0]  shift;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state    <= RX_IDLE;
      baud_cnt <= '0;
      bit_cnt  <= '0;
      shift    <= '0;
      rx_data  <= '0;
      rx_valid <= 1'b0;
    end else begin
      rx_valid <= 1'b0;  // Default: no pulse

      case (state)
        RX_IDLE: begin
          if (!rx_s2) begin
            // Falling edge detected — sample midpoint of start bit
            baud_cnt <= (baud_div >> 1) - 1;
            state    <= RX_START;
          end
        end

        RX_START: begin
          if (baud_cnt == 0) begin
            if (!rx_s2) begin
              // Confirmed start bit — begin receiving data
              baud_cnt <= baud_div - 1;
              bit_cnt  <= 3'd0;
              state    <= RX_DATA;
            end else state <= RX_IDLE;  // Glitch — abort
          end else baud_cnt <= baud_cnt - 1;
        end

        RX_DATA: begin
          if (baud_cnt == 0) begin
            baud_cnt <= baud_div - 1;
            shift    <= {rx_s2, shift[7:1]};  // Shift in LSB first
            if (bit_cnt == 3'd7) state <= RX_STOP;
            else                 bit_cnt <= bit_cnt + 1;
          end else baud_cnt <= baud_cnt - 1;
        end

        RX_STOP: begin
          if (baud_cnt == 0) begin
            if (rx_s2) begin  // Valid stop bit = 1
              rx_data  <= shift;
              rx_valid <= 1'b1;
            end
            // Framing error (stop = 0): drop byte silently
            state <= RX_IDLE;
          end else baud_cnt <= baud_cnt - 1;
        end
      endcase
    end
  end

endmodule
