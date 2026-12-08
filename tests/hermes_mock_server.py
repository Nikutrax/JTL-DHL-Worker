# SPDX-License-Identifier: GPL-3.0-only
"""Synthetic Hermes HSI mock. Binds only to loopback; no external calls."""
import argparse
import base64
import json
import re
import socket
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs

PDF = base64.b64encode(b"%PDF-1.4 SYNTHETIC HERMES FIXTURE - NOT FOR SHIPPING").decode()
TOKEN = "fixture.hermes.mock"
orders = {}
lock = threading.Lock()

class Handler(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def send_json(self, status, value):
        data = json.dumps(value).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path == "/health":
            self.send_json(200, {"mock": True, "carrier": "HERMES"})
        else:
            self.send_json(404, {})

    def do_POST(self):
        try:
            size = int(self.headers.get("Content-Length", "0"))
            if not 0 <= size <= 32768:
                raise ValueError()
            raw = self.rfile.read(size)
            if self.path == "/authorization-facade/oauth2/access_token":
                if self.headers.get("Content-Type", "").split(";")[0] != "application/x-www-form-urlencoded":
                    self.send_json(415, {})
                    return
                form = parse_qs(raw.decode())
                if form != {"grant_type": ["client_credentials"], "client_id": ["fixture-id"], "client_secret": ["fixture-secret"]}:
                    self.send_json(400, {"error": "invalid_grant"})
                    return
                self.send_json(200, {"access_token": TOKEN, "token_type": "Bearer", "expires_in": 3600})
                return
            if self.headers.get("Authorization") != "Bearer " + TOKEN:
                self.send_json(401, {})
                return
            scenario = self.headers.get("X-Mock-Scenario", "")
            if self.path == "/services/hsi/shipmentorders":
                body = json.loads(raw)
                ref = body["clientReference"]
                if not re.fullmatch(r"P99[0-9]{5}", ref):
                    raise ValueError()
                if body["receiverName"] != {"firstname": "Mock", "lastname": "Test"}:
                    raise ValueError()
                if body["receiverAddress"] != {"street": "Teststrasse", "houseNumber": "1", "zipCode": "10115", "town": "Berlin", "countryCode": "DE"}:
                    raise ValueError()
                weight = body["parcel"]["parcelWeight"]
                if type(weight) is not int or not 1 <= weight <= 31500:
                    raise ValueError()
                order_id = "0000" + ref[1:]
                with lock:
                    if order_id in orders:
                        self.send_json(400, {"listOfResultCodes": [{"code": "fixture_duplicate"}]})
                        return
                    orders[order_id] = {"ref": ref, "label": False}
                if scenario == "disconnect-order":
                    self.connection.shutdown(socket.SHUT_RDWR)
                    self.close_connection = True
                    return
                self.send_json(200, {"shipmentOrderID": order_id, "listOfResultCodes": []})
                return
            match = re.fullmatch(r"/services/hsi/shipmentorders/([0-9]{11})/labels", self.path)
            if match:
                order_id = match.group(1)
                if self.headers.get("Accept") != "application/shippinglabel-pdf+json":
                    self.send_json(406, {})
                    return
                with lock:
                    entry = orders.get(order_id)
                    if entry is None or entry["label"]:
                        self.send_json(400, {"listOfResultCodes": [{"code": "fixture_duplicate_or_unknown"}]})
                        return
                    entry["label"] = True
                    tracking = "0000000" + entry["ref"][1:]
                if scenario == "disconnect-label":
                    self.connection.shutdown(socket.SHUT_RDWR)
                    self.close_connection = True
                    return
                label = "not-base64" if scenario == "bad-label" else PDF
                self.send_json(200, {"shipmentOrderID": order_id, "shipmentID": tracking, "labelMediatype": "application/pdf", "labelImage": label, "listOfResultCodes": []})
                return
            self.send_json(404, {})
        except (ValueError, KeyError, TypeError, UnicodeError):
            self.send_json(400, {"listOfResultCodes": [{"code": "fixture_invalid_request"}]})

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=18766)
    args = parser.parse_args()
    ThreadingHTTPServer(("127.0.0.1", args.port), Handler).serve_forever()
