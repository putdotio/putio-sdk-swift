import json
import os
import re
import subprocess


with subprocess.Popen(["putemu", "--json", "--port", "0", "start"], stdout=subprocess.PIPE) as server:
    try:
        started = json.loads(server.stdout.readline())
        origin = re.fullmatch(r"http://127\.0\.0\.1:([0-9]+)", started["url"])
        token = started["token"]
        if not origin or not token.strip():
            raise ValueError("Expected a loopback putemu server and a test token")

        result = subprocess.run(
            ["swift", "test", "--filter", "PutemuTests/"],
            env={**os.environ, "PUTEMU_PORT": origin[1], "PUTEMU_TOKEN": token},
        )
        raise SystemExit(result.returncode)
    finally:
        server.terminate()
