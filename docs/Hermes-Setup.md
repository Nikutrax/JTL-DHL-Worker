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

- Store credentials locally, protected for the Windows account running the worker (planned DPAPI integration); never in public configuration, source code, logs, or test fixtures.
- Obtain and cache a bearer token in memory; renew before expiry. No refresh token is expected for this grant.
- Keep Sandbox and Production credentials and approved endpoints separate. No live dispatch until acceptance.
- The existing offline authorization-code and token-exchange helpers are retained for reference, but are not the planned default or enabled shipping flows. Do not implement the deprecated password grant.
- Obtain written confirmation from Hermes that locally installed open-source software may use the customer's own credentials directly without SSP token exchange. If Hermes requires SSP classification, stop and review the deployment model and fees; do not distribute a shared secret or bypass authorization.

## Production gates

No transport, booking, persistent reservation, CSV dispatch, print or JTL import is implemented for Hermes. Do not configure production endpoints or use genuine credentials in fixtures. Never distribute a shared software-provider client secret. Obtain Hermes-approved authentication model, sandbox endpoints and credentials, contract-specific parcel rules, and written approval of services before integration. Persist reservation before dispatch, persist order ID before label request, and reconcile ambiguous results without rebooking. Returns, lifecycle recovery, international shipments, routing and GUI integration are separate stages.

Tests: tests/Test-Hermes-Auth.ps1 and tests/Test-Hermes-Adapter.ps1, via hermes-tests.yml.
