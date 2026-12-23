import asyncio
import json
import uuid
from datetime import datetime
from bleak import BleakClient, BleakScanner

SERVICE_UUID = "7b6e0001-7a4b-4d31-9a2c-5e7f4b110001"
CHAT_UUID = "7b6e0002-7a4b-4d31-9a2c-5e7f4b110001"
DEVICE_NAME = "FREQUENCY-iPhone"


def show_packet(_, data: bytearray):
    try:
        packet = json.loads(bytes(data).decode("utf-8"))
        if packet.get("type") == "message":
            print(f"\n[iPhone] {packet.get('text', '')}")
            print("You> ", end="", flush=True)
        elif packet.get("type") == "ack":
            print(f"\n[iPhone] {packet.get('text', 'Acknowledged')}")
            print("You> ", end="", flush=True)
    except Exception:
        print("\n[Bluetooth] Received an unrecognized packet")
        print("You> ", end="", flush=True)


async def main():
    print("FREQUENCY Windows companion — BLE text MVP")
    print("Turn on Bluetooth on Windows and keep FREQUENCY open on the iPhone.")
    print("Searching for FREQUENCY-iPhone…")
    device = await BleakScanner.find_device_by_filter(
        lambda d, adv: SERVICE_UUID in [u.lower() for u in (adv.service_uuids or [])]
        or (d.name or "").startswith(DEVICE_NAME), timeout=25.0
    )
    if device is None:
        print("No iPhone found. Check Bluetooth, keep the iPhone app in the foreground, and retry.")
        return

    print(f"Found {device.name or 'FREQUENCY device'} ({device.address}). Connecting…")
    async with BleakClient(device, timeout=25.0) as client:
        if not client.is_connected:
            print("Connection failed.")
            return
        print("Connected. You can now exchange text messages. Type /quit to exit.")
        await client.start_notify(CHAT_UUID, show_packet)
        while True:
            text = await asyncio.to_thread(input, "You> ")
            if text.strip().lower() == "/quit":
                break
            if not text.strip():
                continue
            packet = {"type": "message", "id": str(uuid.uuid4()), "text": text[:500], "time": datetime.utcnow().isoformat()}
            raw = json.dumps(packet, separators=(",", ":")).encode("utf-8")
            # BLE ATT payload is commonly smaller than a long chat message. Keep MVP
            # messages short enough to fit safely in a single write.
            if len(raw) > 180:
                print("Message is too long for this first BLE prototype. Keep it shorter (about 100 characters).")
                continue
            await client.write_gatt_char(CHAT_UUID, raw, response=True)


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        print("\nDisconnected.")
