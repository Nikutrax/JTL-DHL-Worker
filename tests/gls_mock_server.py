# SPDX-License-Identifier: GPL-3.0-only
"""Local-only synthetic ShipIT simulator. Never forwards requests."""
import argparse
import base64
import json
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import parse_qs

PREFIX = "/shipit-farm/v1/backend/rs"
TOKEN = "mock-only-token"
MEDIA = "application/glsVersion1+json"


def mock_pdf():
    stream = b"BT /F1 20 Tf 35 180 Td (MOCK - NICHT VERSENDEN) Tj ET"
    objects = [
        b"<< /Type /Catalog /Pages 2 0 R >>",
        b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
        b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 400 250] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>",
        b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
        b"<< /Length " + str(len(stream)).encode() + b" >>\nstream\n" + stream + b"\nendstream",
    ]
    pdf = bytearray(b"%PDF-1.4\n")
    offsets = [0]
    for i, obj in enumerate(objects, 1):
        offsets.append(len(pdf))
        pdf.extend(f"{i} 0 obj\n".encode() + obj + b"\nendobj\n")
    xref = len(pdf)
    pdf.extend(f"xref\n0 {len(offsets)}\n0000000000 65535 f \n".encode())
    for offset in offsets[1:]:
        pdf.extend(f"{offset:010d} 00000 n \n".encode())
    pdf.extend(f"trailer\n<< /Size {len(offsets)} /Root 1 0 R >>\nstartxref\n{xref}\n%%EOF\n".encode())
    return base64.b64encode(pdf).decode()


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass  # no body, credentials, or request logs

    def reply(self, status, data, media=MEDIA):
        payload = json.dumps(data).encode()
        self.send_response(status)
        self.send_header("Content-Type", media)
        self.send_header("Content-Length", str(len(payload)))
        if status == 401:
            self.send_header("WWW-Authenticate", "Bearer")
        self.end_headers()
        self.wfile.write(payload)

    def do_GET(self):
        if self.path == "/health":
            self.reply(200, {"mock": True})
        else:
            self.reply(404, {"error": "mock route not found"})

    def do_POST(self):
        try:
            n = int(self.headers.get("Content-Length", "0"))
            if not 0 <= n <= 65536:
                self.reply(413, {"error": "mock body too large"})
                return
            raw = self.rfile.read(n)
            if self.path == "/oauth2/v2/token":
                form = parse_qs(raw.decode())
                if (form.get("client_id") != ["mock-client"] or
                    form.get("client_secret") != ["mock-secret"] or
                    form.get("grant_type") != ["client_credentials"]):
                    self.reply(401, {"error": "invalid_client"})
                else:
                    self.reply(200, {"access_token": TOKEN, "token_type": "Bearer", "expires_in": 14400}, "application/json")
                return
            if self.headers.get("Authorization") != "Bearer " + TOKEN:
                self.reply(401, {"error": "mock unauthorized"})
                return
            body = json.loads(raw or b"{}")
            scenario = self.headers.get("X-Mock-Scenario", "")
            if scenario in ("400", "401", "403", "429", "500", "503"):
                self.reply(int(scenario), {"error": "injected mock error"})
                return
            if self.path == PREFIX + "/shipments/allowedservices":
                self.reply(200, {"AllowedServices": [{"ProductName": "PARCEL", "ServiceName": "MOCK"}]})
                return
            if self.path in (PREFIX + "/shipments/validate", PREFIX + "/shipments"):
                shipment = body["Shipment"]
                units = shipment["ShipmentUnit"]
                addr = shipment["Consignee"]["Address"]
                valid = (shipment["Product"] == "PARCEL" and
                         shipment["Shipper"]["ContactID"] == "MOCK-CONTACT" and
                         addr["CountryCode"] == "DE" and len(units) == 1 and
                         units[0]["Weight"] > 0 and
                         all(addr.get(k) for k in ("Name1", "Street", "City", "Zipcode")))
                if self.path.endswith("/validate"):
                    self.reply(200, {"Success": valid, "ValidationResult": {"Issues": [] if valid else [{"Message": "mock invalid"}]}})
                    return
                if not valid:
                    self.reply(400, {"error": "mock invalid shipment"})
                    return
                ref = units[0]["ShipmentUnitReference"][0]
                if ref in self.server.bookings:
                    self.reply(409, {"error": "duplicate mock reference"})
                    return
                serial = len(self.server.bookings) + 1
                track = f"MOCKTRACK{serial:06}"
                self.server.bookings[ref] = track
                if scenario == "disconnect-after-booking":
                    self.close_connection = True
                    return
                if scenario == "malformed-after-booking":
                    self.reply(200, {"CreatedShipment": {"ParcelData": [{"ParcelNumber": f"MOCKPARCEL{serial:06}", "TrackID": track}], "PrintData": []}})
                    return
                data = mock_pdf()
                self.reply(200, {"CreatedShipment": {"CustomerID": "MOCK", "PickupLocation": "MOCK",
                    "ParcelData": [{"ParcelNumber": f"MOCKPARCEL{serial:06}", "TrackID": track}],
                    "PrintData": [{"LabelFormat": "PDF", "Data": data if scenario == "scalar-pdf" else [data]}]}})
                return
            if self.path.startswith(PREFIX + "/shipments/cancel/"):
                track = self.path.rsplit("/", 1)[-1]
                if track not in self.server.bookings.values():
                    self.reply(404, {"error": "unknown mock track"})
                else:
                    self.server.cancelled.add(track)
                    self.reply(200, {"MockCancelled": True})
                return
            self.reply(404, {"error": "mock route not found"})
        except (ValueError, KeyError, TypeError, IndexError):
            self.reply(400, {"error": "invalid mock request"})


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=18765)
    args = parser.parse_args()
    with HTTPServer(("127.0.0.1", args.port), Handler) as server:
        server.bookings = {}
        server.cancelled = set()
        server.serve_forever()
