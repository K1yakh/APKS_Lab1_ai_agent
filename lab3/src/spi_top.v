// ============================================================================
// spi_top.v - верхній рівень для синтезу: master і slave на одному кристалі,
// з'єднані зовнішніми лініями SPI (для демонстрації на платі/синтезу).
// Автор: Кіях А. Р., КІ-403
// ============================================================================
`timescale 1ns / 1ps

module spi_top (
    input  wire       clk, rst_n, start, cpol, cpha,
    input  wire [7:0] m_tx, s_tx,
    output wire [7:0] m_rx, s_rx,
    output wire       busy, done, s_valid,
    output wire       sck, mosi, ss_n,
    input  wire       miso_in,      // лінія MISO з плати
    output wire       miso_out      // MISO від внутрішнього slave
);
    spi_master #(.DATA_W(8), .CLK_DIV(4)) u_master (
        .clk(clk), .rst_n(rst_n), .start(start), .cpol(cpol), .cpha(cpha),
        .tx_data(m_tx), .rx_data(m_rx), .busy(busy), .done(done),
        .sck(sck), .mosi(mosi), .miso(miso_in), .ss_n(ss_n));
    spi_slave #(.DATA_W(8)) u_slave (
        .clk(clk), .rst_n(rst_n), .cpol(cpol), .cpha(cpha),
        .tx_data(s_tx), .rx_data(s_rx), .rx_valid(s_valid),
        .sck(sck), .ss_n(ss_n), .mosi(mosi), .miso(miso_out));
endmodule
