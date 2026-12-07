# __TOP__ timing constraints. TODO: the real period and port lists.
create_clock -name clk -period 20 [get_ports clk]
set_clock_transition 0.2 [get_clocks clk]
set_input_delay  4 -clock clk [get_ports {d_i[*]}]
set_output_delay 4 -clock clk [get_ports {q_o[*]}]
set_false_path -from [get_ports rst_n]
