# Лабораторна робота №3 — SPI на ПЛІС (Verilog)

Кіях Андрій Романович, КІ-403, варіант 12: **SPI, Verilog**.

## Склад

| Файл | Призначення |
|---|---|
| `src/spi_master.v` | SPI Master: FSM, дільник частоти SCK, передавач (MOSI) і приймач (MISO), режими CPOL/CPHA 0–3 |
| `src/spi_slave.v` | SPI Slave: синхронізатори, виявлення фронтів SCK, прийом MOSI, відповідь на MISO |
| `src/spi_top.v` | Верхній рівень для синтезу: master + slave |
| `docs/fsm_master.png` | Діаграма станів master (S_IDLE → S_SETUP → S_XFER → S_HOLD → S_FINISH) |
| `docs/fsm_slave.png` | Логіка роботи slave |

## Параметри

* `DATA_W` — розрядність слова (8), MSB першим.
* `CLK_DIV` — тактів `clk` на півперіод SCK: `f(SCK) = f(clk) / (2·CLK_DIV)`; при 50 МГц і `CLK_DIV = 4` SCK = 6,25 МГц.

## Верифікація (етап 3)

| Файл | Призначення |
|---|---|
| `tb/tb_spi.v` | Тестбенч: CLK 50 МГц, RESET, тестові слова, slave як інший пристрій, незалежний монітор шини, самоперевірка |
| `sim/sim_log.txt` | Протокол симуляції: 16 передач у 4 режимах, 0 помилок |
| `sim/run_sim_activehdl.do` | Макрос для Active-HDL (`do .../lab3/sim/run_sim_activehdl.do`) |
| `docs/wave_*.png` | Осцилограми: увесь тест і по одній передачі в кожному режимі |

Запуск в Icarus Verilog:

```
iverilog -g2005 -o sim tb/tb_spi.v src/spi_master.v src/spi_slave.v && vvp sim
```

Результат: `TEST PASSED: 16 transfers, 0 errors`.
