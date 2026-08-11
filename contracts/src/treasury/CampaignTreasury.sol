// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {IVeilAidFactory} from "../interfaces/IVeilAidFactory.sol";
import {ICampaignTreasury} from "../interfaces/ICampaignTreasury.sol";

/// @title CampaignTreasury
/// @notice Custodian of campaign funds. Policy (who may claim, how much) lives
/// in `VeilAidCampaign`; money lives here. Splitting the two means a bug in a
/// claim rule can never move tokens, and a funding action can never mint rules.
contract CampaignTreasury is ICampaignTreasury {
    IVeilAidFactory public immutable factory;

    mapping(uint256 campaignId => address token) public tokenOf;
    mapping(uint256 campaignId => uint256 balance) public balances;

    event TokenRegistered(uint256 indexed campaignId, address token);
    event Deposited(uint256 indexed campaignId, address indexed from, uint256 amount);
    event Payout(uint256 indexed campaignId, address indexed recipient, uint256 amount);

    modifier onlyCampaign(uint256 campaignId) {
        require(factory.campaigns(campaignId) == msg.sender, "CampaignTreasury: not the campaign contract");
        _;
    }

    modifier onlyFactory() {
        require(msg.sender == address(factory), "CampaignTreasury: not the factory");
        _;
    }

    constructor() {
        factory = IVeilAidFactory(msg.sender);
    }

    function registerToken(uint256 campaignId, address token) external onlyFactory {
        require(tokenOf[campaignId] == address(0), "CampaignTreasury: token already registered");
        tokenOf[campaignId] = token;
        emit TokenRegistered(campaignId, token);
    }

    function deposit(uint256 campaignId, address from, uint256 amount) external onlyCampaign(campaignId) {
        SafeERC20.safeTransferFrom(IERC20(tokenOf[campaignId]), from, address(this), amount);
        balances[campaignId] += amount;
        emit Deposited(campaignId, from, amount);
    }

    function payout(uint256 campaignId, address recipient, uint256 amount) external onlyCampaign(campaignId) {
        require(balances[campaignId] >= amount, "CampaignTreasury: insufficient balance");
        balances[campaignId] -= amount;
        SafeERC20.safeTransfer(IERC20(tokenOf[campaignId]), recipient, amount);
        emit Payout(campaignId, recipient, amount);
    }

    function balanceOf(uint256 campaignId) external view returns (uint256) {
        return balances[campaignId];
    }
}
