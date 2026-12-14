JiT SITL offline package download  (~610 MB, 903 files)
==========================================================

1. Copy this whole "jit_offline" folder to a USB stick and take it to a computer
   with fast internet.

2. On that computer, open the folder and run ONE of:
     Windows : double-click download_fast.bat   (8 downloads at once; download_windows.bat = one at a time)
     Linux/Mac: bash download_linux_mac.sh
   It creates "debs" (902 Ubuntu packages) and "extra" (ardupilot_gazebo source).
   If anything fails, just run it again - finished files are skipped.

3. Copy the whole "jit_offline" folder (now with debs\ and extra\) back to
   C:\Users\mekde\Downloads\jit_offline on this computer, then tell Claude.

Notes
- These are the exact package versions this WSL Ubuntu 22.04 needs. Do it within a
  few days: Ubuntu occasionally replaces packages with newer versions.
- Nothing here is installed on the fast computer; it only downloads files.
