# graphics_pipeline

A small 3D graphics pipeline in Verilog, built 30 minutes at a time.
No FPGA board yet, so everything is checked in **Vivado simulation (xsim)**:
the testbenches dump the framebuffer as an image, and you look at the picture.
All RTL is synthesizable, so it will run on a board unchanged later
(Basys3 / Nexys A7 style, 4-bit-per-colour VGA).

## Run it

From a normal Command Prompt or PowerShell:

```
sim\run_sim.bat                      whole pipeline -> sim\out\frame_vga.png  (640x480)
sim\run_sim.bat tb_framebuffer       framebuffer    -> sim\out\frame_000.png  (160x120)
sim\run_sim.bat tb_vga_timing        sync timing self-check (PASS/FAIL)
sim\run_sim.bat tb_vga_timing gui    same, with the xsim waveform viewer open
```

Each run prints `PASS:` or `FAIL:`. For the image testbenches the script also
converts the `.ppm` to `.png` (open it in Photos) and compares every pixel
with the Python model in `scripts/ppm_tool.py`, printing `MATCH` or `MISMATCH`.

The script expects Vivado in `C:\Xilinx\2025.1\Vivado`. If yours is elsewhere,
edit `VIVADO_BIN` at the top of `sim\run_sim.bat`.

## Layout

```
rtl/   vga_timing.v    640x480@60 sync generator (800x525 total, active-low syncs)
       framebuffer.v   160x120 RGB444 dual-port BRAM, (x,y) addressed, ignores off-screen writes
       test_pattern.v  pixel writer: colour bars + grey ramp + border (template for drawing engines)
       gfx_top.v       test_pattern -> framebuffer -> 4x scaled scan-out -> VGA pins
tb/    tb_vga_timing.v measures hsync/vsync periods and widths, visible pixel count
       tb_framebuffer.v draws the test card, reads it back, dumps frame_000.ppm
       tb_gfx_top.v    "virtual monitor": captures one frame from the VGA pins
sim/   run_sim.bat, xsim_batch.tcl, xsim_gui.tcl   (build\ and out\ are generated)
scripts/ ppm_tool.py   PPM -> PNG, and the Python reference model to diff against
docs/  notes as the project grows
```

## How the pieces fit

```
 drawing engine ──(we, x, y, colour)──> framebuffer ──(read x/4, y/4)──> RGB ──> VGA pins
                                             ^
                       vga_timing ── x, y ───┘     hsync/vsync delayed 1 clock to match the BRAM read
```

Every new drawing engine (lines, triangles, ...) only has to drive the
framebuffer write port. Its testbench draws something, calls a `dump_ppm`
task like the one in `tb_framebuffer.v`, and you check the picture.

## Roadmap

| Step | What | Check |
|------|------|-------|
| 1 | VGA 640x480 timing | `tb_vga_timing` PASS, waveform in the GUI |
| 2 | Framebuffer + test card | `frame_000.png` matches the Python model |
| 3 | Bresenham line engine | lines dumped to PPM, diffed against Python |
| 4 | Triangle fill with edge functions | filled triangles in the PPM |
| 5 | Spinning 2D wireframe | `frame_000..N.ppm`, stitched into a GIF |
| 6 | 3D transforms (fixed point, DSP multiplies) | wireframe cube |
| 7 | Z-buffer | overlapping solids drawn correctly |
| 8 | Flat / Gouraud shading | shaded cube |

Steps 1 and 2 are done.
