#!/usr/bin/env python3
"""Wait for EKF3 GPS lock in SITL, check home is Jimma, arm, report.
Usage: verify_arm.py [udp:127.0.0.1:14551] [timeout_s]"""
import sys, time
from pymavlink import mavutil

url = sys.argv[1] if len(sys.argv) > 1 else "udp:127.0.0.1:14551"
timeout = float(sys.argv[2]) if len(sys.argv) > 2 else 240
JIMMA = (7.6734, 36.8344)
t0 = time.time()
m = mavutil.mavlink_connection(url)
m.wait_heartbeat(timeout=60)
print(f"HEARTBEAT sys={m.target_system}", flush=True)
m.mav.request_data_stream_send(m.target_system, m.target_component,
                               mavutil.mavlink.MAV_DATA_STREAM_ALL, 4, 1)

ekf_gps = False; home = None; armed = False; last_arm = 0
while time.time() - t0 < timeout:
    msg = m.recv_match(blocking=True, timeout=1)
    if msg is None:
        pass
    elif msg.get_type() == "STATUSTEXT":
        print("STATUSTEXT:", msg.text, flush=True)
        if "EKF3 IMU0 is using GPS" in msg.text:
            ekf_gps = True
    elif msg.get_type() == "GLOBAL_POSITION_INT" and home is None and ekf_gps:
        home = (msg.lat / 1e7, msg.lon / 1e7)
        print(f"POSITION {home[0]:.5f},{home[1]:.5f}", flush=True)
    elif msg.get_type() == "HEARTBEAT" and msg.get_srcSystem() == m.target_system:
        if msg.base_mode & mavutil.mavlink.MAV_MODE_FLAG_SAFETY_ARMED:
            armed = True
            break
    if ekf_gps and home and time.time() - last_arm > 5:
        last_arm = time.time()
        m.set_mode("GUIDED")
        m.arducopter_arm()
        print("arm requested", flush=True)

at_jimma = home is not None and abs(home[0] - JIMMA[0]) < 0.01 and abs(home[1] - JIMMA[1]) < 0.01
print(f"RESULT ekf3_gps={ekf_gps} at_jimma={at_jimma} armed={armed}", flush=True)
if armed:
    m.arducopter_disarm()
sys.exit(0 if (ekf_gps and at_jimma and armed) else 1)
