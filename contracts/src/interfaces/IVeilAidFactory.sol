// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {ISemaphoreVerifier} from "./ISemaphoreVerifier.sol";

interface IVeilAidFactory {
    function campaigns(uint256 campaignId) external view returns (address);

    function campaignCount() external view returns (uint256);

    function eligibilityRegistry() external view returns (address);

    function nullifierRegistry() external view returns (address);

    function treasury() external view returns (address);

    function verifier() external view returns (ISemaphoreVerifier);
}
