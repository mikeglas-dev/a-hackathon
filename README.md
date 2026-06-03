# AI Demo Builder for OCI Sellers

Hackathon demo app for generating a customer-specific OCI AI proof pack.

## Demo Scenario

Primary user: Oracle field engineer / OCI seller.

Customer scenario: Paramount / Pluto TV content operations.

Use case: create a new themed FAST channel called "Classic Sitcom Comfort TV" from a messy fictional sitcom catalog.

## Run Locally

```powershell
node serve-demo.js
```

Open the URL printed by the server. The server starts at `http://127.0.0.1:8765/` and automatically tries the next port if that one is busy.

In this workspace, the running server selected:

```text
http://127.0.0.1:8766/
```

## Judge Verification Path

1. Open the demo URL.
2. Review the seller inputs for Paramount / Pluto TV.
3. Review the 12-item fictional sitcom catalog.
4. Click `Generate Channel Proof Pack`.
5. Watch the simulated OCI pipeline trace.
6. Verify the generated output includes:
   - channel concept
   - accepted lineup reasoning
   - rejected title reasoning
   - proof metrics
   - OCI architecture
   - Paramount meeting talk track
7. Use `Copy` or `Export` to inspect the generated proof-pack artifact.

## Source Files

- `index.html` - app shell and seller workflow
- `styles.css` - responsive product UI
- `app.js` - catalog rendering, pipeline trace, and proof-pack generation
- `classic_sitcom_comfort_catalog.json` - fictional 12-item demo catalog
- `serve-demo.js` - local static server
- `AI_Demo_Builder_for_OCI_Sellers_Design.md` - office-hours design doc

## Simulation Boundary

This is a hybrid hackathon demo. The app is real and verifiable, but the heavy OCI media pipeline is simulated for speed and reliability.

The target architecture maps the simulated stages to real OCI services:

- OCI Object Storage
- OCI Media Flow
- OCI Speech
- OCI Vision / Language
- Oracle AI Vector Search
- OCI Generative AI
