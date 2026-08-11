// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {ISemaphoreVerifier} from "../interfaces/ISemaphoreVerifier.sol";

/// @title MockSemaphoreVerifier
/// @notice Test-only stand-in for the real Semaphore Groth16 verifier.
///
/// The real Semaphore circuit proves knowledge of a secret identity scalar whose
/// commitment is a leaf of a Merkle tree with the given root. A valid proof is
/// only producible by a group member (they must know `identitySecret`, which
/// also derives `nullifierHash`).
///
/// This mock mirrors that semantics deterministically: a proof is considered
/// valid if and only if `points[0]` equals a preimage-binding hash of the public
/// inputs. It lets the full claim lifecycle (eligibility, double-claim
/// protection, campaign isolation) be exercised in tests without running a
/// Groth16 prover. The production path uses `SemaphoreVerifierAdapter` which
/// wraps the real `SemaphoreVerifier` from semaphore-protocol.
contract MockSemaphoreVerifier is ISemaphoreVerifier {
    function verifyProof(
        uint256 merkleTreeRoot,
        uint256 nullifierHash,
        uint256 signal,
        uint256 externalNullifier,
        uint256 merkleTreeDepth,
        uint256[8] calldata points
    ) external pure returns (bool) {
        bytes32 expected =
            keccak256(abi.encodePacked(merkleTreeRoot, nullifierHash, signal, externalNullifier, merkleTreeDepth));
        return points[0] == uint256(expected);
    }
}
