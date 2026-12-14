// ============================================================================
// tb_gfx_top.v : "virtual monitor" for the whole pipeline
// ----------------------------------------------------------------------------
// Runs gfx_top at 25 MHz and captures one whole 640x480 frame straight from
// the VGA pins (sampling RGB whenever vga_de is high), then writes it to
// sim/out/frame_vga.ppm. That image is what a real monitor would show.
//
// Also checks that the colour pins are black during blanking.
// ============================================================================
`timescale 1ns / 1ps
module tb_gfx_top;

    reg clk = 1'b0;
    reg rst = 1'b1;
    always #20 clk = ~clk;          // 25 MHz pixel clock

    wire [3:0] r, g, b;
    wire hs, vs, de, pattern_done;

    gfx_top dut (
        .clk(clk), .rst(rst),
        .vga_r(r), .vga_g(g), .vga_b(b),
        .vga_hs(hs), .vga_vs(vs), .vga_de(de),
        .pattern_done(pattern_done)
    );

    integer fd, n, errors;

    // colour must be black whenever DE is low
    always @(posedge clk) if (!rst && !de && {r, g, b} !== 12'h000) begin
        $display("ERROR: colour %h during blanking at %0t", {r, g, b}, $time);
        errors = errors + 1;
    end

    initial begin
        $timeformat(-9, 0, " ns", 0);
        errors = 0;
        repeat (4) @(posedge clk);
        rst <= 1'b0;

        // wait until the picture has been drawn, then for the next vsync so
        // we capture a clean frame from its first pixel
        wait (pattern_done);
        @(negedge vs);
        $display("Capturing frame from the VGA pins at %0t", $time);

        fd = $fopen("../out/frame_vga.ppm", "w");
        $fwrite(fd, "P3\n640 480\n255\n");
        n = 0;
        while (n < 640*480) begin
            @(posedge clk);
            #1;
            if (de) begin
                $fwrite(fd, "%0d %0d %0d\n", r * 17, g * 17, b * 17);
                n = n + 1;
            end
        end
        $fclose(fd);
        $display("Wrote ../out/frame_vga.ppm (640x480)");

        if (errors == 0) $display("PASS: tb_gfx_top");
        else             $display("FAIL: tb_gfx_top (%0d errors)", errors);
        $finish;
    end

endmodule
