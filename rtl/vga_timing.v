// ============================================================================
// vga_timing.v : 640x480 @ 60 Hz VGA sync generator
// ----------------------------------------------------------------------------
// Runs on the PIXEL clock (25.175 MHz nominal, 25.000 MHz is fine on real
// monitors). One clock = one pixel.
//
// A line is 800 pixels:   | 640 active | 16 front porch | 96 sync | 48 back porch |
// A frame is 525 lines:   | 480 active | 10 front porch |  2 sync | 33 back porch |
//
// Both sync pulses are active LOW for this mode.
//
// Outputs are combinational decodes of the registered counters, so x, y,
// active, hsync and vsync all refer to the SAME pixel in the same cycle.
// Anything downstream with latency (e.g. a BRAM read) must delay the sync
// signals by the same number of cycles (see gfx_top.v).
// ============================================================================
`timescale 1ns / 1ps
module vga_timing #(
    parameter H_ACTIVE = 640,
    parameter H_FP     = 16,
    parameter H_SYNC   = 96,
    parameter H_BP     = 48,
    parameter V_ACTIVE = 480,
    parameter V_FP     = 10,
    parameter V_SYNC   = 2,
    parameter V_BP     = 33
)(
    input  wire       clk,
    input  wire       rst,          // synchronous, active high
    output reg  [9:0] x,            // 0 .. 799   (pixel column)
    output reg  [9:0] y,            // 0 .. 524   (line)
    output wire       hsync,        // active low
    output wire       vsync,        // active low
    output wire       active,       // 1 while (x,y) is a visible pixel
    output wire       frame_start   // 1 for one clock at x=0,y=0
);
    localparam H_TOTAL = H_ACTIVE + H_FP + H_SYNC + H_BP;   // 800
    localparam V_TOTAL = V_ACTIVE + V_FP + V_SYNC + V_BP;   // 525

    // ---- counters ----------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            x <= 10'd0;
            y <= 10'd0;
        end else if (x == H_TOTAL - 1) begin
            x <= 10'd0;
            y <= (y == V_TOTAL - 1) ? 10'd0 : y + 10'd1;
        end else begin
            x <= x + 10'd1;
        end
    end

    // ---- decodes -----------------------------------------------------------
    assign hsync = ~((x >= H_ACTIVE + H_FP) && (x < H_ACTIVE + H_FP + H_SYNC));
    assign vsync = ~((y >= V_ACTIVE + V_FP) && (y < V_ACTIVE + V_FP + V_SYNC));
    assign active      = (x < H_ACTIVE) && (y < V_ACTIVE);
    assign frame_start = (x == 10'd0)   && (y == 10'd0);

endmodule
