// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {IVeilAidFactory} from "../interfaces/IVeilAidFactory.sol";
import {ICampaignTreasury} from "../interfaces/ICampaignTreasury.sol";
import {ISemaphoreVerifier} from "../interfaces/ISemaphoreVerifier.sol";
import {EligibilityRegistry} from "../registries/EligibilityRegistry.sol";
import {NullifierRegistry} from "../registries/NullifierRegistry.sol";

/// @title VeilAidCampaign
/// @notice A single aid campaign (e.g. "Emergency Student Assistance").
///
/// The campaign is a policy contract: it knows the funding budget, the per-claim
/// amount, the eligibility root, and the claim window. It does not hold tokens;
/// money is custodied by `CampaignTreasury`.
///
/// Claim flow:
/// 1. Claimant submits a Semaphore proof that (a) they are a member of the
///    campaign's eligibility group, (b) they know their identity secret, and
///    (c) the claim binds to this campaign and to the recipient address.
/// 2. The proof is verified against the campaign root held in
///    `EligibilityRegistry`.
/// 3. The derived `nullifierHash` is checked against `NullifierRegistry` so the
///    same anonymous identity cannot claim twice.
/// 4. The fixed `claimAmount` is paid out to the (fresh, unlinkable) recipient.
///
/// The on-chain state only ever records: aggregate counts, nullifier hashes,
/// roots, amounts, and fresh recipient addresses. It never records who the
/// claimant is.
contract VeilAidCampaign is ReentrancyGuard {
    struct Config {
        uint256 id;
        string name;
        address token;
        uint256 budget;
        uint256 claimAmount;
        uint256 merkleTreeDepth;
        uint256 startTime;
        uint256 endTime;
        address owner;
    }

    struct Claim {
        uint256 nullifierHash;
        address recipient;
        uint256 amount;
        uint256 timestamp;
    }

    IVeilAidFactory public immutable factory;

    Config public config;
    bool public closed;
    uint256 public totalFunded;
    uint256 public totalClaims;
    uint256 public totalDistributed;

    mapping(uint256 claimId => Claim) public claims;

    event Funded(uint256 indexed campaignId, address indexed from, uint256 amount, uint256 totalFunded);
    event EligibilityRootUpdated(uint256 indexed campaignId, uint256 root);
    event Claimed(
        uint256 indexed campaignId, uint256 indexed claimId, uint256 nullifierHash, address recipient, uint256 amount
    );
    event Closed(uint256 indexed campaignId);
    event Refunded(uint256 indexed campaignId, address indexed to, uint256 amount);

    error Campaign__NotOwner();
    error Campaign__Closed();
    error Campaign__NotInWindow();
    error Campaign__RootNotSet();
    error Campaign__ZeroRecipient();
    error Campaign__ZeroAmount();
    error Campaign__InvalidProof();
    error Campaign__NullifierUsed();
    error Campaign__InsufficientFunds();
    error Campaign__BudgetExceeded();
    error Campaign__AlreadyClosed();

    modifier onlyOwner() {
        if (msg.sender != config.owner) revert Campaign__NotOwner();
        _;
    }

    constructor(IVeilAidFactory _factory, Config memory _config) {
        factory = _factory;
        config = _config;
        if (config.startTime >= config.endTime) revert Campaign__NotInWindow();
    }

    /// @notice The value that isolates nullifiers per campaign. Derived from the
    /// campaign id so a proof minted for one campaign never validates another.
    function externalNullifier() public view returns (uint256) {
        return uint256(keccak256(abi.encodePacked("VEILAID", config.id)));
    }

    function eligibilityRegistry() public view returns (EligibilityRegistry) {
        return EligibilityRegistry(factory.eligibilityRegistry());
    }

    function nullifierRegistry() public view returns (NullifierRegistry) {
        return NullifierRegistry(factory.nullifierRegistry());
    }

    function treasury() public view returns (ICampaignTreasury) {
        return ICampaignTreasury(factory.treasury());
    }

    function semaphoreVerifier() public view returns (ISemaphoreVerifier) {
        return ISemaphoreVerifier(factory.verifier());
    }

    /// @notice How many tokens remain available to distribute.
    function availableBalance() public view returns (uint256) {
        return treasury().balanceOf(config.id);
    }

    /// @notice Anyone may top up a campaign up to its budget cap.
    function fund(uint256 amount) external nonReentrant {
        if (closed) revert Campaign__Closed();
        if (totalFunded + amount > config.budget) revert Campaign__BudgetExceeded();

        uint256 newTotal = totalFunded + amount;
        totalFunded = newTotal;

        treasury().deposit(config.id, msg.sender, amount);
        emit Funded(config.id, msg.sender, amount, newTotal);
    }

    /// @notice Sets the Semaphore Merkle root over the eligible set. Owner only.
    function updateEligibilityRoot(uint256 root) external onlyOwner {
        eligibilityRegistry().setRoot(config.id, root);
        emit EligibilityRootUpdated(config.id, root);
    }

    /// @notice Anonymous claim. `recipient` is the fresh wallet that receives
    /// the aid and is bound into the proof, so no one can redirect a claim.
    /// @dev Anyone may relay a claim: `msg.sender` need not be `recipient`.
    /// Replay is impossible because the nullifier can only be used once, and the
    /// recipient cannot be changed without invalidating the proof.
    function claim(uint256 nullifierHash, address recipient, uint256[8] calldata proofPoints)
        external
        nonReentrant
        returns (uint256 claimId)
    {
        if (closed) revert Campaign__Closed();
        if (block.timestamp < config.startTime || block.timestamp > config.endTime) revert Campaign__NotInWindow();
        if (recipient == address(0)) revert Campaign__ZeroRecipient();

        uint256 root = eligibilityRegistry().getRoot(config.id);
        if (root == 0) revert Campaign__RootNotSet();

        bool valid =
            semaphoreVerifier().verifyProof(root, nullifierHash, uint256(uint160(recipient)), externalNullifier(), config.merkleTreeDepth, proofPoints);
        if (!valid) revert Campaign__InvalidProof();

        bool fresh = nullifierRegistry().useNullifier(config.id, nullifierHash);
        if (!fresh) revert Campaign__NullifierUsed();

        uint256 balance = treasury().balanceOf(config.id);
        if (balance < config.claimAmount) revert Campaign__InsufficientFunds();

        claimId = ++totalClaims;
        totalDistributed += config.claimAmount;

        claims[claimId] = Claim({nullifierHash: nullifierHash, recipient: recipient, amount: config.claimAmount, timestamp: block.timestamp});

        treasury().payout(config.id, recipient, config.claimAmount);

        emit Claimed(config.id, claimId, nullifierHash, recipient, config.claimAmount);
    }

    /// @notice Closes the campaign after the claim window has ended.
    function close() external onlyOwner {
        if (closed) revert Campaign__AlreadyClosed();
        if (block.timestamp < config.endTime) revert Campaign__NotInWindow();
        closed = true;
        emit Closed(config.id);
    }

    /// @notice Returns undistributed funds to a destination (normally the owner)
    /// after the campaign has been closed.
    function refund(address to, uint256 amount) external onlyOwner {
        if (!closed) revert Campaign__Closed();
        if (amount == 0) revert Campaign__ZeroAmount();

        treasury().payout(config.id, to, amount);
        emit Refunded(config.id, to, amount);
    }
}
