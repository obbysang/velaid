// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

interface ICampaignTreasury {
    function registerToken(uint256 campaignId, address token) external;

    function deposit(uint256 campaignId, address from, uint256 amount) external;

    function payout(uint256 campaignId, address recipient, uint256 amount) external;

    function balanceOf(uint256 campaignId) external view returns (uint256);

    function tokenOf(uint256 campaignId) external view returns (address);
}
