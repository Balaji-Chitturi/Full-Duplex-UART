/**
 * uart_tx.sv — UART Transmitter
 * ─────────────────────────────────────────────────────────────────────────────
 * Serializes an 8-bit byte onto tx_out using 8N1 framing:
 *   [START=0][D0][D1][D2][D3][D4][D5][D6][D7][STOP=1]
 *
 * Timing: each bit lasts exactly baud_div clock cycles.
 * baud_div = clk_freq / baud_rate   (e.g. 50 MHz / 115200 ≈ 434)
 *
 * Interface:
 *   tx_valid  — strobe: latch tx_data this cycle
 *   tx_ready  — high when idle; goes low while transmitting
 *   tx_out    — serial output line (idle = 1)
 * ─────────────────────────────────────────────────────────────────────────────
 */

module uart_tx (
  input  logic        clk,
  input  logic        rst_n,

  // CPU interface
  input  logic [7:0]  tx_data,
  input  logic        tx_valid,
  output logic        tx_ready,
  output logic        tx_out,

  // Baud configuration
  input  logic [15:0] baud_div
);

  typedef enum logic [1:0] {
    TX_IDLE  = 2'd0,
    TX_START = 2'd1,
    TX_DATA  = 2'd2,
    TX_STOP  = 2'd3
  } state_t;

  state_t      state;
  logic [15:0] baud_cnt;
  logic [2:0]  bit_cnt;
  logic [7:0]  shift;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state    <= TX_IDLE;
      baud_cnt <= '0;
      bit_cnt  <= '0;
      shift    <= '0;
      tx_out   <= 1'b1;
      tx_ready <= 1'b1;
    end else begin
      case (state)
        TX_IDLE: begin
          tx_out   <= 1'b1;
          tx_ready <= 1'b1;
          if (tx_valid) begin
            shift    <= tx_data;
            baud_cnt <= baud_div - 1;
            tx_ready <= 1'b0;
            state    <= TX_START;
          end
        end

        TX_START: begin
          tx_out <= 1'b0;   // Start bit
          if (baud_cnt == 0) begin
            baud_cnt <= baud_div - 1;
            bit_cnt  <= 3'd0;
            state    <= TX_DATA;
          end else baud_cnt <= baud_cnt - 1;
        end

        TX_DATA: begin
          tx_out <= shift[0];   // LSB first
          if (baud_cnt == 0) begin
            baud_cnt <= baud_div - 1;
            shift    <= {1'b0, shift[7:1]};
            if (bit_cnt == 3'd7) state <= TX_STOP;
            else                 bit_cnt <= bit_cnt + 1;
          end else baud_cnt <= baud_cnt - 1;
        end

        TX_STOP: begin
          tx_out <= 1'b1;   // Stop bit
          if (baud_cnt == 0) begin
            state    <= TX_IDLE;
            tx_ready <= 1'b1;
          end else baud_cnt <= baud_cnt - 1;
        end
      endcase
    end
  end

endmodule
