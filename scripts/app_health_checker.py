#!/usr/bin/env python3
"""Report whether a web application is UP or DOWN from its HTTP status code.

UP   = a 2xx response (redirects are followed first).
DOWN = 4xx/5xx, timeout, refused connection, DNS or TLS failure.
Exit code: 0 if the last check was UP, otherwise 1.
"""
import argparse
import logging
import ssl
import sys
import time
import urllib.error
import urllib.request
from http.client import HTTPException


def check(url, timeout, context):
    """Return (is_up, detail, elapsed_seconds)."""
    start = time.monotonic()
    try:
        with urllib.request.urlopen(url, timeout=timeout, context=context) as response:
            is_up, detail = 200 <= response.status < 300, f"HTTP {response.status}"
    except urllib.error.HTTPError as error:
        is_up, detail = False, f"HTTP {error.code}"
    except (OSError, HTTPException) as error:  # URLError is an OSError
        is_up, detail = False, str(getattr(error, "reason", error))
    return is_up, detail, time.monotonic() - start


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("url", help="e.g. https://wisecow.local")
    parser.add_argument("--timeout", type=float, default=5, help="seconds per request")
    parser.add_argument("--interval", type=float, default=10, help="seconds between checks")
    parser.add_argument("--count", type=int, default=1, help="number of checks, 0 = run forever")
    parser.add_argument("--log-file", help="also write results to this file")
    parser.add_argument("--insecure", action="store_true", help="accept self-signed certificates")
    args = parser.parse_args()

    if not args.url.startswith(("http://", "https://")):
        parser.error("url must start with http:// or https://")

    handlers = [logging.StreamHandler()]
    if args.log_file:
        handlers.append(logging.FileHandler(args.log_file))
    logging.basicConfig(format="%(asctime)s %(message)s", level=logging.INFO, handlers=handlers)

    context = ssl.create_default_context()
    if args.insecure:
        context.check_hostname = False
        context.verify_mode = ssl.CERT_NONE

    total = successes = 0
    is_up = False
    try:
        while args.count == 0 or total < args.count:
            if total:
                time.sleep(args.interval)
            is_up, detail, elapsed = check(args.url, args.timeout, context)
            total += 1
            successes += is_up
            logging.info("%s %s (%s, %.2fs)", "UP  " if is_up else "DOWN", args.url, detail, elapsed)
    except KeyboardInterrupt:
        pass

    if total > 1:
        logging.info("Uptime: %.1f%% (%d/%d checks)", 100 * successes / total, successes, total)
    return 0 if is_up else 1


if __name__ == "__main__":
    sys.exit(main())
