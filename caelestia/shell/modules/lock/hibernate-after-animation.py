"""Confirm Hyprland display power is off before requesting hibernation."""

import fcntl
import json
import os
from pathlib import Path
import subprocess
import sys
import time

from gi.repository import Gio, GLib


def command(*args):
    return subprocess.run(
        args, check=True, capture_output=True, text=True, timeout=3,
    ).stdout.strip()


def monitors():
    outputs = json.loads(command("hyprctl", "-j", "monitors"))
    if not outputs or any(type(output.get("dpmsStatus")) is not bool for output in outputs):
        raise RuntimeError("Hyprland 未返回有效的显示输出状态")
    return outputs


def dpms(action):
    result = command("hyprctl", "dispatch", 'hl.dsp.dpms({ action = "%s" })' % action)
    if result != "ok":
        raise RuntimeError(f"Hyprland DPMS: {result}")


def request_hibernation(logind):
    loop = GLib.MainLoop()
    entered_sleep = False
    resumed = False

    def sleep_changed(_proxy, _sender, signal, parameters):
        nonlocal entered_sleep, resumed
        if signal == "PrepareForSleep":
            preparing, = parameters.unpack()
            if preparing:
                entered_sleep = True
            elif entered_sleep:
                resumed = True
                loop.quit()

    def timed_out():
        loop.quit()
        return GLib.SOURCE_CONTINUE

    subscription = logind.connect("g-signal", sleep_changed)
    # GLib's monotonic clock excludes the time spent hibernating.
    timer = GLib.timeout_add_seconds(30, timed_out)
    try:
        logind.call_sync("Hibernate", GLib.Variant("(b)", (False,)), Gio.DBusCallFlags.NONE, 5000, None)
        loop.run()
        if not resumed:
            raise RuntimeError("等待系统休眠或恢复的确认超时")
    finally:
        GLib.source_remove(timer)
        logind.disconnect(subscription)


def hibernate():
    logind = Gio.DBusProxy.new_for_bus_sync(
        Gio.BusType.SYSTEM, Gio.DBusProxyFlags.NONE, None, "org.freedesktop.login1",
        "/org/freedesktop/login1", "org.freedesktop.login1.Manager", None,
    )
    if logind.call_sync("CanHibernate", None, Gio.DBusCallFlags.NONE, 3000, None).unpack() != ("yes",):
        raise RuntimeError("系统当前不允许直接休眠")
    preparing = logind.get_cached_property("PreparingForSleep")
    if preparing is None or preparing.get_boolean():
        raise RuntimeError("无法确认系统当前处于可休眠状态")

    was_on = any(output["dpmsStatus"] for output in monitors())
    resumed = False
    try:
        dpms("disable")
        off_since = None
        deadline = time.monotonic() + 2
        while time.monotonic() < deadline:
            now = time.monotonic()
            if any(output["dpmsStatus"] for output in monitors()):
                off_since = None
            elif off_since is None:
                off_since = now
            elif now - off_since >= 0.25:
                break
            time.sleep(0.05)
        else:
            raise RuntimeError("无法确认所有显示输出已熄屏")

        request_hibernation(logind)
        resumed = True
    finally:
        if was_on:
            # Leave a deliberately closed lid to the existing lid-dpms service.
            lid_closed = False
            if resumed:
                try:
                    lid_closed = command(
                        "busctl", "get-property", "org.freedesktop.UPower",
                        "/org/freedesktop/UPower", "org.freedesktop.UPower", "LidIsClosed",
                    ) == "b true"
                except (OSError, subprocess.SubprocessError):
                    pass
            if not lid_closed:
                dpms("enable")


def main():
    lock_path = Path(os.environ["XDG_RUNTIME_DIR"]) / "caelestia-hibernate.lock"
    with lock_path.open("a") as lock_file:
        try:
            fcntl.flock(lock_file, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return
        try:
            hibernate()
        except (RuntimeError, ValueError, GLib.Error, OSError, subprocess.SubprocessError) as error:
            print(f"caelestia-hibernate: {error}", file=sys.stderr)
            subprocess.run(["notify-send", "休眠流程未完成", str(error)], timeout=3)
            raise SystemExit(1) from error


if __name__ == "__main__":
    main()
