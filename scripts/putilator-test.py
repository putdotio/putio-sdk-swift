import http.client
import json
import os
import re
import signal
import subprocess
import sys


def stop(number, _):
    raise SystemExit(128 + number)


def give_up(*_):
    raise TimeoutError("putilator did not start in 30 seconds")


def log_problems(port, secret):
    # http.client follows no redirects and uses no proxies, so the secret stays on loopback.
    connection = http.client.HTTPConnection("127.0.0.1", port, timeout=5)
    connection.request("GET", "/_putilator/log", headers={"Authorization": f"Bearer {secret}"})
    reply = connection.getresponse()
    if reply.status != 200:
        raise ValueError(f"HTTP {reply.status}")
    log = json.load(reply)

    if not log["requests"]:
        yield "putilator got no requests"
    if log["dropped"] != 0:
        yield f"putilator dropped {log['dropped']} requests from its log"
    for entry in log["requests"]:
        if entry["unknown"] is not False or entry["unknown_options"]:
            shown = ("method", "path", "operation", "status", "unknown_options")
            yield f"putilator does not know all of {({name: entry[name] for name in shown})}"


signal.signal(signal.SIGTERM, stop)
signal.signal(signal.SIGALRM, give_up)

with subprocess.Popen(["putilator", "--json", "--port", "0", "start"], stdout=subprocess.PIPE) as server:
    try:
        signal.alarm(30)
        started = json.loads(server.stdout.readline())
        signal.alarm(0)
        origin = re.fullmatch(r"http://127\.0\.0\.1:([0-9]+)", started["url"])
        token = started["token"]
        if not origin or not token.strip():
            raise ValueError("Expected a loopback putilator server and a test token")

        result = subprocess.run(
            ["swift", "test", "--filter", "PutilatorTests/"],
            env={**os.environ, "PUTILATOR_PORT": origin[1], "PUTILATOR_TOKEN": token},
        )
        try:
            problems = list(log_problems(int(origin[1]), started["secret"]))
        except Exception as error:
            problems = [f"Could not check the putilator request log: {error!r}"]
        for problem in problems:
            print(problem, file=sys.stderr)
        raise SystemExit(result.returncode or int(bool(problems)))
    finally:
        # A second interrupt must not skip the kill and leave Popen waiting forever.
        signal.pthread_sigmask(signal.SIG_BLOCK, {signal.SIGTERM, signal.SIGINT, signal.SIGALRM})
        server.terminate()
        try:
            server.wait(5)
        except subprocess.TimeoutExpired:
            server.kill()
