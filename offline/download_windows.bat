@echo off
rem Double-click this file on the FAST computer. Re-run if anything failed; finished files are skipped.
cd /d "%~dp0"
if not exist debs mkdir debs
if not exist extra mkdir extra
where curl.exe >nul 2>nul || (echo curl.exe not found - this needs Windows 10 version 1803 or newer & pause & exit /b 1)
echo Downloading 903 files (~610 MB) ...
for /f "usebackq tokens=1,2 delims=	" %%a in ("deb_list.tsv") do if not exist "debs\%%b" (echo %%b& curl.exe -fsSL --retry 5 --retry-delay 3 -o "debs\%%b.part" "%%a" && move /y "debs\%%b.part" "debs\%%b" >nul || echo   FAILED %%b)
for /f "usebackq tokens=1,2 delims=	" %%a in ("extra_list.tsv") do if not exist "extra\%%b" (echo %%b& curl.exe -fsSL --retry 5 --retry-delay 3 -o "extra\%%b.part" "%%a" && move /y "extra\%%b.part" "extra\%%b" >nul || echo   FAILED %%b)
del /q debs\*.part extra\*.part 2>nul
set n=0
for %%f in (debs\*.deb) do set /a n+=1
echo.
echo Done: %n% of 902 .deb files present.
echo If fewer than 902, run this file again. Then copy the whole jit_offline folder back.
pause
