// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

interface ISemaphoreVerifier {
    /// @notice Verifies a Semaphore membership proof.
    /// @param merkleTreeRoot Root of the eligibility Merkle tree (from the registry).
    /// @param nullifierHash Anonymised identity commitment used to prevent double claiming.
    /// @param signal Value bound into the proof (e.g. the recipient address).
    /// @param externalNullifier Campaign-scoped value that isolates nullifiers per campaign.
    /// @param merkleTreeDepth Depth of the Merkle tree the proof was generated against.
    /// @param points Packed Groth16 proof points [a(2), b(4), c(2)].
    /// @return True if the proof is valid for the given public inputs.
    function verifyProof(
        uint256 merkleTreeRoot,
        uint256 nullifierHash,
        uint256 signal,
        uint256 externalNullifier,
        uint256 merkleTreeDepth,
        uint256[8] calldata points
    ) external view returns (bool);
}
