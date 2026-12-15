"""window-cam: one window as the webcam "Window Cam" (/dev/video10).

Asks the ScreenCast portal for a window (the share picker opens), then
gst-launch copies that PipeWire stream into the v4l2loopback device. The
portal ends the stream when the D-Bus connection that started it closes, so
this process stays up for as long as the camera runs. Ctrl+C (or SIGTERM)
stops it.
"""

import argparse
import os
import signal
import subprocess
import sys

from gi.repository import Gio, GLib

PORTAL = "org.freedesktop.portal.Desktop"
PORTAL_PATH = "/org/freedesktop/portal/desktop"
SCREENCAST = "org.freedesktop.portal.ScreenCast"
SOURCE_WINDOW = 2
CURSOR_HIDDEN, CURSOR_EMBEDDED = 1, 2

bus = Gio.bus_get_sync(Gio.BusType.SESSION)
sender = bus.get_unique_name()[1:].replace(".", "_")
calls = 0


def portal_request(method, args, options):
    """Call a ScreenCast method and wait for its Request::Response."""
    global calls
    calls += 1
    token = f"windowcam{os.getpid()}_{calls}"
    request_path = f"{PORTAL_PATH}/request/{sender}/{token}"
    reply = {}
    loop = GLib.MainLoop()

    def on_response(_conn, _sender, _path, _iface, _signal, params):
        reply["code"], reply["results"] = params.unpack()
        loop.quit()

    # Subscribe before calling, so a fast response is not missed.
    sub = bus.signal_subscribe(
        PORTAL, "org.freedesktop.portal.Request", "Response", request_path,
        None, Gio.DBusSignalFlags.NONE, on_response)
    options = {"handle_token": GLib.Variant("s", token), **options}
    signature = "(" + "".join(sig for sig, _ in args) + "a{sv})"
    values = tuple(value for _, value in args) + (options,)
    bus.call_sync(PORTAL, PORTAL_PATH, SCREENCAST, method,
                  GLib.Variant(signature, values), None,
                  Gio.DBusCallFlags.NONE, -1, None)
    loop.run()
    bus.signal_unsubscribe(sub)
    if reply["code"] != 0:
        what = "cancelled" if reply["code"] == 1 else "failed"
        sys.exit(f"window-cam: {method} {what}")
    return reply["results"]


def cursor_mode():
    modes = bus.call_sync(
        PORTAL, PORTAL_PATH, "org.freedesktop.DBus.Properties", "Get",
        GLib.Variant("(ss)", (SCREENCAST, "AvailableCursorModes")),
        None, Gio.DBusCallFlags.NONE, -1, None).unpack()[0]
    return CURSOR_EMBEDDED if modes & CURSOR_EMBEDDED else CURSOR_HIDDEN


def pick_window():
    """Return the PipeWire node id of the window picked in the share picker."""
    session = portal_request("CreateSession", [], {
        "session_handle_token": GLib.Variant("s", f"windowcam{os.getpid()}"),
    })["session_handle"]
    portal_request("SelectSources", [("o", session)], {
        "types": GLib.Variant("u", SOURCE_WINDOW),
        "multiple": GLib.Variant("b", False),
        "cursor_mode": GLib.Variant("u", cursor_mode()),
    })
    streams = portal_request("Start", [("o", session), ("s", "")], {})["streams"]
    return streams[0][0]


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--device", default="/dev/video10")
    parser.add_argument("--size", default="1280x720",
                        help="camera frame size; the window is letterboxed into it")
    parser.add_argument("--fps", type=int, default=30)
    opts = parser.parse_args()
    width, height = opts.size.split("x")

    if not os.path.exists(opts.device):
        sys.exit(f"window-cam: {opts.device} missing (v4l2loopback not loaded?)")

    node = pick_window()
    # Fixed output caps: v4l2loopback cannot follow a window resize, so
    # videoscale letterboxes every frame into the same size. keepalive-time
    # repeats the last frame while the window sends none (hidden tab, idle).
    pipeline = [
        "gst-launch-1.0", "-q", "-e",
        "pipewiresrc", f"path={node}", "do-timestamp=true", "keepalive-time=500",
        "!", "videoconvert",
        "!", "videoscale", "add-borders=true",
        "!", "videorate",
        "!", f"video/x-raw,format=YUY2,width={width},height={height},"
             f"framerate={opts.fps}/1,pixel-aspect-ratio=1/1",
        "!", "v4l2sink", f"device={opts.device}", "sync=false",
    ]
    gst = subprocess.Popen(pipeline)

    def stop(_signum, _frame):
        if gst.poll() is None:
            gst.send_signal(signal.SIGINT)  # -e: EOS, then a clean exit

    signal.signal(signal.SIGINT, stop)
    signal.signal(signal.SIGTERM, stop)
    print(f"window-cam: streaming to {opts.device}, Ctrl+C to stop", file=sys.stderr)
    sys.exit(gst.wait())


if __name__ == "__main__":
    main()
