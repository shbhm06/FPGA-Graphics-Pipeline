// ============================================================================
// test_pattern.v : pixel writer that paints a test card into the framebuffer
// ----------------------------------------------------------------------------
// Pulse `start` for one clock. The module then writes every pixel once, one
// pixel per clock (W*H clocks total), and raises `done`.
//
// Pattern (top to bottom):
//   rows 0 .. 2H/3-1 : 8 vertical colour bars (white, yellow, cyan, green,
//                      magenta, red, blue, black)
//   rows 2H/3 .. H-1 : 16-step grey ramp, black on the left -> white on right
//   plus a 1-pixel orange border round the edge of the screen.
//
// scripts/ppm_tool.py contains the same pattern in Python, so the image the
// simulation dumps can be checked pixel-for-pixel.
//
// This is the template for every later drawing engine: it drives the
// framebuffer write port with (we, wx, wy, wdata).
// ============================================================================
`timescale 1ns / 1ps
module test_pattern #(
    parameter W   = 160,
    parameter H   = 120,
    parameter XW  = 8,
    parameter YW  = 7
)(
    input  wire          clk,
    input  wire          rst,
    input  wire          start,
    output reg           busy,
    output reg           done,

    // framebuffer write port
    output reg           we,
    output reg  [XW-1:0] wx,
    output reg  [YW-1:0] wy,
    output reg  [11:0]   wdata
);
    localparam BAR_W   = W / 8;          // 20 pixels for W=160
    localparam STEP_W  = W / 16;         // 10 pixels for W=160
    localparam RAMP_Y  = (2 * H) / 3;    // 80 for H=120

    // Current scan position
    reg [XW-1:0] cx;
    reg [YW-1:0] cy;

    // ---- colour of pixel (cx, cy), pure combinational ----------------------
    reg [11:0] color;
    reg [3:0]  grey;
    always @(*) begin
        grey = cx / STEP_W;
        if (cx == 0 || cx == W-1 || cy == 0 || cy == H-1)
            color = 12'hF80;                            // orange border
        else if (cy >= RAMP_Y)
            color = {grey, grey, grey};                 // grey ramp
        else begin
            case (cx / BAR_W)
                0: color = 12'hFFF;                     // white
                1: color = 12'hFF0;                     // yellow
                2: color = 12'h0FF;                     // cyan
                3: color = 12'h0F0;                     // green
                4: color = 12'hF0F;                     // magenta
                5: color = 12'hF00;                     // red
                6: color = 12'h00F;                     // blue
                default: color = 12'h000;               // black
            endcase
        end
    end

    // ---- scan FSM: one pixel per clock --------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            busy  <= 1'b0;
            done  <= 1'b0;
            we    <= 1'b0;
            cx    <= 0;
            cy    <= 0;
            wx    <= 0;
            wy    <= 0;
            wdata <= 12'h000;
        end else begin
            we <= 1'b0;
            if (start && !busy) begin
                busy <= 1'b1;
                done <= 1'b0;
                cx   <= 0;
                cy   <= 0;
            end else if (busy) begin
                // write the current pixel (registered, 1 clock later)
                we    <= 1'b1;
                wx    <= cx;
                wy    <= cy;
                wdata <= color;
                // advance
                if (cx == W-1) begin
                    cx <= 0;
                    if (cy == H-1) begin
                        busy <= 1'b0;
                        done <= 1'b1;
                    end else begin
                        cy <= cy + 1'b1;
                    end
                end else begin
                    cx <= cx + 1'b1;
                end
            end
        end
    end

endmodule
