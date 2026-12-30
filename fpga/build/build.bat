@echo off
rem Builds the Basys 3 bitstream with Vivado in one step. Double-click this file, or
rem run it from any directory:
rem     fpga\build\build.bat            waits for a key at the end
rem     fpga\build\build.bat nopause    does not wait, for use in scripts
rem
rem The bitstream, reports and build.log go to fpga\build\out\. The exit code is 0
rem only if the build passed. See build.tcl for the checks and for how to program
rem the board.
rem
rem Vivado is taken from PATH, or else from the newest version in the usual install
rem folders on C: and D:. Vivado does not start if the path to this repository
rem contains parentheses.
rem
rem Do not add labels or goto: this repository uses LF line endings, which cmd does
rem not handle reliably with labels.

setlocal
set "vivado="
for %%D in (C D) do (
  for /d %%V in ("%%D:\Xilinx\Vivado\20*") do if exist "%%~V\bin\vivado.bat" set "vivado=%%~V\bin\vivado.bat"
  for /d %%V in ("%%D:\Xilinx\20*" "%%D:\AMDDesignTools\20*") do if exist "%%~V\Vivado\bin\vivado.bat" set "vivado=%%~V\Vivado\bin\vivado.bat"
)
for %%P in (vivado.bat) do if not "%%~$PATH:P"=="" set "vivado=%%~$PATH:P"

set "result=1"
if defined vivado (
  echo Using "%vivado%"
  if not exist "%~dp0out" mkdir "%~dp0out"
  if exist "%~dp0out\receiver_top.bit" del "%~dp0out\receiver_top.bit"
  pushd "%~dp0out"
  call "%vivado%" -mode batch -notrace -nojournal -log build.log -source ../build.tcl
  call set "result=%%errorlevel%%"
  popd
) else (
  echo Vivado was not found. Add its bin folder to PATH and try again.
)

echo.
if "%result%"=="0" (
  echo BUILD PASSED: "%~dp0out\receiver_top.bit"
) else (
  echo BUILD FAILED. See the messages above.
)
if /i not "%~1"=="nopause" pause
exit /b %result%
