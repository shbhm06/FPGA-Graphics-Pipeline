@echo off
rem ===========================================================================
rem run_sim.bat : compile + run one testbench with Vivado's simulator (xsim)
rem
rem   run_sim.bat                     -> tb_gfx_top (whole pipeline, dumps image)
rem   run_sim.bat tb_vga_timing       -> sync timing checks
rem   run_sim.bat tb_framebuffer      -> test card in the framebuffer, dumps image
rem   run_sim.bat tb_vga_timing gui   -> same, but opens the xsim waveform GUI
rem
rem Images land in sim\out\ as .ppm and (if Python is installed) .png.
rem Build files go to sim\build\ and can be deleted at any time.
rem ===========================================================================
setlocal EnableDelayedExpansion

set TB=%~1
if "%TB%"=="" set TB=tb_gfx_top
set MODE=%~2

rem ---- find Vivado: use XILINX_VIVADO if set (settings64.bat sets it) --------
if defined XILINX_VIVADO (
    set VIVADO_BIN=%XILINX_VIVADO%\bin
) else (
    set VIVADO_BIN=C:\Xilinx\2025.1\Vivado\bin
)
if not exist "%VIVADO_BIN%\xvlog.bat" (
    echo Cannot find Vivado in "%VIVADO_BIN%".
    echo Edit VIVADO_BIN in this file, or run Vivado's settings64.bat first.
    exit /b 1
)

set SIM_DIR=%~dp0
set ROOT=%SIM_DIR%..
rem Tcl wants forward slashes
set SIM_TCL=%SIM_DIR:\=/%
if not exist "%ROOT%\tb\%TB%.v" (
    echo No testbench tb\%TB%.v
    exit /b 1
)
if not exist "%SIM_DIR%build" mkdir "%SIM_DIR%build"
if not exist "%SIM_DIR%out"   mkdir "%SIM_DIR%out"
pushd "%SIM_DIR%build"

rem ---- collect every RTL file -------------------------------------------------
set SRCS=
for %%f in ("%ROOT%\rtl\*.v") do set SRCS=!SRCS! "%%f"

echo === xvlog: compile ===
call "%VIVADO_BIN%\xvlog.bat" --nolog %SRCS% "%ROOT%\tb\%TB%.v" || goto :fail

echo === xelab: elaborate %TB% ===
call "%VIVADO_BIN%\xelab.bat" --nolog -debug typical -top %TB% -snapshot %TB%_snap || goto :fail

echo === xsim: run ===
if /i "%MODE%"=="gui" (
    call "%VIVADO_BIN%\xsim.bat" %TB%_snap -gui -tclbatch "%SIM_TCL%xsim_gui.tcl" || goto :fail
) else (
    call "%VIVADO_BIN%\xsim.bat" %TB%_snap --nolog -tclbatch "%SIM_TCL%xsim_batch.tcl" > "%TB%.log" || goto :fail
    type "%TB%.log"
    findstr /c:"PASS:" "%TB%.log" >nul || goto :fail
)
popd

rem ---- images: PPM -> PNG, and compare with the Python model -----------------
where python >nul 2>nul
if errorlevel 1 (
    echo Python not found: open the .ppm files with GIMP or IrfanView.
    goto :done
)
if /i "%TB%"=="tb_framebuffer" (
    python "%ROOT%\scripts\ppm_tool.py" png   "%SIM_DIR%out\frame_000.ppm"
    python "%ROOT%\scripts\ppm_tool.py" check "%SIM_DIR%out\frame_000.ppm" || exit /b 1
)
if /i "%TB%"=="tb_gfx_top" (
    python "%ROOT%\scripts\ppm_tool.py" png   "%SIM_DIR%out\frame_vga.ppm"
    python "%ROOT%\scripts\ppm_tool.py" check "%SIM_DIR%out\frame_vga.ppm" || exit /b 1
)

:done
echo.
echo === %TB%: done ===
exit /b 0

:fail
popd
echo.
echo === %TB%: FAILED ===
exit /b 1
