@echo off
rem FAST version: downloads 8 files at a time. Re-run if anything failed; finished files are skipped.
cd /d "%~dp0"
if not exist debs mkdir debs
if not exist extra mkdir extra
del /q debs\*.part extra\*.part 2>nul
where curl.exe >nul 2>nul || (echo curl.exe not found - needs Windows 10 version 1803 or newer & pause & exit /b 1)
echo Making list of files still missing ...
(for /f "usebackq tokens=1,2 delims=	" %%a in ("deb_list.tsv") do if not exist "debs\%%b" (echo url = "%%a"& echo output = "debs/%%b")
 for /f "usebackq tokens=1,2 delims=	" %%a in ("extra_list.tsv") do if not exist "extra\%%b" (echo url = "%%a"& echo output = "extra/%%b")) > missing.cfg
echo Downloading 8 at a time ...
curl.exe --parallel --parallel-max 8 -fL --retry 5 --retry-delay 3 --remove-on-error -K missing.cfg
del /q missing.cfg 2>nul
set n=0
for %%f in (debs\*.deb) do set /a n+=1
echo.
echo Done: %n% of 902 .deb files present.
echo If fewer than 902, run this file again. Then copy the whole jit_offline folder back.
pause
