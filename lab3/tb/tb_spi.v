// ============================================================================
// tb_spi.v - тестбенч SPI master + slave, ЛР3 АПКС, варіант 12
// Автор: Кіях А. Р., КІ-403
//
// Що перевіряється:
//   1) генерація CLK (50 МГц) і RESET;
//   2) подача тестових слів на вхід передавача master (Tx -> MOSI);
//   3) імітація іншого пристрою: slave відповідає своїми словами (MISO -> Rx);
//   4) незалежний монітор шини фіксує біти MOSI/MISO безпосередньо на
//      лініях за правилами режиму (CPOL/CPHA) і звіряє з очікуваними;
//   5) усі 4 режими SPI (0..3), по 4 слова в кожному.
// ============================================================================
`timescale 1ns / 1ps

module tb_spi;

    localparam integer DATA_W  = 8;
    localparam integer CLK_DIV = 4;          // SCK = 50 МГц / 8 = 6.25 МГц
    localparam real    T_CLK   = 20.0;       // 50 МГц

    // ---------------- сигнали ----------------
    reg               clk = 1'b0;
    reg               rst_n = 1'b0;
    reg               start = 1'b0;
    reg               cpol = 1'b0, cpha = 1'b0;
    reg  [DATA_W-1:0] m_tx = 0, s_tx = 0;
    wire [DATA_W-1:0] m_rx, s_rx;
    wire              m_busy, m_done, s_valid;
    wire              sck, mosi, miso, ss_n;

    // ---------------- тестовані модулі ----------------
    spi_master #(.DATA_W(DATA_W), .CLK_DIV(CLK_DIV)) u_master (
        .clk(clk), .rst_n(rst_n), .start(start), .cpol(cpol), .cpha(cpha),
        .tx_data(m_tx), .rx_data(m_rx), .busy(m_busy), .done(m_done),
        .sck(sck), .mosi(mosi), .miso(miso), .ss_n(ss_n));

    spi_slave #(.DATA_W(DATA_W)) u_slave (
        .clk(clk), .rst_n(rst_n), .cpol(cpol), .cpha(cpha),
        .tx_data(s_tx), .rx_data(s_rx), .rx_valid(s_valid),
        .sck(sck), .ss_n(ss_n), .mosi(mosi), .miso(miso));

    // ---------------- тактовий сигнал ----------------
    always #(T_CLK / 2) clk = ~clk;

    // ---------------- незалежний монітор шини ----------------
    // Фіксує біти на фронті вибірки: CPHA=0 - передній, CPHA=1 - задній фронт.
    reg [DATA_W-1:0] mon_mosi, mon_miso;
    integer          mon_bits;
    wire sck_mode = sck ^ cpol;              // 0->1 = передній фронт для будь-якого CPOL
    always @(negedge ss_n) begin mon_bits = 0; mon_mosi = 0; mon_miso = 0; end
    always @(sck_mode) if (!ss_n) begin
        if ((sck_mode == 1'b1 && !cpha) || (sck_mode == 1'b0 && cpha)) begin
            mon_mosi = {mon_mosi[DATA_W-2:0], mosi};
            mon_miso = {mon_miso[DATA_W-2:0], miso};
            mon_bits = mon_bits + 1;
        end
    end

    // ---------------- сценарій ----------------
    integer errors = 0, checks = 0, mode, k;
    reg [DATA_W-1:0] m_words [0:3];
    reg [DATA_W-1:0] s_words [0:3];
    reg              slave_got;

    always @(posedge clk) if (s_valid) slave_got <= 1'b1;

    task transfer(input [DATA_W-1:0] mw, input [DATA_W-1:0] sw);
        begin
            m_tx = mw; s_tx = sw; slave_got = 1'b0;
            @(posedge clk) start <= 1'b1;
            @(posedge clk) start <= 1'b0;
            @(posedge m_done);
            @(posedge clk);
            checks = checks + 1;
            if (m_rx !== sw || s_rx !== mw || !slave_got ||
                mon_mosi !== mw || mon_miso !== sw || mon_bits != DATA_W) begin
                errors = errors + 1;
                $display("[%0t] ERROR mode %0d: MOSI tx=%h mon=%h slave_rx=%h | MISO tx=%h mon=%h master_rx=%h bits=%0d",
                         $time, {cpol, cpha}, mw, mon_mosi, s_rx, sw, mon_miso, m_rx, mon_bits);
            end else
                $display("[%0t] OK    mode %0d: master->slave %h, slave->master %h",
                         $time, {cpol, cpha}, s_rx, m_rx);
            repeat (6) @(posedge clk);
        end
    endtask

    initial begin
        $dumpfile("tb_spi.vcd");
        $dumpvars(0, tb_spi);
        m_words[0] = 8'hA5; s_words[0] = 8'h5A;
        m_words[1] = 8'h3C; s_words[1] = 8'hC3;
        m_words[2] = 8'h81; s_words[2] = 8'h7E;
        m_words[3] = 8'h12; s_words[3] = 8'hED;
        // скидання
        repeat (5) @(posedge clk);
        rst_n = 1'b1;
        repeat (5) @(posedge clk);
        for (mode = 0; mode < 4; mode = mode + 1) begin
            {cpol, cpha} = mode[1:0];
            repeat (4) @(posedge clk);        // SCK переходить у новий рівень спокою
            for (k = 0; k < 4; k = k + 1)
                transfer(m_words[k], s_words[k]);
        end
        if (errors == 0)
            $display("TEST PASSED: %0d transfers, 0 errors", checks);
        else
            $display("TEST FAILED: %0d errors of %0d transfers", errors, checks);
        $finish;
    end

    // захист від зависання
    initial begin #2_000_000; $display("TIMEOUT"); $finish; end

endmodule
