import urllib.request
import concurrent.futures
import time
import os

url = os.environ["TEST_URL"]

WORKERS = 2
DURATION = 300

end = time.time() + DURATION

def load(worker_id):
    count = 0
    errors = 0

    while time.time() < end:
        try:
            with urllib.request.urlopen(url, timeout=15) as response:
                response.read()

            count += 1
            print(f"Worker {worker_id}: {count} requests", flush=True)

        except Exception as e:
            errors += 1
            print(f"Worker {worker_id}: {e}", flush=True)
            break

    return count, errors

print(f"Starting stress test ({DURATION} seconds)...", flush=True)

with concurrent.futures.ThreadPoolExecutor(max_workers=WORKERS) as executor:
    results = list(executor.map(load, range(WORKERS)))

print("Total successful requests:", sum(r[0] for r in results))
print("Total failed requests:", sum(r[1] for r in results))
print("Stress test completed.")