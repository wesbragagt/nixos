#!/usr/bin/env python3
import asyncio
import json
import sys
import time
import os
from pathlib import Path
import uuid as uuidlib
from datetime import datetime, timezone
import duckdb
from bleak import BleakClient, BleakScanner


def uuid(short):
    return f"0000{short}-0000-1000-8000-00805f9b34fb"


class Pad:
    def __init__(self):
        self.client = None
        self.state = None
        self.speed = None
        self.steps = None
        self.updated = 0
        self.speed_updated = 0
        self.reply = None
        self.control = False
        self.busy = False
        self.walk_id = None
        self.last_elapsed = None
        self.database = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "walking-pad" / "walks.duckdb"
        self.database.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
        with duckdb.connect(str(self.database)) as db:
            db.execute("""CREATE TABLE IF NOT EXISTS readings (
                walk_id UUID, observed_at TIMESTAMPTZ, status UTINYINT,
                elapsed_seconds USMALLINT, speed_mph DOUBLE, distance_miles DOUBLE,
                calories_kcal DOUBLE, steps USMALLINT
            )""")
        os.chmod(self.database, 0o600)

    def emit(self, message=""):
        print(json.dumps({"connected": bool(self.client and self.client.is_connected), "state": self.state,
                          "speed": self.speed, "steps": self.steps, "fresh": time.monotonic() - self.updated < 3,
                          "speedFresh": time.monotonic() - self.speed_updated < 3,
                          "busy": self.busy, "message": message}), flush=True)

    def disconnected(self, client):
        self.client = None
        self.state = None
        self.speed = None
        self.steps = None
        self.control = False
        self.emit("Disconnected")

    def status(self, _, data):
        if len(data) >= 4 and data[:2] == b"\x02\x51":
            self.state = data[2]
            if len(data) >= 25 and self.state in (3, 4, 10):
                self.steps = int.from_bytes(data[11:13], "little")
            elif self.state == 0:
                self.steps = None
            if len(data) >= 25 and self.state in (1, 3, 4, 10):
                self.record(data)
            elif self.state in (0, 6):
                self.walk_id = None
                self.last_elapsed = None
            self.updated = time.monotonic()
            self.emit()

    def record(self, data):
        elapsed = int.from_bytes(data[5:7], "little")
        if self.walk_id is None or (self.last_elapsed is not None and elapsed < self.last_elapsed):
            self.walk_id = str(uuidlib.uuid4())
        self.last_elapsed = elapsed
        values = [self.walk_id, datetime.now(timezone.utc), self.state, elapsed,
                  int.from_bytes(data[3:5], "little") / 10,
                  int.from_bytes(data[7:9], "little") / 100,
                  int.from_bytes(data[9:11], "little") / 10,
                  int.from_bytes(data[11:13], "little")]
        try:
            with duckdb.connect(str(self.database)) as db:
                db.execute("INSERT INTO readings VALUES (?, ?, ?, ?, ?, ?, ?, ?)", values)
        except duckdb.Error as exc:
            self.emit(f"Could not save walk: {exc}")

    def telemetry(self, _, data):
        if len(data) >= 4 and not data[0] & 1:
            self.speed = int.from_bytes(data[2:4], "little") / 100
            self.speed_updated = time.monotonic()
            self.emit()

    def indication(self, _, data):
        if len(data) >= 3 and data[0] == 0x80 and self.reply and not self.reply.done():
            self.reply.set_result(bytes(data))

    async def connect(self):
        if self.client:
            return
        device = await BleakScanner.find_device_by_filter(lambda d, a: d.name == "URTM059", timeout=12)
        if not device:
            raise RuntimeError("Pad not found. Close the phone app and try again.")
        self.client = BleakClient(device, disconnected_callback=self.disconnected)
        await self.client.connect()
        # BlueZ negotiates the ATT MTU through AcquireWrite or AcquireNotify.
        await self.client._backend._acquire_mtu()
        if self.client.mtu_size < 28:
            raise RuntimeError("Bluetooth MTU is too small for walking pad telemetry")
        await self.client.start_notify(uuid("fff1"), self.status)
        await self.client.start_notify(uuid("2acd"), self.telemetry)
        await self.client.start_notify(uuid("2ad9"), self.indication)
        await self.client.write_gatt_char(uuid("fff2"), bytes.fromhex("02 51 0b 03"), response=True)
        await self.client.write_gatt_char(uuid("fff2"), bytes.fromhex("02 50 03 09 03"), response=True)
        self.emit("Connected. Keep the remote nearby.")

    async def write(self, frame):
        self.reply = asyncio.get_running_loop().create_future()
        await self.client.write_gatt_char(uuid("2ad9"), frame, response=True)
        reply = await asyncio.wait_for(self.reply, 3)
        if reply[1] != frame[0] or reply[2] != 1:
            raise RuntimeError(f"Pad rejected command (result {reply[2]:02x})")

    async def command(self, action):
        if not self.client or not self.client.is_connected:
            raise RuntimeError("Not connected")
        fresh = time.monotonic() - self.updated < 3
        running = fresh and self.state == 3 and self.speed is not None and time.monotonic() - self.speed_updated < 3
        if action == "start" and fresh and self.state in (0, 10):
            frame = b"\x07"
        elif action == "pause" and fresh and self.state == 3:
            frame = b"\x08\x02"
        elif action == "stop":
            frame = b"\x08\x01"
        elif action in ("slower", "faster") and running:
            mph = round(self.speed / 1.609344, 1) + (-0.1 if action == "slower" else 0.1)
            target = round(max(0.6, min(4.0, mph)) * 1.609344 * 100)
            frame = b"\x02" + target.to_bytes(2, "little")
        else:
            raise RuntimeError("Action unavailable for current pad state")
        if not self.control:
            await self.write(b"\x00")
            self.control = True
        await self.write(frame)
        self.emit("Command accepted. Bluetooth is not an emergency stop.")

    async def run(self):
        self.emit("Connect with the belt clear and remote nearby.")
        while True:
            line = await asyncio.to_thread(sys.stdin.readline)
            if not line:
                break
            action = line.strip()
            self.busy = True
            self.emit()
            try:
                if action == "connect":
                    await self.connect()
                elif action == "disconnect":
                    if self.client:
                        await self.client.disconnect()
                else:
                    await self.command(action)
            except Exception as exc:
                if action == "connect" and self.client:
                    try:
                        await self.client.disconnect()
                    except Exception:
                        pass
                    self.client = None
                self.emit(f"{exc}. Check the pad before retrying.")
            finally:
                self.busy = False
                self.emit()


async def main():
    pad = Pad()
    async def heartbeat():
        while True:
            await asyncio.sleep(1)
            pad.emit()
    task = asyncio.create_task(heartbeat())
    try:
        await pad.run()
    finally:
        task.cancel()
        if pad.client and pad.client.is_connected:
            await pad.client.disconnect()


if __name__ == "__main__":
    asyncio.run(main())
