// ============================================================================
// spi_slave.v - SPI Slave (приймач Rx + передавач Tx), ЛР3 АПКС, варіант 12
// Автор: Кіях А. Р., КІ-403
//
// Синхронний до системного CLK slave: лінії SCK, SS_N, MOSI проходять через
// двоступеневі синхронізатори, фронти SCK виявляються за зміною рівня.
//   * Rx: біти MOSI збираються в rx_data, по завершенні слова - імпульс rx_valid;
//   * Tx: слово tx_data (фіксується при SS_N=0) видається на MISO, MSB першим.
// Вимога: f(clk) >= 8 * f(SCK) (з урахуванням затримки синхронізатора).
// MISO у z-стані, коли slave не вибраний.
// ============================================================================
`timescale 1ns / 1ps

module spi_slave #(
    parameter integer DATA_W = 8
) (
    input  wire              clk,       // системний тактовий сигнал
    input  wire              rst_n,     // асинхронне скидання, активний 0
    input  wire              cpol,      // режим SPI: полярність
    input  wire              cpha,      // режим SPI: фаза
    input  wire [DATA_W-1:0] tx_data,   // відповідь master-у
    output reg  [DATA_W-1:0] rx_data,   // прийняте слово
    output reg               rx_valid,  // імпульс 1 такт - слово прийнято
    // --- лінії SPI ---
    input  wire              sck,
    input  wire              ss_n,
    input  wire              mosi,
    output wire              miso
);

    localparam integer CNT_W = $clog2(DATA_W + 1);

    // ---------------- синхронізатори вхідних ліній ----------------
    reg [2:0] sck_sync, ss_sync;
    reg [1:0] mosi_sync;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sck_sync  <= 3'b000;
            ss_sync   <= 3'b111;
            mosi_sync <= 2'b00;
        end else begin
            sck_sync  <= {sck_sync[1:0], sck};
            ss_sync   <= {ss_sync[1:0], ss_n};
            mosi_sync <= {mosi_sync[0], mosi};
        end
    end

    wire sck_rise  = (sck_sync[2:1] == 2'b01);
    wire sck_fall  = (sck_sync[2:1] == 2'b10);
    wire ss_active = ~ss_sync[1];
    wire ss_start  = (ss_sync[2:1] == 2'b10);           // спад SS_N - початок кадру
    // передній фронт: CPOL=0 - зростання, CPOL=1 - спад
    wire lead_edge  = cpol ? sck_fall : sck_rise;
    wire trail_edge = cpol ? sck_rise : sck_fall;
    wire sample_edge = cpha ? trail_edge : lead_edge;   // фронт вибірки MOSI
    wire shift_edge  = cpha ? lead_edge  : trail_edge;  // фронт зміни MISO

    reg [DATA_W-1:0] rx_shift, tx_shift;
    reg [CNT_W-1:0]  bit_cnt;               // кількість прийнятих біт

    assign miso = ss_n ? 1'bz : tx_shift[DATA_W-1];

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_shift <= 0;
            tx_shift <= 0;
            rx_data  <= 0;
            rx_valid <= 1'b0;
            bit_cnt  <= 0;
        end else begin
            rx_valid <= 1'b0;
            if (ss_start) begin                        // новий кадр
                tx_shift <= tx_data;                   // MSB на MISO
                bit_cnt  <= 0;
            end else if (ss_active) begin
                if (sample_edge) begin                 // Rx: вибірка MOSI
                    rx_shift <= {rx_shift[DATA_W-2:0], mosi_sync[1]};
                    bit_cnt  <= bit_cnt + 1'b1;
                    if (bit_cnt == DATA_W - 1) begin
                        rx_data  <= {rx_shift[DATA_W-2:0], mosi_sync[1]};
                        rx_valid <= 1'b1;
                    end
                end else if (shift_edge && bit_cnt != 0 && bit_cnt != DATA_W)
                    tx_shift <= {tx_shift[DATA_W-2:0], 1'b0};   // Tx: наступний біт
            end
        end
    end

endmodule
