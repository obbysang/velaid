// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {ISemaphoreVerifier} from "../interfaces/ISemaphoreVerifier.sol";
import {SemaphoreVerifier} from "@semaphore-protocol/contracts/base/SemaphoreVerifier.sol";

/// @title SemaphoreVerifierAdapter
/// @notice Wraps the official Semaphore Groth16 verifier so the VeilAid
/// campaign can verify real Semaphore membership proofs.
///
/// The official `Semaphore.sol` proves membership against a group that lives
/// inside the contract. VeilAid instead keeps the root in its own
/// `EligibilityRegistry` (per campaign) and re-uses the exact same circuit and
/// public-signal packing: `[root, nullifier, _hash(signal), _hash(scope)]`.
///
/// Signal and scope are the raw values a client passes to the Semaphore JS
/// proof package; the adapter hashes them exactly
/// like the official contract (`uint256(keccak256(x)) >> 8`) so proofs produced
/// by the standard Semaphore JS tooling verify as-is.
contract SemaphoreVerifierAdapter is ISemaphoreVerifier {
    SemaphoreVerifier public immutable verifier;

    constructor(SemaphoreVerifier _verifier) {
        verifier = _verifier;
    }

    /// @dev Hashes a signal/scope value exactly as the official Semaphore
    /// contract does, so the public signal matches the circuit output.
    function _hash(uint256 value) internal pure returns (uint256) {
        return uint256(keccak256(abi.encodePacked(value))) >> 8;
    }

    function verifyProof(
        uint256 merkleTreeRoot,
        uint256 nullifierHash,
        uint256 signal,
        uint256 externalNullifier,
        uint256 merkleTreeDepth,
        uint256[8] calldata points
    ) external view returns (bool) {
        return verifier.verifyProof(
            [points[0], points[1]],
            [[points[2], points[3]], [points[4], points[5]]],
            [points[6], points[7]],
            [merkleTreeRoot, nullifierHash, _hash(signal), _hash(externalNullifier)],
            merkleTreeDepth
        );
    }
}
