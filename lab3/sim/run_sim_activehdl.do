# ============================================================================
# run_sim_activehdl.do - макрос Active-HDL для ЛР3 (SPI, Verilog, варіант 12)
# Запуск: у консолі Active-HDL (Console) ввести:
#   do <шлях до клону>/lab3/sim/run_sim_activehdl.do
# ============================================================================
set PRJ [file normalize [file dirname [info script]]/..]
workspace create "$PRJ/ahdl/spi_ws"
design create -a spi_lab3 "$PRJ/ahdl"
alog -dbg -v2k5 "$PRJ/src/spi_master.v" "$PRJ/src/spi_slave.v" "$PRJ/tb/tb_spi.v"
asim +access +r tb_spi
wave /tb_spi/clk /tb_spi/rst_n /tb_spi/cpol /tb_spi/cpha /tb_spi/start
wave -hex /tb_spi/m_tx
wave /tb_spi/ss_n /tb_spi/sck /tb_spi/mosi /tb_spi/miso
wave -hex /tb_spi/s_tx /tb_spi/s_rx
wave /tb_spi/s_valid
wave -hex /tb_spi/m_rx
wave /tb_spi/m_done
run -all
