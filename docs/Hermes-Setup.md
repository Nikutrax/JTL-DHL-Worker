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

## Production gates

No transport, booking, persistent reservation, CSV dispatch, print or JTL import is implemented for Hermes. Do not configure production endpoints or use genuine credentials in fixtures. Never distribute a shared software-provider client secret. Obtain Hermes-approved authentication model, sandbox endpoints and credentials, contract-specific parcel rules, and written approval of services before integration. Persist reservation before dispatch, persist order ID before label request, and reconcile ambiguous results without rebooking. Returns, lifecycle recovery, international shipments, routing and GUI integration are separate stages.

Tests: tests/Test-Hermes-Auth.ps1 and tests/Test-Hermes-Adapter.ps1, via hermes-tests.yml.
