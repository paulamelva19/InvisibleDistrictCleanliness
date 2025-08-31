// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/* Zama official FHE library */
import {
    FHE,
    ebool,
    euint8,
    euint64,
    externalEuint8
} from "@fhevm/solidity/lib/FHE.sol";

/* Network config */
import { SepoliaConfig } from "@fhevm/solidity/config/ZamaConfig.sol";

/**
 * @title InvisibleDistrictCleanliness
 * @notice Residents submit noise & trash scores privately (0..100).
 *         The contract publishes ONLY an overall district label:
 *         0 = BAD, 1 = OK, 2 = CLEAN.
 */
contract InvisibleDistrictCleanliness is SepoliaConfig {
    /* Ownable */
    address public owner;
    modifier onlyOwner() { require(msg.sender == owner, "Not owner"); _; }

    /* UI helpers */
    uint8 public constant MAX_RATING = 100;
    uint8 public constant LABEL_BAD  = 0;
    uint8 public constant LABEL_OK   = 1;
    uint8 public constant LABEL_CLEAN= 2;

    /* Storage per district */
    struct District {
        euint64 sumNoise;   // Σ noise
        euint64 sumTrash;   // Σ trash
        euint64 count;      // Σ submissions
        euint8  lastLabel;  // 0/1/2 — only this is made publicly decryptable
        uint8   tOk;        // threshold in [0..100]
        uint8   tClean;     // threshold in [0..100], >= tOk
        bool    exists;
    }
    mapping(uint256 => District) private _districts;

    /* Events */
    event DistrictInitialized(uint256 indexed districtId, uint8 tOk, uint8 tClean);
    event RatingSubmitted(uint256 indexed districtId, address indexed user);
    event LabelPublished(uint256 indexed districtId, bytes32 labelHandle, uint8 tOk, uint8 tClean);

    constructor() { owner = msg.sender; }

    /* ───────── Admin ───────── */

    function setThresholds(uint256 districtId, uint8 tOk, uint8 tClean) external onlyOwner {
        require(tOk <= MAX_RATING && tClean <= MAX_RATING, "Threshold out of range");
        require(tClean >= tOk, "tClean must be >= tOk");
        _ensureDistrict(districtId);
        _districts[districtId].tOk = tOk;
        _districts[districtId].tClean = tClean;
    }

    /* ───────── Submissions ─────────
       Clamp only the upper bound to 100 (uint8 is already >= 0).
    */
    function submitRatings(
        uint256 districtId,
        externalEuint8 noiseExt,
        externalEuint8 trashExt,
        bytes calldata proof
    ) external {
        require(proof.length > 0, "Empty proof");
        _ensureDistrict(districtId);

        euint8 noise = FHE.fromExternal(noiseExt, proof);
        euint8 trash = FHE.fromExternal(trashExt, proof);

        euint8 max8 = FHE.asEuint8(MAX_RATING);
        ebool overN = FHE.gt(noise, max8);
        ebool overT = FHE.gt(trash, max8);
        euint8 noiseC = FHE.select(overN, max8, noise);
        euint8 trashC = FHE.select(overT, max8, trash);

        District storage d = _districts[districtId];

        d.sumNoise = FHE.add(d.sumNoise, FHE.asEuint64(noiseC));
        d.sumTrash = FHE.add(d.sumTrash, FHE.asEuint64(trashC));
        d.count    = FHE.add(d.count,    FHE.asEuint64(1));

        // allow contract to reuse ciphertexts in future txs
        FHE.allowThis(d.sumNoise);
        FHE.allowThis(d.sumTrash);
        FHE.allowThis(d.count);

        emit RatingSubmitted(districtId, msg.sender);
    }

    /* ───────── Publish label (aggregate only) ─────────
       avg = (sumNoise + sumTrash) / (2 * count)
       CLEAN  if (sumNoise + sumTrash) >= 2 * count * tClean
       OK     if (sumNoise + sumTrash) >= 2 * count * tOk
       BAD    otherwise
       If count==0 -> OK (neutral default).
    */
    function recomputeAndPublishLabel(uint256 districtId) external returns (euint8 labelCt) {
        District storage d = _districts[districtId];
        require(d.exists, "District not found");

        euint64 sumBoth = FHE.add(d.sumNoise, d.sumTrash);
        ebool zeroCount = FHE.eq(d.count, FHE.asEuint64(0));

        // RHS = 2 * count * threshold
        euint64 rhsClean = FHE.mul(d.count, FHE.asEuint64(uint64(d.tClean) * 2));
        euint64 rhsOk    = FHE.mul(d.count, FHE.asEuint64(uint64(d.tOk)    * 2));

        ebool isClean = FHE.ge(sumBoth, rhsClean);
        ebool isOkOrBetter = FHE.ge(sumBoth, rhsOk);

        euint8 finalLabel = FHE.select(
            zeroCount,
            FHE.asEuint8(LABEL_OK),
            FHE.select(
                isClean,
                FHE.asEuint8(LABEL_CLEAN),
                FHE.select(isOkOrBetter, FHE.asEuint8(LABEL_OK), FHE.asEuint8(LABEL_BAD))
            )
        );

        // Publish ONLY the label
        FHE.allowThis(finalLabel);
        FHE.makePubliclyDecryptable(finalLabel);
        d.lastLabel = finalLabel;

        emit LabelPublished(districtId, FHE.toBytes32(finalLabel), d.tOk, d.tClean);
        return finalLabel;
    }

    /* ───────── Read API (no raw sums exposed) ───────── */

    function getLastLabelHandle(uint256 districtId) external view returns (bytes32) {
        District storage d = _districts[districtId];
        require(d.exists, "District not found");
        return FHE.toBytes32(d.lastLabel); // 0x0 if never published
    }

    function getThresholds(uint256 districtId) external view returns (uint8 tOk, uint8 tClean) {
        District storage d = _districts[districtId];
        require(d.exists, "District not found");
        return (d.tOk, d.tClean);
    }

    /* ───────── Owner / helpers ───────── */

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "Zero owner");
        owner = newOwner;
    }

    function version() external pure returns (string memory) {
        return "InvisibleDistrictCleanliness/1.0.1";
    }

    function _ensureDistrict(uint256 districtId) internal {
        District storage d = _districts[districtId];
        if (!d.exists) {
            d.sumNoise = FHE.asEuint64(0);
            d.sumTrash = FHE.asEuint64(0);
            d.count    = FHE.asEuint64(0);

            FHE.allowThis(d.sumNoise);
            FHE.allowThis(d.sumTrash);
            FHE.allowThis(d.count);

            d.tOk    = 40;
            d.tClean = 70;
            d.exists = true;

            emit DistrictInitialized(districtId, d.tOk, d.tClean);
        }
    }
}
