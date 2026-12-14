@echo off
rem Double-click: finds the jit_offline folder on every drive, shows download progress, opens it.
setlocal
set found=
echo Searching all drives for the jit_offline folder (can take a minute) ...
for %%d in (C D E F G H I J K L M N O P Q R S T U V W X Y Z) do if exist %%d:\ (
  for /f "delims=" %%i in ('where /r %%d:\ deb_list.tsv 2^>nul') do call :show "%%~dpi"
)
if not defined found echo Not found. Is the USB stick plugged in?
echo.
pause
exit /b 0

:show
set found=1
set n=0
if exist "%~1debs\" for %%f in ("%~1debs\*.deb") do set /a n+=1
echo.
echo FOUND: %~1
echo   downloaded so far: %n% of 902 files  (in %~1debs)
explorer "%~1"
exit /b 0
