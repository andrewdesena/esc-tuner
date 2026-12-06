"""Explicit synthetic WebSocket fixture; validates real transport + reconnect."""
import asyncio
import json
import os
from pathlib import Path
import websockets

async def main():
    connections = 0
    async def handler(ws):
        nonlocal connections
        connections += 1
        number = connections
        try:
            for i in range(100):
                await ws.send(json.dumps({"rpm": 15000 if number == 1 else 16000,
                                          "current": 25.5, "voltage": 11.2, "temperature": 45}))
                await asyncio.sleep(0.1)
                if number == 1 and i == 3:
                    await ws.close()
                    return
        except websockets.ConnectionClosed:
            pass
    async with websockets.serve(handler, "127.0.0.1", 0) as server:
        port = next(iter(server.sockets)).getsockname()[1]
        env = dict(os.environ, TELEMETRY_TEST_WS=f"ws://127.0.0.1:{port}/ws")
        root = Path(__file__).resolve().parents[1]
        proc = await asyncio.create_subprocess_exec("swift", "test", "--package-path", str(root / "ios"), env=env)
        result = await proc.wait()
        print(f"Loopback fixture accepted {connections} connections")
        if result != 0 or connections < 2:
            raise SystemExit(result or 1)

if __name__ == "__main__":
    asyncio.run(main())
