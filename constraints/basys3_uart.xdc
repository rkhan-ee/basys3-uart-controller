## Clock signal (100 MHz oscillator on Basys 3)
set_property -dict { PACKAGE_PIN W5   IOSTANDARD LVCMOS33 } [get_ports clk]
create_clock -add -name sys_clk_pin -period 10.000 -waveform {0 5} [get_ports clk]

## Reset button (BTNC, active-high)
set_property -dict { PACKAGE_PIN U18  IOSTANDARD LVCMOS33 } [get_ports rst]

## USB-UART bridge (verify against Digilent's Basys3_Master.xdc)
set_property -dict { PACKAGE_PIN B18  IOSTANDARD LVCMOS33 } [get_ports rx]
set_property -dict { PACKAGE_PIN A18  IOSTANDARD LVCMOS33 } [get_ports tx]

## LED 0 (command toggle output)
set_property -dict { PACKAGE_PIN U16  IOSTANDARD LVCMOS33 } [get_ports led]

## Status / debug outputs on LEDs 1-5 (verify against Digilent's Basys3_Master.xdc)
set_property -dict { PACKAGE_PIN E19  IOSTANDARD LVCMOS33 } [get_ports tx_busy]
set_property -dict { PACKAGE_PIN U19  IOSTANDARD LVCMOS33 } [get_ports fifo_full]
set_property -dict { PACKAGE_PIN V19  IOSTANDARD LVCMOS33 } [get_ports fifo_empty]
set_property -dict { PACKAGE_PIN W18  IOSTANDARD LVCMOS33 } [get_ports fifo_overflow]
set_property -dict { PACKAGE_PIN U15  IOSTANDARD LVCMOS33 } [get_ports fifo_underflow]