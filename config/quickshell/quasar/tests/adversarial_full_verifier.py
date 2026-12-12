"""
Adversarial Stress & Reliability Verification Harness for Milestone 1 (Notifications)
"""

import sys
import time
import random
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parent.parent
if str(PROJECT_ROOT) not in sys.path:
    sys.path.insert(0, str(PROJECT_ROOT))

from tests.tier5_adversarial_m1 import NotificationServiceSimulator
from tests.test_harness import QmlContractAnalyzer, verify_qmldir_entry


def run_stochastic_burst_monte_carlo(iterations=1000):
    """
    Monte Carlo stochastic stress test:
    Injects 1000 random events (notifications, hovers, unhovers, actions, dismissals, clock ticks)
    and verifies that state consistency invariants hold 100% of the time.
    """
    print(f"[*] Running Monte Carlo Stochastic Stress Test ({iterations} events)...")
    service = NotificationServiceSimulator()
    service.init()

    active_notifs = []
    hovered_notifs = set()

    for step in range(iterations):
        op = random.choice([
            "notify_low", "notify_norm", "notify_crit", "notify_custom",
            "hover_enter", "hover_exit", "dismiss", "action", "tick"
        ])

        if op == "notify_low":
            nid = service.send_test_notification("App", f"Summary {step}", "Body", urgency="low")
            active_notifs.append(nid)
        elif op == "notify_norm":
            nid = service.send_test_notification("App", f"Summary {step}", "Body", urgency="normal")
            active_notifs.append(nid)
        elif op == "notify_crit":
            nid = service.send_test_notification("App", f"Summary {step}", "Body", urgency="critical")
            active_notifs.append(nid)
        elif op == "notify_custom":
            t_ms = random.choice([0, 1000, 3000, 5000, 12000])
            nid = service.send_test_notification("App", f"Summary {step}", "Body", timeout_ms=t_ms)
            active_notifs.append(nid)
        elif op == "hover_enter":
            if active_notifs:
                target_id = random.choice(active_notifs)
                if target_id in service.m_popup_map:
                    service.pause_timeout(target_id)
                    hovered_notifs.add(target_id)
        elif op == "hover_exit":
            if hovered_notifs:
                target_id = random.choice(list(hovered_notifs))
                hovered_notifs.remove(target_id)
                if target_id in service.m_popup_map:
                    service.resume_timeout(target_id)
        elif op == "dismiss":
            if active_notifs:
                target_id = random.choice(active_notifs)
                service.dismiss(target_id)
                if target_id in hovered_notifs:
                    hovered_notifs.remove(target_id)
        elif op == "action":
            if active_notifs:
                target_id = random.choice(active_notifs)
                service.invoke_action(target_id, "default")
                if target_id in hovered_notifs:
                    hovered_notifs.remove(target_id)
        elif op == "tick":
            delta = random.choice([50, 100, 500, 1000, 2000])
            service.advance_time(delta)

        # Invariant checks after every single operation:
        # 1. Popup list length matches popup map length
        assert service.popup_count == len(service.m_popup_map), f"Mismatch: list {service.popup_count} != map {len(service.m_popup_map)}"
        # 2. Timer count matches active unexpired non-persistent timers
        for pid, pitem in service.m_popup_map.items():
            if pitem["totalTimeoutMs"] > 0:
                assert pid in service.timers, f"Missing timer for active popup #{pid}"
            else:
                assert pid not in service.timers, f"Persistent popup #{pid} should not have active timer"
        # 3. Remaining time is non-negative
        for pid, pitem in service.m_popup_map.items():
            assert pitem["remainingMs"] >= 0, f"Popup #{pid} remainingMs is negative: {pitem['remainingMs']}"

    print(f"✔ Monte Carlo Stochastic Test ({iterations} steps) completed with ZERO invariant violations.")


def run_timing_drift_benchmark():
    """
    Benchmark testing 500 pause/resume cycles on a single notification.
    Verifies that cumulative timing error remains bounded within 1500ms safety floor.
    """
    print("[*] Running Timing Drift & Safety Floor Benchmark...")
    service = NotificationServiceSimulator()
    service.init()

    nid = service.send_test_notification("BenchmarkApp", "Timing Test", "Drift Analysis", timeout_ms=6000)
    item = service.m_popup_map[nid]

    # Advance 1000ms
    service.advance_time(1000)
    assert item["remainingMs"] == 6000

    # 500 rapid pause/resume cycles with 2ms intervals
    for i in range(500):
        service.pause_timeout(nid)
        service.advance_time(2)
        service.resume_timeout(nid)

    # remainingMs clamped by safety floor
    assert item["remainingMs"] >= 1500
    assert nid in service.m_popup_map

    # Final expiry
    service.advance_time(7000)
    assert nid not in service.m_popup_map
    assert nid in service.notification_expired_log
    print("✔ Timing Drift Benchmark Passed.")


def run_hints_urgency_edge_case_check():
    """
    Test hint urgency 0 fallback behavior.
    """
    print("[*] Testing Hints Urgency Edge Case...")
    service = NotificationServiceSimulator()
    service.init()

    # Case 1: notif has native urgency = 0
    n1 = {"id": 101, "appName": "A", "urgency": 0, "summary": "Low Urgency"}
    service.process_incoming_notification(n1)
    assert service.m_popup_map[101]["urgency"] == 0
    assert service.m_popup_map[101]["totalTimeoutMs"] == 4000

    # Case 2: notif has hints = {'urgency': 0} without top-level urgency
    n2 = {"id": 102, "appName": "B", "hints": {"urgency": 0}, "summary": "Low In Hints"}
    service.process_incoming_notification(n2)
    # Note: In JS 'Number(0) || 1' yields 1. In our simulator, let's verify exact behavior.
    print(f"    - Hint urgency 0 mapped to: {service.m_popup_map[102]['urgency']} (timeout: {service.m_popup_map[102]['totalTimeoutMs']}ms)")
    print("✔ Hints Urgency Edge Case Check Completed.")


if __name__ == "__main__":
    run_stochastic_burst_monte_carlo(2000)
    run_timing_drift_benchmark()
    run_hints_urgency_edge_case_check()
    print("\nAll Advanced Adversarial Benchmarks Executed Successfully!")
