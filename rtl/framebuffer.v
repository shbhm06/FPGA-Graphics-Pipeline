// ============================================================================
// framebuffer.v : simple dual-port frame buffer (infers block RAM)
// ----------------------------------------------------------------------------
// One write port (for the drawing engines: test pattern, lines, triangles...)
// One read port  (for the display scan-out, or the testbench image dump)
//
// Pixel format: RGB444 = {R[3:0], G[3:0], B[3:0]}, 12 bits. This matches the
// 4-bit-per-colour VGA DACs on Basys3 / Nexys A7 style boards.
//
// Default size 160x120 = 19,200 pixels x 12 bits ~= 230 Kbit (7 BRAM36 on an
// Artix-7). The display scales it up 4x to 640x480.
//
// Addressing is by (x, y); address = y*W + x.
// Writes outside the screen are ignored, so drawing engines don't need to
// clip perfectly (handy once lines and triangles arrive).
// Read latency is ONE clock (registered output, which is what BRAM needs).
// ============================================================================
`timescale 1ns / 1ps
module framebuffer #(
    parameter W   = 160,
    parameter H   = 120,
    parameter XW  = 8,              // bits needed for x (W <= 2**XW)
    parameter YW  = 7,              // bits needed for y (H <= 2**YW)
    parameter BPP = 12
)(
    input  wire           clk,

    // write port
    input  wire           we,
    input  wire [XW-1:0]  wx,
    input  wire [YW-1:0]  wy,
    input  wire [BPP-1:0] wdata,

    // read port (1 clock latency)
    input  wire [XW-1:0]  rx,
    input  wire [YW-1:0]  ry,
    output reg  [BPP-1:0] rdata
);
    (* ram_style = "block" *)
    reg [BPP-1:0] mem [0:W*H-1];

    // Start black. Vivado turns this into the BRAM's INIT values.
    integer i;
    initial begin
        for (i = 0; i < W*H; i = i + 1)
            mem[i] = {BPP{1'b0}};
    end

    always @(posedge clk) begin
        if (we && (wx < W) && (wy < H))
            mem[wy*W + wx] <= wdata;
    end

    always @(posedge clk) begin
        if ((rx < W) && (ry < H))
            rdata <= mem[ry*W + rx];
        else
            rdata <= {BPP{1'b0}};
    end

endmodule
