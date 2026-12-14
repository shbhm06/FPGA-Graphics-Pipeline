// ============================================================================
// tb_vga_timing.v : self-checking testbench for vga_timing
// ----------------------------------------------------------------------------
// Runs 2 full frames at 25 MHz and measures, from the outputs only:
//   * clocks between hsync falling edges        -> must be 800
//   * hsync low width                           -> must be 96 clocks
//   * lines between vsync falling edges         -> must be 525 (x 800 clocks)
//   * vsync low width                           -> must be 2 lines = 1600 clks
//   * visible pixels per frame                  -> must be 640*480 = 307200
// Prints PASS / FAIL. Open in the GUI (run_sim.bat tb_vga_timing gui) to look
// at hsync/vsync/active/x/y in the waveform viewer.
// ============================================================================
`timescale 1ns / 1ps
module tb_vga_timing;

    reg clk = 1'b0;
    reg rst = 1'b1;
    always #20 clk = ~clk;          // 40 ns period = 25 MHz

    wire [9:0] x, y;
    wire hsync, vsync, active, frame_start;

    vga_timing dut (
        .clk(clk), .rst(rst),
        .x(x), .y(y),
        .hsync(hsync), .vsync(vsync),
        .active(active), .frame_start(frame_start)
    );

    // ---- measurement ---------------------------------------------------------
    integer cyc = 0;
    integer last_hs_fall = -1, last_vs_fall = -1;
    integer hs_low_start = 0,  vs_low_start = 0;
    integer active_cnt = 0;
    integer frames = 0;
    integer errors = 0;
    integer hs_checks = 0, vs_checks = 0;
    reg hsync_q = 1'b1, vsync_q = 1'b1;

    always @(posedge clk) if (!rst) begin
        cyc <= cyc + 1;
        hsync_q <= hsync;
        vsync_q <= vsync;

        // hsync falling edge: period check
        if (hsync_q && !hsync) begin
            if (last_hs_fall >= 0 && (cyc - last_hs_fall) != 800) begin
                $display("ERROR: hsync period %0d, expected 800", cyc - last_hs_fall);
                errors = errors + 1;
            end
            last_hs_fall = cyc;
            hs_low_start = cyc;
            hs_checks = hs_checks + 1;
        end
        // hsync rising edge: width check
        if (!hsync_q && hsync && (cyc - hs_low_start) != 96) begin
            $display("ERROR: hsync width %0d, expected 96", cyc - hs_low_start);
            errors = errors + 1;
        end

        // vsync falling edge: period check
        if (vsync_q && !vsync) begin
            if (last_vs_fall >= 0 && (cyc - last_vs_fall) != 800*525) begin
                $display("ERROR: vsync period %0d, expected %0d", cyc - last_vs_fall, 800*525);
                errors = errors + 1;
            end
            last_vs_fall = cyc;
            vs_low_start = cyc;
            vs_checks = vs_checks + 1;
        end
        if (!vsync_q && vsync && (cyc - vs_low_start) != 2*800) begin
            $display("ERROR: vsync width %0d, expected 1600", cyc - vs_low_start);
            errors = errors + 1;
        end

        // visible pixels, counted per frame
        if (frame_start) begin
            if (frames > 0 && active_cnt != 640*480) begin
                $display("ERROR: %0d visible pixels in frame, expected 307200", active_cnt);
                errors = errors + 1;
            end
            active_cnt = active ? 1 : 0;
            frames = frames + 1;
        end else if (active) begin
            active_cnt = active_cnt + 1;
        end
    end

    initial begin
        repeat (4) @(posedge clk);
        rst <= 1'b0;

        // two full frames, plus a line so the last frame_start is seen
        repeat (2*800*525 + 800) @(posedge clk);

        if (hs_checks < 1000 || vs_checks < 2 || frames < 3) begin
            $display("ERROR: too few edges seen (hs=%0d vs=%0d frames=%0d)",
                     hs_checks, vs_checks, frames);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("PASS: tb_vga_timing  (%0d lines, %0d frames checked)", hs_checks, frames-1);
        else
            $display("FAIL: tb_vga_timing  (%0d errors)", errors);
        $finish;
    end

endmodule
