import fcntl
import json
import os
import socket
import socketserver
import struct
import subprocess
import sys
import threading
import time
from datetime import datetime

DEVICE = os.environ.get("T3CAM_DEVICE", "/dev/video60")
SPLASH_DIR = os.environ.get("T3CAM_SPLASH", "")
RUN_DIR = os.environ.get("T3CAM_RUN", "/run/t3cam")
STATE_DIR = os.environ.get("T3CAM_STATE", "/var/lib/t3cam")
SOCKET = f"{RUN_DIR}/control"
SOCKET_GROUP = os.environ.get("T3CAM_GROUP", "wheel")
MOSQUITTO_PUB = os.environ.get("T3CAM_MOSQUITTO_PUB", "mosquitto_pub")

WIDTH, HEIGHT, FPS = 1280, 720, 30
CAPS = f"video/x-raw,format=YUY2,width={WIDTH},height={HEIGHT},framerate={FPS}/1"
CAMERA = (
    "icamerasrc ! video/x-raw,format=NV12,width=1280,height=720,framerate=30/1 "
    f"! videoconvert ! {CAPS} ! appsink name=sink emit-signals=true max-buffers=2 drop=true sync=false"
)

LINGER = 5.0
COOLDOWN = 1.0
WARM_TIMEOUT = 15.0
WARM_DARK_GRACE = 6.0
WARM_BRIGHT_Y = 24
STALL = 3.0
BACKOFF = [2, 5, 10, 30]

VIDIOC_SUBSCRIBE_EVENT = 0x4020565A
VIDIOC_DQEVENT = 0x80885659
V4L2_EVENT_SUB_FL_SEND_INITIAL = 1
V4L2_EVENT_PRI_CLIENT_USAGE = 0x08000000 + 0x08E00000 + 1
EVENT_SIZE = 136


def now():
    return time.monotonic()


def stamp():
    return datetime.now().astimezone().isoformat(timespec="milliseconds")


def log(msg):
    print(msg, file=sys.stderr, flush=True)


class Bus:
    def __init__(self):
        self.lock = threading.Lock()

    def _pub(self, args):
        try:
            subprocess.run([MOSQUITTO_PUB, "-h", "127.0.0.1", "-q", "1", *args], timeout=3,
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except Exception:
            pass

    def emit(self, topic, level, description, attention=False, data=None):
        body = {"timestamp": stamp(), "source": "t3cam", "level": level,
                "attention": attention, "description": description}
        if data:
            body["data"] = data
        threading.Thread(target=self._pub, args=(["-t", topic, "-m", json.dumps(body)],), daemon=True).start()

    def retain(self, topic, value):
        threading.Thread(target=self._pub, args=(["-r", "-t", topic, "-m", json.dumps(value)],), daemon=True).start()


class Daemon:
    def __init__(self):
        import gi
        gi.require_version("Gst", "1.0")
        gi.require_version("GstApp", "1.0")
        from gi.repository import GLib, Gst
        self.Gst, self.GLib = Gst, GLib
        Gst.init(None)

        self.bus = Bus()
        self.cond = threading.Condition()
        self.mode = self.load_mode()
        self.state = "off"
        self.consumers = 0
        self.linger_until = 0.0
        self.next_start = 0.0
        self.failures = 0
        self.last_error = None
        self.live_since = None
        self.last_frame = 0.0
        self.frames = 0
        self.bright = False
        self.cycle = False
        self.camera = None
        self.splash = {}
        self.splash_name = None

        self.out = Gst.parse_launch(
            f"appsrc name=src is-live=true format=time do-timestamp=true caps={CAPS} "
            f"! videoconvert ! video/x-raw,format=YUY2 ! queue max-size-buffers=3 max-size-time=0 max-size-bytes=0 leaky=downstream ! v4l2sink name=sink device={DEVICE} sync=false"
        )
        self.src = self.out.get_by_name("src")
        self.sink = self.out.get_by_name("sink")
        for name in ("off", "warming", "error"):
            self.splash[name] = self.load_splash(f"{SPLASH_DIR}/{name}.png")

    def load_mode(self):
        try:
            mode = open(f"{STATE_DIR}/mode").read().strip()
            return mode if mode in ("auto", "on", "off") else "auto"
        except OSError:
            return "auto"

    def save_mode(self):
        os.makedirs(STATE_DIR, exist_ok=True)
        with open(f"{STATE_DIR}/mode", "w") as f:
            f.write(self.mode + "\n")

    def load_splash(self, path):
        Gst = self.Gst
        p = Gst.parse_launch(
            f'filesrc location="{path}" ! pngdec ! videoconvert ! videoscale ! video/x-raw,format=YUY2,width={WIDTH},height={HEIGHT} ! appsink name=s'
        )
        p.set_state(Gst.State.PLAYING)
        sample = p.get_by_name("s").emit("pull-sample")
        p.set_state(Gst.State.NULL)
        if sample is None:
            raise RuntimeError(f"cannot load splash {path}")
        return self.retime(sample.get_buffer())

    def retime(self, buf):
        out = buf.copy_deep()
        out.pts = out.dts = out.duration = self.Gst.CLOCK_TIME_NONE
        return out

    def wanted(self):
        if self.mode == "on":
            return True
        if self.mode == "off":
            return False
        return self.consumers > 0 or now() < self.linger_until

    def snapshot(self):
        return {
            "mode": self.mode,
            "state": self.state,
            "consumers": self.consumers,
            "live_since": self.live_since,
            "failures": self.failures,
            "last_error": self.last_error,
            "device": DEVICE,
        }

    def set_state(self, state):
        if state == self.state:
            return
        prev, self.state = self.state, state
        log(f"state {prev} -> {state}")
        self.bus.retain("webcam/state", self.snapshot())
        if state == "live":
            self.bus.emit("webcam/live", "info", "Webcam is live.", data={"consumers": self.consumers})
        elif state == "off" and prev in ("live", "stopping"):
            self.bus.emit("webcam/off", "info", "Webcam turned off.")

    def splash_tick(self):
        if self.state != "live":
            if self.state == "failed":
                name = "error"
            elif self.state == "warming":
                name = "warming"
            else:
                name = "off"
            self.src.emit("push-buffer", self.splash[name])
        return True

    def on_sample(self, sink):
        sample = sink.emit("pull-sample")
        if sample is None:
            return self.Gst.FlowReturn.OK
        buf = sample.get_buffer()
        self.last_frame = now()
        self.frames += 1
        if not self.bright and self.frames % 5 == 0:
            ok, info = buf.map(self.Gst.MapFlags.READ)
            if ok:
                data = info.data
                step = max(2, (len(data) // 4000) & ~1)
                ys = data[0:len(data):step]
                if sum(ys) / max(1, len(ys)) >= WARM_BRIGHT_Y:
                    self.bright = True
                buf.unmap(info)
        if self.state == "live":
            self.src.emit("push-buffer", self.retime(buf))
        return self.Gst.FlowReturn.OK

    def camera_errors(self):
        if self.camera is None:
            return None
        msg = self.camera.get_bus().pop_filtered(self.Gst.MessageType.ERROR)
        if msg is None:
            return None
        err, _ = msg.parse_error()
        return err.message

    def start_camera(self):
        Gst = self.Gst
        self.set_state("warming")
        self.frames = 0
        self.bright = False
        self.last_frame = 0.0
        t0 = now()
        try:
            self.camera = Gst.parse_launch(CAMERA)
            self.camera.get_by_name("sink").connect("new-sample", self.on_sample)
            self.camera.set_state(Gst.State.PLAYING)
        except Exception as e:
            return self.fail(f"start: {e}")
        while True:
            time.sleep(0.05)
            err = self.camera_errors()
            if err:
                return self.fail(err)
            elapsed = now() - t0
            if self.bright or (self.frames > 0 and elapsed >= WARM_DARK_GRACE):
                break
            if elapsed >= WARM_TIMEOUT:
                return self.fail("no frames after warmup timeout" if self.frames == 0 else "warmup timeout")
        self.failures = 0
        self.last_error = None
        self.live_since = stamp()
        self.set_state("live")

    def stop_camera(self, next_state="off"):
        if self.camera is not None:
            if self.state != "failed":
                self.set_state("stopping")
            self.camera.set_state(self.Gst.State.NULL)
            self.camera = None
        self.live_since = None
        self.next_start = now() + COOLDOWN
        self.set_state(next_state)

    def fail(self, reason):
        log(f"camera failed: {reason}")
        self.failures += 1
        self.last_error = reason
        self.set_state("failed")
        self.stop_camera("failed")
        delay = BACKOFF[min(self.failures - 1, len(BACKOFF) - 1)]
        self.next_start = now() + delay
        stuck = self.failures >= 3
        self.bus.emit(
            "webcam/failed", "error" if stuck else "warn",
            f"Webcam failed ({reason}), retrying in {delay}s."
            + (" Run `t3os settings webcam reset` if it stays stuck." if stuck else ""),
            attention=stuck, data={"reason": reason, "failures": self.failures},
        )

    def controller(self):
        while True:
            with self.cond:
                self.cond.wait(0.25)
                cycle, self.cycle = self.cycle, False
            want = self.wanted()
            t = now()
            if self.state == "live":
                if not want or cycle:
                    self.stop_camera()
                elif t - self.last_frame > STALL:
                    self.fail("stream stalled")
            elif self.state in ("off", "failed"):
                if not want and self.state == "failed":
                    self.failures = 0
                    self.set_state("off")
                elif want and t >= self.next_start:
                    self.start_camera()

    def notify(self):
        with self.cond:
            self.cond.notify_all()

    def on_usage(self, count):
        prev = self.consumers
        self.consumers = count
        if count == 0 and prev > 0:
            self.linger_until = now() + LINGER
        log(f"consumers {prev} -> {count}")
        self.bus.retain("webcam/state", self.snapshot())
        self.notify()

    def subscribe(self):
        fd = self.sink.get_property("device-fd")
        sub = struct.pack("<III20x", V4L2_EVENT_PRI_CLIENT_USAGE, 0, V4L2_EVENT_SUB_FL_SEND_INITIAL)
        fcntl.ioctl(fd, VIDIOC_SUBSCRIBE_EVENT, sub)

        def on_event(fd, cond):
            while True:
                buf = bytearray(EVENT_SIZE)
                try:
                    fcntl.ioctl(fd, VIDIOC_DQEVENT, buf, True)
                except OSError:
                    break
                etype, = struct.unpack_from("<I", buf, 0)
                if etype == V4L2_EVENT_PRI_CLIENT_USAGE:
                    count, = struct.unpack_from("<I", buf, 8)
                    self.on_usage(count)
                pending, = struct.unpack_from("<I", buf, 72)
                if not pending:
                    break
            return True

        self.GLib.unix_fd_add_full(self.GLib.PRIORITY_DEFAULT, fd, self.GLib.IOCondition.PRI, on_event)

    def command(self, line):
        parts = line.split()
        if not parts:
            return {"error": "empty command"}
        cmd, args = parts[0], parts[1:]
        if cmd == "status":
            return self.snapshot()
        if cmd == "mode" and args and args[0] in ("auto", "on", "off"):
            if self.mode != args[0]:
                self.mode = args[0]
                self.save_mode()
                if self.mode == "auto" and self.consumers == 0:
                    self.linger_until = now() + LINGER
                self.bus.emit("webcam/mode", "info", f"Webcam set to {self.mode}.", data={"mode": self.mode})
                self.bus.retain("webcam/state", self.snapshot())
                self.notify()
            return self.snapshot()
        if cmd == "cycle":
            with self.cond:
                self.cycle = True
                self.failures = 0
                self.next_start = 0.0
                self.cond.notify_all()
            return {"ok": "camera will restart"}
        if cmd == "reset":
            flag = f"{RUN_DIR}/reset-drivers" if args[:1] == ["drivers"] else f"{RUN_DIR}/reset"
            open(flag, "w").close()
            self.bus.emit("webcam/reset", "warn", "Webcam relay resetting" + (" with driver reload." if "drivers" in flag else "."))
            threading.Timer(0.3, lambda: os._exit(75)).start()
            return {"ok": "resetting"}
        return {"error": f"unknown command: {line}"}

    def serve(self):
        daemon = self

        class Handler(socketserver.StreamRequestHandler):
            def handle(self):
                line = self.rfile.readline().decode(errors="replace").strip()
                try:
                    reply = daemon.command(line)
                except Exception as e:
                    reply = {"error": str(e)}
                self.wfile.write((json.dumps(reply) + "\n").encode())

        os.makedirs(RUN_DIR, exist_ok=True)
        try:
            os.unlink(SOCKET)
        except FileNotFoundError:
            pass
        server = socketserver.ThreadingUnixStreamServer(SOCKET, Handler)
        server.daemon_threads = True
        try:
            import grp
            os.chown(SOCKET, 0, grp.getgrnam(SOCKET_GROUP).gr_gid)
        except (KeyError, PermissionError):
            pass
        os.chmod(SOCKET, 0o660)
        threading.Thread(target=server.serve_forever, daemon=True).start()

    def run(self):
        Gst, GLib = self.Gst, self.GLib
        self.out.set_state(Gst.State.PLAYING)
        self.out.get_state(5 * Gst.SECOND)
        self.splash_tick()
        self.subscribe()
        GLib.timeout_add(1000 // 15, self.splash_tick)

        def on_out_error(bus, msg):
            err, _ = msg.parse_error()
            log(f"output pipeline error: {err.message}")
            self.bus.emit("webcam/failed", "error", f"Webcam output failed ({err.message}).", attention=True)
            os._exit(1)

        obus = self.out.get_bus()
        obus.add_signal_watch()
        obus.connect("message::error", on_out_error)

        self.serve()
        threading.Thread(target=self.controller, daemon=True).start()
        self.bus.retain("webcam/state", self.snapshot())
        log(f"t3cam running on {DEVICE}, mode {self.mode}")
        GLib.MainLoop().run()


def client(args):
    line = " ".join(args) if args else "status"
    try:
        s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        s.settimeout(5)
        s.connect(SOCKET)
    except OSError as e:
        print(f"t3cam: cannot reach {SOCKET}: {e}", file=sys.stderr)
        return 1
    s.sendall((line + "\n").encode())
    data = b""
    while not data.endswith(b"\n"):
        chunk = s.recv(4096)
        if not chunk:
            break
        data += chunk
    reply = json.loads(data or b"{}")
    if "error" in reply:
        print(f"t3cam: {reply['error']}", file=sys.stderr)
        return 1
    if "ok" in reply:
        print(reply["ok"])
    else:
        for k, v in reply.items():
            print(f"{k:11} {'-' if v is None else v}")
    return 0


if __name__ == "__main__":
    if sys.argv[1:2] == ["daemon"]:
        Daemon().run()
    else:
        sys.exit(client(sys.argv[1:]))
