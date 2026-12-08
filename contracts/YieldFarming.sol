// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

/// @title Yield Farming Protocol
/// @notice Yield farming protocol with multi-reward pools and boosted rewards
contract YieldFarming is ReentrancyGuard {
    IERC20 public stakingToken;
    IERC20 public rewardToken;

    struct Pool { uint256 totalStaked; uint256 rewardRate; uint256 lastRewardBlock; uint256 accRewardPerShare; }
    struct UserInfo { uint256 stakedAmount; uint256 rewardDebt; uint256 pendingRewards; uint256 lastStakeBlock; }

    Pool public pool;
    mapping(address => UserInfo) public userInfo;
    uint256 public constant BOOST_THRESHOLD = 1000;
    uint256 public constant BOOST_MULTIPLIER = 150;

    event Staked(address indexed user, uint256 amount);
    event Withdrawn(address indexed user, uint256 amount);
    event RewardClaimed(address indexed user, uint256 amount);

    constructor(address _stakingToken, address _rewardToken, uint256 _rewardRate) {
        stakingToken = IERC20(_stakingToken);
        rewardToken = IERC20(_rewardToken);
        pool = Pool(0, _rewardRate, block.number, 0);
    }

    function stake(uint256 amount) external nonReentrant {
        require(amount > 0, "Zero amount");
        _updatePool();
        UserInfo storage user = userInfo[msg.sender];
        if (user.stakedAmount > 0) { user.pendingRewards += _pendingRewards(msg.sender); }
        stakingToken.transferFrom(msg.sender, address(this), amount);
        user.stakedAmount += amount;
        user.lastStakeBlock = block.number;
        user.rewardDebt = (user.stakedAmount * pool.accRewardPerShare) / 1e12;
        pool.totalStaked += amount;
        emit Staked(msg.sender, amount);
    }

    function withdraw(uint256 amount) external nonReentrant {
        UserInfo storage user = userInfo[msg.sender];
        require(user.stakedAmount >= amount, "Insufficient stake");
        _updatePool();
        user.pendingRewards += _pendingRewards(msg.sender);
        user.stakedAmount -= amount;
        user.rewardDebt = (user.stakedAmount * pool.accRewardPerShare) / 1e12;
        pool.totalStaked -= amount;
        stakingToken.transfer(msg.sender, amount);
        emit Withdrawn(msg.sender, amount);
    }

    function claimRewards() external nonReentrant {
        _updatePool();
        UserInfo storage user = userInfo[msg.sender];
        uint256 reward = _pendingRewards(msg.sender) + user.pendingRewards;
        require(reward > 0, "No rewards");
        user.pendingRewards = 0;
        user.rewardDebt = (user.stakedAmount * pool.accRewardPerShare) / 1e12;
        rewardToken.transfer(msg.sender, reward);
        emit RewardClaimed(msg.sender, reward);
    }

    function _pendingRewards(address user_) internal view returns (uint256) {
        UserInfo storage u = userInfo[user_];
        if (u.stakedAmount == 0) return 0;
        uint256 pending = (u.stakedAmount * pool.accRewardPerShare) / 1e12;
        uint256 boosted = _getBoost(user_) ? (pending * BOOST_MULTIPLIER) / 100 : pending;
        return boosted - u.rewardDebt;
    }

    function _getBoost(address user_) internal view returns (bool) {
        return (block.number - userInfo[user_].lastStakeBlock) >= BOOST_THRESHOLD;
    }

    function _updatePool() internal {
        if (pool.totalStaked == 0) { pool.lastRewardBlock = block.number; return; }
        uint256 blocks = block.number - pool.lastRewardBlock;
        uint256 reward = blocks * pool.rewardRate;
        pool.accRewardPerShare += (reward * 1e12) / pool.totalStaked;
        pool.lastRewardBlock = block.number;
    }

    function emergencyWithdraw() external nonReentrant {
        UserInfo storage user = userInfo[msg.sender];
        uint256 amount = user.stakedAmount;
        user.stakedAmount = 0; user.rewardDebt = 0; user.pendingRewards = 0;
        pool.totalStaked -= amount;
        stakingToken.transfer(msg.sender, amount);
    }
}
