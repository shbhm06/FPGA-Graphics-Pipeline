// ============================================================================
// gfx_top.v : top level of the graphics pipeline (so far)
// ----------------------------------------------------------------------------
//   test_pattern --(write port)--> framebuffer --(read port)--> VGA pins
//                                       ^
//                    vga_timing --------+ (x/4, y/4 = read address)
//
// The 160x120 framebuffer is shown 4x scaled on the 640x480 screen.
//
// `clk` is the 25 MHz PIXEL clock. On a real board you would make it from the
// 100 MHz oscillator with a Clocking Wizard (or a divide-by-4 enable); in
// simulation the testbench just drives 25 MHz directly.
//
// vga_de is the "data enable" (visible pixel) flag. A VGA DAC doesn't need
// it, but HDMI/DVI encoders do, and the testbench uses it to grab the image.
// ============================================================================
`timescale 1ns / 1ps
module gfx_top #(
    parameter FB_W  = 160,
    parameter FB_H  = 120,
    parameter SHIFT = 2                 // scale = 2**SHIFT = 4
)(
    input  wire       clk,              // 25 MHz pixel clock
    input  wire       rst,              // synchronous, active high
    output reg  [3:0] vga_r,
    output reg  [3:0] vga_g,
    output reg  [3:0] vga_b,
    output reg        vga_hs,
    output reg        vga_vs,
    output reg        vga_de,
    output wire       pattern_done      // handy status / LED
);
    // ---- kick off the test pattern once, right after reset -----------------
    reg started;
    wire start = !started;
    always @(posedge clk) begin
        if (rst) started <= 1'b0;
        else     started <= 1'b1;
    end

    // ---- drawing engine (test card for now) --------------------------------
    wire        we;
    wire [7:0]  wx;
    wire [6:0]  wy;
    wire [11:0] wdata;

    test_pattern #(.W(FB_W), .H(FB_H)) u_pattern (
        .clk(clk), .rst(rst), .start(start),
        .busy(), .done(pattern_done),
        .we(we), .wx(wx), .wy(wy), .wdata(wdata)
    );

    // ---- VGA timing ---------------------------------------------------------
    wire [9:0] x, y;
    wire       hs, vs, active;

    vga_timing u_timing (
        .clk(clk), .rst(rst),
        .x(x), .y(y),
        .hsync(hs), .vsync(vs), .active(active), .frame_start()
    );

    // ---- framebuffer: read address = screen position / 4 --------------------
    wire [11:0] rdata;
    wire [9:0]  rx_full = x >> SHIFT;
    wire [9:0]  ry_full = y >> SHIFT;

    framebuffer #(.W(FB_W), .H(FB_H)) u_fb (
        .clk(clk),
        .we(we), .wx(wx), .wy(wy), .wdata(wdata),
        .rx(rx_full[7:0]), .ry(ry_full[6:0]),
        .rdata(rdata)
    );

    // ---- line up the sync signals with the 1-clock BRAM read ----------------
    reg hs_d, vs_d, active_d;
    always @(posedge clk) begin
        if (rst) begin
            hs_d <= 1'b1; vs_d <= 1'b1; active_d <= 1'b0;
        end else begin
            hs_d <= hs;   vs_d <= vs;   active_d <= active;
        end
    end

    // ---- output register (keeps the pins glitch-free) -----------------------
    // Colour MUST be black outside the visible area, monitors use the
    // blanking interval to calibrate black level.
    always @(posedge clk) begin
        if (rst) begin
            {vga_r, vga_g, vga_b} <= 12'h000;
            vga_hs <= 1'b1;
            vga_vs <= 1'b1;
            vga_de <= 1'b0;
        end else begin
            {vga_r, vga_g, vga_b} <= active_d ? rdata : 12'h000;
            vga_hs <= hs_d;
            vga_vs <= vs_d;
            vga_de <= active_d;
        end
    end

endmodule
