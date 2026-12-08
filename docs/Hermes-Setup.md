# Hermes HSI – v1.19 development

Status: isolated offline fixtures only, not a shipping release.

Sources: Hermes HSI Order API (2026-12-02), Business Customer Authentication (2026-12-04), Shipment Event API (2026-12-02). Official portal: https://de-api.hermesworld.com/docs/

- OAuth request construction and token validation: Carriers/Hermes-Auth.psm1.
- Domestic request mapping: Carriers/Hermes-Adapter.psm1. Weight in grams, optional parcel class and volume in decilitres; package reference max 20 characters. Contract-specific parcel requirements are not yet established.
- Known ParcelShop ID: SELECT_BY_ID with customer email notification. ParcelShopFinder is optional and deferred. DHL stations are not valid Hermes destinations.
- Two stages: POST /shipmentorders, persist the returned order ID, then POST /shipmentorders/{shipmentOrderID}/labels with Accept application/shippinglabel-pdf+json.
- Normalization accepts only Mock and requires matching order ID, BC14 or BC20 shipment ID and a PDF envelope. CarrierTrackingId currently carries the HSI order ID in this fixture adapter; downstream mapping must be reviewed before integration.
- Unknown or warning responses require reconciliation; no automatic retry, label or tracking publication. Success-code and ID conventions are deliberately conservative until real acceptance. PDF envelope check is not full PDF or barcode validation.
- Order ID is constrained to 11 digits for fixtures, based on the referenced-order schema. Verify actual order response format in sandbox.
- The 15-character shipmentID maximum in the label response schema conflicts with the documented BC20 pattern. Verify both variants with Hermes.

## Authentication architecture decision (2026-12-08)

Preferred deployment: each Hermes business customer operates their own local worker using their own Hermes-issued client ID and client secret via the OAuth2 Client Credentials Grant. No central NikuTRAX token broker, no shared software-provider credentials, no transfer of customer credentials to NikuTRAX. This is a proposed architecture, not a confirmed Hermes authorization or exemption from partner fees.

- Store credentials locally, protected for the Windows account running the worker (Hermes-Credentials.psm1, tested with synthetic data); never in public configuration, source code, logs, or test fixtures.
- Obtain and cache a bearer token in memory; renew before expiry (mock session tested, live transport not enabled). No refresh token is expected for this grant.
- Keep Sandbox and Production credentials and approved endpoints separate. No live dispatch until acceptance.
- The existing offline authorization-code and token-exchange helpers are retained for reference, but are not the planned default or enabled shipping flows. Do not implement the deprecated password grant.
- Obtain written confirmation from Hermes that locally installed open-source software may use the customer's own credentials directly without SSP token exchange. If Hermes requires SSP classification, stop and review the deployment model and fees; do not distribute a shared secret or bypass authorization.

## Production gates

No live transport, productive booking, production reservation, CSV dispatch, print or JTL import is enabled for Hermes. Local mock HTTP and persistent journal/CSV harness are implemented separately. Do not configure production endpoints or use genuine credentials in fixtures. Never distribute a shared software-provider client secret. Obtain Hermes-approved authentication model, sandbox endpoints and credentials, contract-specific parcel rules, and written approval of services before integration. Persist reservation before dispatch, persist order ID before label request, and reconcile ambiguous results without rebooking. Return-order and PDF/QR response helpers are implemented as fixtures; real returns, recovery procedures, international shipments, routing and GUI integration require further validation.

## Offline test scope

- Hermes-Credentials.psm1: Windows DPAPI, encrypted environment binding and create-new storage. Use a private local directory with appropriate ACLs under the worker's Windows account; no general NAS/SMB security claim.
- Hermes-MockToken.psm1: client-credentials token caching, early renewal and invalidation with a supplied fixture transport.
- Hermes-Returns.psm1: three documented request variants, PDF and QR MIME types. Return shipment ID specification is ambiguous (AN (11) in the return response, BC14/BC20 in linked shipment schemas); only conservative fixture IDs accepted. PDF/PNG signatures are envelope checks, not full document validation. QR artifacts must not be sent to PDF print queue.
- Hermes-MockBooking.psm1: persistent reservation, order ID, label intent, PDF hash and review evidence; no blind retry after an uncertain order or label call.
- Hermes-ShipmentInfo.psm1: shipment info request and per-event GOODS_ISSUE classification, no automatic tracking polling.
- tests/hermes_mock_server.py and tests/Invoke-Hermes-MockCsv.ps1: fixed loopback endpoint, synthetic addresses, dedicated temporary workspace, shared package state/lock with DHL/GLS mock harness, CSV publication and restart checks. CSV_PUBLISHED_UNCONFIRMED is not a JTL import confirmation. No printer jobs.
- All Windows tests are defined in hermes-tests.yml; check the Actions run for the specific commit before claiming test success.

## Required from Hermes before live implementation

Written approval of decentralized client-credentials access, actual sandbox token and HSI URLs, a business-customer sandbox client ID and secret, enabled products/services (including returns and parcelshop if needed), expected order and shipment ID formats, contract-specific parcel weight/volume/class rules, and documented reconciliation/label-retrieval procedure after an uncertain POST. The mock fixture server is not proof of actual Hermes API compatibility. Do not send secrets via public tickets, commits or chat logs.

## GUI, printing and acceptance checkpoint

The v1.19-dev GUI now has Hermes shipping-method mapping, separate DPAPI credential entry for Sandbox/Production, a separate Hermes draft print profile for shipments and returns, and a carrier-specific folder layout. Hermes print intents are mock-only and are never forwarded to the production PrintAgent. Existing DHL/GLS configuration and live dispatch remain separate.

The canonical worker recognizes Hermes routes but unconditionally rejects all Hermes dispatch before DHL product mapping or booking. Even HermesDispatchEnabled=true does not authorize dispatch. Installer defaults remain disabled.

Hermes-Reconciliation.psm1 prepares read-only order lookups by known order ID or narrow date range and classifies evidence against the expected client and package reference. A unique match is still a review case; a missing order does not authorize a retry. No automatic label recovery or tracking publication is enabled based on lookup evidence alone.

Verified regression checkpoint: cf5828c1a78ba2bd49e6d89f9c8985fc49f7275c (all six workflows successful). Later GUI and worker-guard changes need their own CI confirmation.

Next external dependency: Hermes confirmation of direct customer-owned Client Credentials access, sandbox endpoints and credentials, contract-specific product parameters and recovery rules. The first live milestone is a sandbox domestic order plus actual PDF and tracking ID; no production enablement, print release, international shipments or live returns until separately validated.
