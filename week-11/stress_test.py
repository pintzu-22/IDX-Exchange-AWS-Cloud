
import urllib.request
import concurrent.futures
import time
import os

url = os.environ["TEST_URL"]
end = time.time() + 300

def load(worker_id):
    count = 0
    errors = 0

    while time.time() < end:
        try:
            with urllib.request.urlopen(url, timeout=5) as response:
                response.read()
            count += 1

            if count % 100 == 0:
                print(f"Worker {worker_id}: {count} requests", flush=True)

        except Exception:
            errors += 1

    return count, errors

print("Starting stress test (300 seconds)...", flush=True)

with concurrent.futures.ThreadPoolExecutor(max_workers=40) as executor:
    results = list(executor.map(load, range(40)))

print("Total successful requests:", sum(r[0] for r in results))
print("Total failed requests:", sum(r[1] for r in results))
print("Stress test completed.")
