# JiT 450 mm Quad — ArduPilot SITL + Gazebo Harmonic

Built from `Saladin_ArduPilot_Gazebo_SITL_Task_Brief.pdf` (Dec 14, 2026).

## Install (once)
    git clone https://github.com/salahadin-hassen/UAV-simulation.git ~/jit_sitl
    bash ~/jit_sitl/setup_jit_sitl.sh      # log: ~/jit_sitl/setup.log

`fetch_ardupilot.sh` downloads ArduPilot in small resumable chunks (needed on slow or
unstable links, where a plain `git clone` keeps failing). Re-running the setup resumes.

Installs ArduPilot (~/ardupilot) + prereqs, Gazebo Harmonic, builds ~/ardupilot_gazebo,
writes ~/jit_quad_450.parm, patches iris_with_standoffs base_link mass/inertia
(original kept as model.sdf.orig), adds the `Jimma` location, and creates the launchers.

## Run
Terminal 1:  `~/run_gazebo.sh`  (add `--soft` if rendering fails, `--headless` for no GUI)
Terminal 2:  `~/run_sitl.sh`
Mission Planner (Windows): UDP → Connect, port 14550.

## Deviations from the brief
- `SIM_BATT_VOLTAGE 25.2` / `SIM_BATT_CAP_AH 5.2` added to the parm file: SITL defaults to a
  12.6 V pack, which trips `BATT_LOW_VOLT 21.0` at boot and blocks arming.
