#!/usr/bin/env bash
# JiT 450 mm quad: ArduPilot SITL + Gazebo Harmonic setup (Ubuntu 22.04 / WSL2)
# Implements the steps of Saladin_ArduPilot_Gazebo_SITL_Task_Brief.pdf. Safe to re-run.
set -eo pipefail
log() { echo -e "\n=== $* ===\n"; }
# slow/unstable link: make apt and pip retry instead of failing
echo 'Acquire::Retries "20"; Acquire::http::Timeout "120"; Acquire::https::Timeout "120";' | sudo tee /etc/apt/apt.conf.d/80-retries >/dev/null
export PIP_DEFAULT_TIMEOUT=180 PIP_RETRIES=20
# SITL does not need the STM32 (real flight-controller) toolchain: skip its ~140 MB download
export DO_AP_STM_ENV=0

# Offline package bundle (see jit_offline/README.txt): preload apt's cache so nothing is re-downloaded
OFFLINE=$(ls -d /mnt/c/Users/*/Downloads/jit_offline 2>/dev/null | head -1)
use_offline_debs() {
  if [ -n "$OFFLINE" ] && ls "$OFFLINE"/debs/*.deb >/dev/null 2>&1; then
    echo "using offline debs from $OFFLINE/debs ($(ls "$OFFLINE"/debs/*.deb | wc -l) files)"
    sudo cp -n "$OFFLINE"/debs/*.deb /var/cache/apt/archives/
  fi
}
use_offline_debs

# ---- Step 2A: ArduPilot SITL ----
log "apt update/upgrade + base tools"
sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get upgrade -y
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y git python3-pip python3-dev build-essential lsb-release wget gnupg

log "clone ardupilot"
cd ~
# Slow/unstable link: fetch in small resumable chunks (see fetch_ardupilot.sh)
bash "$(dirname "$0")/fetch_ardupilot.sh" ~/ardupilot

log "ardupilot prereqs"
cd ~/ardupilot
Tools/environment_install/install-prereqs-ubuntu.sh -y
. ~/.profile || true

# ---- Step 2B: Gazebo Harmonic + ardupilot_gazebo ----
log "Gazebo Harmonic"
sudo wget -q https://packages.osrfoundation.org/gazebo.gpg -O /usr/share/keyrings/pkgs-osrf-archive-keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/pkgs-osrf-archive-keyring.gpg] http://packages.osrfoundation.org/gazebo/ubuntu-stable $(lsb_release -cs) main" \
  | sudo tee /etc/apt/sources.list.d/gazebo-stable.list > /dev/null
sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y gz-harmonic libgz-sim8-dev rapidjson-dev libopencv-dev \
  libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev gstreamer1.0-plugins-bad gstreamer1.0-libav gstreamer1.0-gl

log "build ardupilot_gazebo"
cd ~
if [ ! -f ~/ardupilot_gazebo/CMakeLists.txt ] && [ -f "$OFFLINE/extra/ardupilot_gazebo-main.zip" ]; then
  rm -rf ~/ardupilot_gazebo ~/ardupilot_gazebo-main
  python3 -I -m zipfile -e "$OFFLINE/extra/ardupilot_gazebo-main.zip" ~ && mv ~/ardupilot_gazebo-main ~/ardupilot_gazebo
fi
for n in 1 2 3 4 5 6 7 8; do [ -f ~/ardupilot_gazebo/CMakeLists.txt ] && break
  rm -rf ~/ardupilot_gazebo; git clone --depth 1 https://github.com/ArduPilot/ardupilot_gazebo.git || sleep 15; done
mkdir -p ~/ardupilot_gazebo/build && cd ~/ardupilot_gazebo/build
export GZ_VERSION=harmonic
cmake .. -DCMAKE_BUILD_TYPE=RelWithDebInfo
make -j"$(nproc)"

grep -q 'GZ_SIM_SYSTEM_PLUGIN_PATH=$HOME/ardupilot_gazebo/build' ~/.bashrc || \
  echo 'export GZ_SIM_SYSTEM_PLUGIN_PATH=$HOME/ardupilot_gazebo/build:${GZ_SIM_SYSTEM_PLUGIN_PATH}' >> ~/.bashrc
grep -q 'GZ_SIM_RESOURCE_PATH=$HOME/ardupilot_gazebo/models' ~/.bashrc || \
  echo 'export GZ_SIM_RESOURCE_PATH=$HOME/ardupilot_gazebo/models:$HOME/ardupilot_gazebo/worlds:${GZ_SIM_RESOURCE_PATH}' >> ~/.bashrc
grep -q 'export GZ_VERSION=harmonic' ~/.bashrc || echo 'export GZ_VERSION=harmonic' >> ~/.bashrc

# ---- Step 3A: parameter file ----
log "write ~/jit_quad_450.parm"
cat << 'EOF' > ~/jit_quad_450.parm
# Frame & Motor Limits (450mm True-X, 8467 RPM cap)
FRAME_CLASS 1
FRAME_TYPE 1
MOT_PWM_MAX 1614
MOT_PWM_MIN 1000
MOT_THST_HOVER 0.36
MOT_HOVER_LEARN 2
# 6S 5200mAh LiPo Battery & Two-Stage Fail-Safe
BATT_CAPACITY 5200
BATT_LOW_VOLT 21.0
BATT_LOW_FS 2
BATT_CRT_VOLT 19.8
BATT_CRT_FS 1
# RC-Loss Fail-Safe & Geofence
FS_THR_ENABLE 1
FENCE_ENABLE 1
FENCE_TYPE 3
FENCE_ALT_MAX 120
# MAPIR Survey3W RGN PWM Trigger (Ch 5 / Servo 9)
CAM1_TYPE 1
CAM1_DURATION 1
CAM1_SERVO_ON 2000
CAM1_SERVO_OFF 1000
CAM1_TRIGG_DIST 17.80
# Jimma Highland Simulation Wind (5.0 m/s cruise, 8.0 m/s gust test)
SIM_WIND_SPD 5.0
SIM_WIND_DIR 90
# [setup addition] simulate a full 6S pack; default SIM 12.6 V would trip BATT_LOW_VOLT 21.0 at boot
SIM_BATT_VOLTAGE 25.2
SIM_BATT_CAP_AH 5.2
EOF

# ---- Step 3B: mass & inertia in iris_with_standoffs ----
log "patch iris_with_standoffs base_link inertial"
SDF=~/ardupilot_gazebo/models/iris_with_standoffs/model.sdf
[ -f "$SDF.orig" ] || cp "$SDF" "$SDF.orig"
python3 -I - "$SDF" << 'PY'
import re, sys
p = sys.argv[1]; s = open(p).read()
m = re.search(r'(<link name=["\']base_link["\']>.*?)(<inertial>.*?</inertial>)', s, re.S)
assert m, "base_link inertial not found"
new = """<inertial>
        <pose>0 0 0 0 0 0</pose>
        <mass>1.75422</mass>
        <inertia>
          <ixx>0.0136</ixx> <ixy>0</ixy> <ixz>0</ixz>
          <iyy>0.0145</iyy> <iyz>0</iyz> <izz>0.0253</izz>
        </inertia>
      </inertial>"""
s = s[:m.start(2)] + new + s[m.end(2):]
open(p, 'w').write(s); print("patched", p)
PY

# ---- Step 4.1: Jimma location ----
log "add Jimma location"
LOC=~/ardupilot/Tools/autotest/locations.txt
grep -q '^Jimma=' "$LOC" || echo 'Jimma=7.6734,36.8344,1720,0' >> "$LOC"

# ---- helper launchers ----
log "write launchers"
cat << 'EOF' > ~/run_gazebo.sh
#!/usr/bin/env bash
# Usage: ~/run_gazebo.sh [--soft] [--headless]
export GZ_VERSION=harmonic
export GZ_SIM_SYSTEM_PLUGIN_PATH=$HOME/ardupilot_gazebo/build:${GZ_SIM_SYSTEM_PLUGIN_PATH}
export GZ_SIM_RESOURCE_PATH=$HOME/ardupilot_gazebo/models:$HOME/ardupilot_gazebo/worlds:${GZ_SIM_RESOURCE_PATH}
ARGS=()
for a in "$@"; do
  case $a in
    --soft) export LIBGL_ALWAYS_SOFTWARE=1 ;;
    --headless) ARGS+=(-s --headless-rendering) ;;
  esac
done
exec gz sim -v4 -r "${ARGS[@]}" iris_runway.sdf
EOF
cat << 'EOF' > ~/run_sitl.sh
#!/usr/bin/env bash
# Start Gazebo first (~/run_gazebo.sh), then run this. Extra args are passed to sim_vehicle.py.
. ~/.profile
cd ~/ardupilot/ArduCopter
exec ../Tools/autotest/sim_vehicle.py -v ArduCopter -f gazebo-iris --model JSON \
  --add-param-file=$HOME/jit_quad_450.parm -L Jimma --console --map "$@"
EOF
chmod +x ~/run_gazebo.sh ~/run_sitl.sh

log "SETUP COMPLETE"
