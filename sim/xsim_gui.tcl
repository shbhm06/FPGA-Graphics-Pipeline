# xsim GUI mode: record every signal, show the testbench's top-level signals
# and the DUT ports, run to $finish, then leave the waveform open.
log_wave -recursive *
add_wave /*
catch { add_wave /*/dut }
run all
