# gcd: 50 MHz. Each port gets a fifth of the period for the logic outside.
create_clock -name clk -period 20 [get_ports clk]
set_clock_transition 0.2 [get_clocks clk]
set_input_delay  4 -clock clk [get_ports {start a_i[*] b_i[*]}]
set_output_delay 4 -clock clk [get_ports {result_o[*] done_o busy_o}]
set_false_path -from [get_ports rst_n]
set_load 0.05 [get_ports {result_o[*] done_o busy_o}]
