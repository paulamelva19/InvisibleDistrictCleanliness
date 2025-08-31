# Invisible District Cleanliness (ZAMA FHEVM)

> Crowd‑sourced **noise & trash** ratings with **Fully Homomorphic Encryption** on ZAMA FHEVM. Residents submit scores **privately**; the contract publishes **only a district label**: `0 = BAD`, `1 = OK`, `2 = CLEAN`.

---

## ✨ What this project solves

Traditional feedback apps leak granular data. Here, each resident encrypts their ratings; the smart contract aggregates them **homomorphically** and releases **only** a coarse cleanliness label per district. No individual complaints, sums, or counts are revealed on-chain.

---

## 🧠 Architecture

* **Smart Contract (ZAMA FHEVM)** — collects encrypted scores and computes the label on-chain using official ZAMA Solidity library (`@fhevm/solidity`).
  **Deployed (Sepolia):** `0xa6693f7F4f21715adEAb3461457A1195bddB366a`
* **Frontend** — a single static page using **ethers v6** and **ZAMA Relayer SDK** to encrypt inputs and decrypt the public label.
  **Entry point:** `frontend/public/index.html`

**Privacy model:**

* Inputs: two encrypted `euint8` scores (`noise`, `trash`).
* Aggregates: encrypted sums & counts stay private.
* Public output: **only the label** (`0/1/2`) is made publicly decryptable.

---

## 🧩 Main Features

* Private rating submission (`0..100`) for **Noise** and **Trash**.
* Per‑district aggregation with IDs you define (e.g., `101`, `Downtown` → `101`).
* Public label computation: `BAD / OK / CLEAN` (no raw numbers exposed).
* Admin controls for **thresholds** (`OK ≥ x`, `CLEAN ≥ y`).
* Works out‑of‑the‑box on **Sepolia** with MetaMask + ZAMA Relayer SDK.

---

## 📁 Directory

```
frontend/
  public/
    index.html   # Single-page UI (uses CDN: ethers v6 + ZAMA Relayer SDK)
contracts/
  InvisibleDistrictCleanliness.sol   # (optional) contract source if you keep it in repo
```

---

## 🚀 Quick Start (Frontend Only)

**Prerequisites**

* Node.js ≥ 18 (for running a local static server)
* MetaMask (desktop) configured for **Sepolia**

**1) Clone your repository**

```bash
git clone <your-repo-url>
cd <your-repo>
```

**2) Serve the static page** (pick any):

```bash
# Option A: using `serve`
npx serve frontend/public -p 5173

# Option B: using `http-server`
npx http-server frontend/public -p 5173 -c-1
```

Open [http://localhost:5173](http://localhost:5173) and click **Connect Wallet**.

> The page uses CDN imports for ethers v6 and the **official** ZAMA Relayer SDK.

---

## ⚙️ Configuration

Most users won’t need changes. If you redeploy the contract or use a custom Relayer:

* In `frontend/public/index.html`, update constants near the top of the script:

  ```js
  const CONTRACT_ADDRESS = "0xa6693f7F4f21715adEAb3461457A1195bddB366a"; // your deployed address
  const RELAYER_URL = "https://relayer.testnet.zama.cloud";
  const GATEWAY_URL = "https://gateway.sepolia.zama.ai/";
  const KMS_ADDRESS = "0x1364cBBf2cDF5032C47d8226a6f6FBD2AFCDacAC";
  ```
* Network: **Sepolia** (`chainId 11155111`). The UI auto‑prompts network switch in MetaMask.

---

## 🖱️ Using the App

1. **Connect Wallet** — ensure you’re on **Sepolia**.
2. **Pick District ID** (any positive integer), adjust **Noise** and **Trash** sliders.
3. Click **Submit Encrypted** — sends encrypted ratings to the contract.
4. Click **Publish Label** — recomputes and exposes label only; the UI decrypts it via `publicDecrypt`.
5. (Owner) **Load / Save Thresholds** — tune `OK` and `CLEAN` boundaries per district.

---

## 🔐 Smart Contract API (high‑level)

* `submitRatings(uint256 districtId, externalEuint8 noiseExt, externalEuint8 trashExt, bytes proof)`
  Accepts two encrypted `uint8` scores; updates encrypted sums & count (contract retains ACL for reuse).
* `recomputeAndPublishLabel(uint256 districtId) → euint8`
  Classifies average score without decrypting aggregates. Makes **only the label** publicly decryptable.
* `getLastLabelHandle(uint256 districtId) → bytes32`
  Returns ciphertext handle for the last label; decrypt via Relayer `publicDecrypt`.
* `getThresholds(uint256) → (uint8 tOk, uint8 tClean)` — view.
* `setThresholds(uint256, uint8, uint8)` — owner‑only.

> Uses only **official** ZAMA libs:
> `import { FHE, euint8, euint64, externalEuint8 } from "@fhevm/solidity/lib/FHE.sol"`

---

## 🛠️ Dev Notes (Optional)

If you plan to modify and redeploy the contract:

* **Compiler tip (stack too deep):** enable IR in Hardhat.

  ```ts
  // hardhat.config.ts
  solidity: {
    version: "0.8.24",
    settings: {
      optimizer: { enabled: true, runs: 200 },
      viaIR: true,
    },
  }
  ```
* Keep FHE ops **out of view/pure** functions. Return handles instead.
* For ACL use: `FHE.allow`, `FHE.allowThis`, and `FHE.makePubliclyDecryptable` as shown in code.

---

## 📥 Download

* **Download the whole repo (ZIP):**
  `https://github.com/<OWNER>/<REPO>/archive/refs/heads/main.zip`
* **Direct download of the UI file:**
  `https://raw.githubusercontent.com/<OWNER>/<REPO>/main/frontend/public/index.html`

> Replace `<OWNER>/<REPO>` with your GitHub namespace. Once you push this README, both links will work automatically.

---

## 🧪 Test Checklist

* [ ] Connects to Sepolia and switches chain if needed
* [ ] Submits encrypted ratings without revealing raw numbers
* [ ] Publishes and decrypts label (`BAD/OK/CLEAN`)
* [ ] Owner can update thresholds per district

---

## 🙏 Acknowledgements

* **ZAMA FHEVM** — Fully Homomorphic smart contracts on EVM.
  Docs: [https://docs.zama.ai/protocol/solidity-guides/smart-contract/operations/](https://docs.zama.ai/protocol/solidity-guides/smart-contract/operations/)

---

## 📄 License

MIT — see `LICENSE` file or choose a license that fits your repo.
