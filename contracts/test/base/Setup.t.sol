// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";
import {VeilAidFactory} from "src/VeilAidFactory.sol";
import {VeilAidCampaign} from "src/campaigns/VeilAidCampaign.sol";
import {EligibilityRegistry} from "src/registries/EligibilityRegistry.sol";
import {NullifierRegistry} from "src/registries/NullifierRegistry.sol";
import {CampaignTreasury} from "src/treasury/CampaignTreasury.sol";
import {MockSemaphoreVerifier} from "src/verifiers/MockSemaphoreVerifier.sol";
import {MockUSDC} from "src/mocks/MockUSDC.sol";

abstract contract Setup is Test {
    uint256 internal constant DECIMALS = 1e6;
    uint256 internal constant CLAIM_AMOUNT = 100 * DECIMALS;
    uint256 internal constant BUDGET = 10_000 * DECIMALS;
    uint256 internal constant TREE_DEPTH = 20;

    VeilAidFactory internal factory;
    MockSemaphoreVerifier internal verifier;
    MockUSDC internal usdc;
    EligibilityRegistry internal eligibilityRegistry;
    NullifierRegistry internal nullifierRegistry;
    CampaignTreasury internal treasury;

    address internal institution = vm.addr(0xA11CE);
    address internal stranger = vm.addr(0x57FA);
    address internal identityWalletA = vm.addr(0xAAAA);
    address internal identityWalletB = vm.addr(0xBBBB);
    address internal freshWalletA = vm.addr(0xF1AA);
    address internal freshWalletB = vm.addr(0xF1BB);
    address internal relayer = vm.addr(0xEEEE);

    uint256 internal startTime;
    uint256 internal endTime;

    function setUp() public virtual {
        verifier = new MockSemaphoreVerifier();
        factory = new VeilAidFactory(verifier);
        usdc = new MockUSDC();
        eligibilityRegistry = EligibilityRegistry(factory.eligibilityRegistry());
        nullifierRegistry = NullifierRegistry(factory.nullifierRegistry());
        treasury = CampaignTreasury(factory.treasury());

        startTime = block.timestamp + 1;
        endTime = startTime + 30 days;

        usdc.mint(institution, BUDGET);
        usdc.mint(stranger, BUDGET);
    }

    function _createCampaign(address owner) internal returns (uint256 campaignId, VeilAidCampaign campaign) {
        vm.prank(owner);
        campaignId = factory.createCampaign(
            VeilAidFactory.CreateCampaignParams({
                name: "Emergency Student Assistance",
                token: address(usdc),
                budget: BUDGET,
                claimAmount: CLAIM_AMOUNT,
                merkleTreeDepth: TREE_DEPTH,
                startTime: startTime,
                endTime: endTime
            })
        );
        campaign = VeilAidCampaign(factory.campaigns(campaignId));
    }

    /// @dev Reads the campaign config struct from its public getter (getters
    /// return an anonymous tuple, so we destructure back into a struct).
    function _config(VeilAidCampaign campaign)
        internal
        view
        returns (VeilAidCampaign.Config memory cfg)
    {
        (uint256 id, string memory name, address token, uint256 budget, uint256 claimAmount, uint256 merkleTreeDepth, uint256 _startTime, uint256 _endTime, address owner) = campaign.config();
        cfg = VeilAidCampaign.Config({
            id: id,
            name: name,
            token: token,
            budget: budget,
            claimAmount: claimAmount,
            merkleTreeDepth: merkleTreeDepth,
            startTime: _startTime,
            endTime: _endTime,
            owner: owner
        });
    }

    /// @dev Reads a stored claim from its public getter (anonymous tuple).
    function _claim(VeilAidCampaign campaign, uint256 claimId) internal view returns (VeilAidCampaign.Claim memory c) {
        (uint256 nullifierHash, address recipient, uint256 amount, uint256 timestamp) = campaign.claims(claimId);
        c = VeilAidCampaign.Claim({nullifierHash: nullifierHash, recipient: recipient, amount: amount, timestamp: timestamp});
    }

    function _fund(uint256 campaignId, address funder, uint256 amount) internal {
        vm.startPrank(funder);
        usdc.approve(address(treasury), amount);
        VeilAidCampaign(factory.campaigns(campaignId)).fund(amount);
        vm.stopPrank();
    }

    /// @notice Configures an eligible set and returns the (mock) membership root.
    function _setEligibility(VeilAidCampaign campaign) internal returns (uint256 root) {
        root = uint256(keccak256("eligibility-root-2026"));
        vm.prank(institution);
        campaign.updateEligibilityRoot(root);
    }

    /// @dev Simulates a Semaphore proof minted by an eligible member. In the
    /// real system this is a Groth16 proof produced by the Semaphore prover for
    /// the membership of `identityCommitment` in the tree with `root`. The mock
    /// binds the public inputs into the proof deterministically instead.
    function _proofFor(uint256 root, uint256 nullifierHash, address recipient, uint256 externalNullifier)
        internal
        pure
        returns (uint256[8] memory points)
    {
        bytes32 binding =
            keccak256(abi.encodePacked(root, nullifierHash, uint256(uint160(recipient)), externalNullifier, TREE_DEPTH));
        points[0] = uint256(binding);
    }
}
