// ============================================================================
// spi_master.v - SPI Master (передавач Tx + приймач Rx), ЛР3 АПКС, варіант 12
// Автор: Кіях А. Р., КІ-403
//
// Master генерує тактовий сигнал SCK з системного CLK, керує лінією вибору
// SS_N і повнодуплексно обмінюється словом DATA_W біт (старший біт першим):
//   * Tx: слово tx_data послідовно видається на лінію MOSI;
//   * Rx: біти з лінії MISO збираються в rx_data.
// Режим SPI задається входами cpol/cpha (режими 0..3):
//   CPOL - рівень SCK у стані спокою;
//   CPHA = 0 - дані фіксуються на передньому фронті SCK, змінюються на задньому;
//   CPHA = 1 - дані змінюються на передньому фронті, фіксуються на задньому.
// Частота SCK = f(clk) / (2 * CLK_DIV).
// ============================================================================
`timescale 1ns / 1ps

module spi_master #(
    parameter integer DATA_W  = 8,   // розрядність слова
    parameter integer CLK_DIV = 4    // кількість тактів clk на півперіод SCK (>= 2)
) (
    input  wire              clk,      // системний тактовий сигнал
    input  wire              rst_n,    // асинхронне скидання, активний 0
    // --- інтерфейс користувача ---
    input  wire              start,    // імпульс запуску обміну (1 такт)
    input  wire              cpol,     // полярність SCK
    input  wire              cpha,     // фаза SCK
    input  wire [DATA_W-1:0] tx_data,  // слово для передачі (фіксується по start)
    output reg  [DATA_W-1:0] rx_data,  // прийняте слово (дійсне після done)
    output wire              busy,     // 1 - іде обмін
    output reg               done,     // імпульс 1 такт - обмін завершено
    // --- лінії SPI ---
    output reg               sck,      // тактовий сигнал SPI
    output wire              mosi,     // Master Out Slave In
    input  wire              miso,     // Master In Slave Out
    output reg               ss_n      // вибір slave, активний 0
);

    // ---------------- стани скінченного автомата (FSM) ----------------
    localparam [2:0] S_IDLE   = 3'd0,  // очікування start, SS_N = 1
                     S_SETUP  = 3'd1,  // SS_N = 0, витримка півперіоду перед 1-м фронтом
                     S_XFER   = 3'd2,  // генерація 2*DATA_W фронтів SCK, зсув/вибірка
                     S_HOLD   = 3'd3,  // витримка півперіоду після останнього фронту
                     S_FINISH = 3'd4;  // SS_N = 1, видача rx_data і done

    localparam integer EDGES = 2 * DATA_W;              // фронтів SCK за слово
    localparam integer DIV_W = (CLK_DIV > 1) ? $clog2(CLK_DIV) : 1;
    localparam integer CNT_W = $clog2(EDGES + 1);

    reg [2:0]        state;
    reg [DIV_W-1:0]  div_cnt;   // дільник частоти: лічильник тактів півперіоду
    reg [CNT_W-1:0]  edge_cnt;  // номер чергового фронту SCK (0..EDGES-1)
    reg [DATA_W-1:0] tx_shift;  // зсувний регістр передавача
    reg [DATA_W-1:0] rx_shift;  // зсувний регістр приймача
    reg              mode_cpol, mode_cpha;  // режим, зафіксований на час обміну

    wire half_tick   = (div_cnt == CLK_DIV - 1);   // кінець півперіоду SCK
    // парні фронти (0,2,..) - передні (leading), непарні - задні (trailing)
    wire sample_edge = (edge_cnt[0] == mode_cpha); // фронт вибірки MISO
    wire last_edge   = (edge_cnt == EDGES - 1);

    assign busy = (state != S_IDLE);
    assign mosi = ss_n ? 1'b0 : tx_shift[DATA_W-1]; // MSB first

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state     <= S_IDLE;
            div_cnt   <= 0;
            edge_cnt  <= 0;
            tx_shift  <= 0;
            rx_shift  <= 0;
            rx_data   <= 0;
            done      <= 1'b0;
            sck       <= 1'b0;
            ss_n      <= 1'b1;
            mode_cpol <= 1'b0;
            mode_cpha <= 1'b0;
        end else begin
            done <= 1'b0;
            case (state)
            // ---------------------------------------------------------------
            S_IDLE: begin
                ss_n <= 1'b1;
                sck  <= cpol;                   // SCK у стані спокою = CPOL
                if (start) begin
                    mode_cpol <= cpol;
                    mode_cpha <= cpha;
                    tx_shift  <= tx_data;       // MSB одразу на MOSI (потрібно для CPHA=0)
                    rx_shift  <= 0;
                    div_cnt   <= 0;
                    edge_cnt  <= 0;
                    ss_n      <= 1'b0;
                    state     <= S_SETUP;
                end
            end
            // ---------------------------------------------------------------
            S_SETUP: begin                      // час встановлення після SS_N=0
                if (half_tick) begin
                    div_cnt <= 0;
                    state   <= S_XFER;
                end else
                    div_cnt <= div_cnt + 1'b1;
            end
            // ---------------------------------------------------------------
            S_XFER: begin
                if (half_tick) begin
                    div_cnt <= 0;
                    sck     <= ~sck;            // черговий фронт SCK
                    if (sample_edge)            // Rx: вибірка MISO
                        rx_shift <= {rx_shift[DATA_W-2:0], miso};
                    else if (edge_cnt != 0 && !last_edge)  // Tx: наступний біт на MOSI
                        tx_shift <= {tx_shift[DATA_W-2:0], 1'b0};
                    if (last_edge) begin
                        edge_cnt <= 0;
                        state    <= S_HOLD;
                    end else
                        edge_cnt <= edge_cnt + 1'b1;
                end else
                    div_cnt <= div_cnt + 1'b1;
            end
            // ---------------------------------------------------------------
            S_HOLD: begin                       // утримання даних після останнього фронту
                if (half_tick) begin
                    div_cnt <= 0;
                    state   <= S_FINISH;
                end else
                    div_cnt <= div_cnt + 1'b1;
            end
            // ---------------------------------------------------------------
            S_FINISH: begin
                ss_n    <= 1'b1;
                rx_data <= rx_shift;
                done    <= 1'b1;
                state   <= S_IDLE;
            end
            default: state <= S_IDLE;
            endcase
        end
    end

endmodule
