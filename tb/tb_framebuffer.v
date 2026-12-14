// ============================================================================
// tb_framebuffer.v : draw the test card into the framebuffer, dump it as PPM
// ----------------------------------------------------------------------------
// 1. test_pattern paints every pixel through the framebuffer write port.
// 2. The testbench reads the whole buffer back through the READ port
//    (exactly like the display would) and writes sim/out/frame_000.ppm.
// 3. run_sim.bat converts it to PNG and compares it with the Python model.
//
// Also checks that a write outside the screen is ignored.
//
// The dump task `dump_ppm` is the pattern for every later step: draw, then
// dump frame_NNN.ppm and look at it.
// ============================================================================
`timescale 1ns / 1ps
module tb_framebuffer;

    localparam W = 160;
    localparam H = 120;

    reg clk = 1'b0;
    reg rst = 1'b1;
    always #20 clk = ~clk;          // 25 MHz (any clock works here)

    // ---- DUTs ------------------------------------------------------------------
    reg         start = 1'b0;
    wire        busy, done;
    wire        pat_we;
    wire [7:0]  pat_wx;
    wire [6:0]  pat_wy;
    wire [11:0] pat_wdata;

    test_pattern #(.W(W), .H(H)) u_pattern (
        .clk(clk), .rst(rst), .start(start),
        .busy(busy), .done(done),
        .we(pat_we), .wx(pat_wx), .wy(pat_wy), .wdata(pat_wdata)
    );

    // the testbench can also write directly (for the out-of-range test)
    reg         tb_we = 1'b0;
    reg  [7:0]  tb_wx = 0;
    reg  [6:0]  tb_wy = 0;
    reg  [11:0] tb_wdata = 0;

    reg  [7:0]  rx = 0;
    reg  [6:0]  ry = 0;
    wire [11:0] rdata;

    framebuffer #(.W(W), .H(H)) u_fb (
        .clk(clk),
        .we   (pat_we    | tb_we),
        .wx   (tb_we ? tb_wx    : pat_wx),
        .wy   (tb_we ? tb_wy    : pat_wy),
        .wdata(tb_we ? tb_wdata : pat_wdata),
        .rx(rx), .ry(ry), .rdata(rdata)
    );

    integer errors = 0;

    // ---- read one pixel through the read port (1 clock latency) ------------------
    task read_pixel(input integer px, input integer py, output [11:0] value);
        begin
            @(negedge clk);
            rx = px;
            ry = py;
            @(posedge clk);       // BRAM registers the data here
            #1 value = rdata;
        end
    endtask

    // ---- dump the whole framebuffer as an ASCII PPM (P3) ------------------------
    // RGB444 -> RGB888 by repeating the nibble (0xA -> 0xAA), so 0xF -> 255.
    task dump_ppm(input [8*64-1:0] filename);
        integer fd, px, py;
        reg [11:0] p;
        begin
            fd = $fopen(filename, "w");
            if (fd == 0) begin
                $display("ERROR: cannot open %0s", filename);
                errors = errors + 1;
            end else begin
                $fwrite(fd, "P3\n%0d %0d\n255\n", W, H);
                for (py = 0; py < H; py = py + 1) begin
                    for (px = 0; px < W; px = px + 1) begin
                        read_pixel(px, py, p);
                        $fwrite(fd, "%0d %0d %0d\n",
                                p[11:8] * 17, p[7:4] * 17, p[3:0] * 17);
                    end
                end
                $fclose(fd);
                $display("Wrote %0s (%0dx%0d)", filename, W, H);
            end
        end
    endtask

    reg [11:0] v;

    initial begin
        $timeformat(-9, 0, " ns", 0);
        repeat (4) @(posedge clk);
        rst <= 1'b0;
        @(posedge clk);

        // ---- draw the test card -----------------------------------------------
        start <= 1'b1;
        @(posedge clk);
        start <= 1'b0;
        wait (done);
        repeat (2) @(posedge clk);    // let the last write land in the RAM
        $display("test_pattern finished at %0t", $time);

        // ---- out-of-range write must not corrupt anything ---------------------
        // (x=200 is off screen; if the bounds check were missing it would
        //  wrap onto a visible pixel)
        @(negedge clk);
        tb_we = 1'b1; tb_wx = 200; tb_wy = 5; tb_wdata = 12'h123;
        @(negedge clk);
        tb_we = 1'b0;

        // ---- spot checks -------------------------------------------------------
        read_pixel(0, 0, v);
        if (v !== 12'hF80) begin $display("ERROR: (0,0) = %h, expected F80 border", v); errors = errors + 1; end
        read_pixel(10, 10, v);
        if (v !== 12'hFFF) begin $display("ERROR: (10,10) = %h, expected FFF white bar", v); errors = errors + 1; end
        read_pixel(110, 40, v);
        if (v !== 12'hF00) begin $display("ERROR: (110,40) = %h, expected F00 red bar", v); errors = errors + 1; end
        read_pixel(155, 100, v);
        if (v !== 12'hFFF) begin $display("ERROR: (155,100) = %h, expected FFF end of ramp", v); errors = errors + 1; end
        read_pixel(40, 6, v);     // 5*160+200 = 6*160+40: where it would wrap to
        if (v !== 12'h0FF) begin $display("ERROR: (40,6) = %h, out-of-range write leaked", v); errors = errors + 1; end

        // ---- dump the image ----------------------------------------------------
        dump_ppm("../out/frame_000.ppm");

        if (errors == 0) $display("PASS: tb_framebuffer");
        else             $display("FAIL: tb_framebuffer (%0d errors)", errors);
        $finish;
    end

endmodule
