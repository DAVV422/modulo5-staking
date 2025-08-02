// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import "./DappToken.sol";
import "./LPToken.sol";

/**
 * @title Proportional Token Farm
 * @notice Una granja de staking donde las recompensas se distribuyen proporcionalmente al total stakeado.
 */
contract TokenFarm {
    //
    // Variables de estado
    //
    string public name = "Proportional Token Farm";
    address public owner;
    DAppToken public dappToken;
    LPToken public lpToken;

    uint256 public rewardPerBlock = 1e18;
    uint256 public feePercentage = 2; 
    uint256 public feeAccumulated;
    uint256 public totalStakingBalance;

    struct StakeInfo {
        uint256 amount;
        uint256 checkpoint;
        uint256 pending;
        bool hasStaked;
        bool isStaking;
    }

    mapping(address => StakeInfo) public stakes;
    address[] public stakers;

    // Eventos
    event Deposited(address indexed user, uint256 amount);
    event Withdrawn(address indexed user, uint256 amount);
    event RewardsClaimed(address indexed user, uint256 amount, uint256 fee);
    event RewardsDistributed(uint256 usersAffected);
    event RewardPerBlockUpdated(uint256 newAmount);
    event FeeWithdrawn(address owner, uint256 amount);

    // Constructor
    constructor(DAppToken _dappToken, LPToken _lpToken) {
        dappToken = _dappToken;
        lpToken = _lpToken;
        owner = msg.sender;
    }

    // Modifiers
    modifier onlyOwner() {
        require(msg.sender == owner, "Solo el owner puede ejecutar esto");
        _;
    }

    modifier onlyStaker() {
        require(stakes[msg.sender].isStaking, "Debes estar haciendo staking");
        _;
    }

    /**
     * @notice Deposita tokens LP para staking.
     */
    function deposit(uint256 _amount) external {
        require(_amount > 0, "Cantidad debe ser mayor a 0");
        lpToken.transferFrom(msg.sender, address(this), _amount);

        StakeInfo storage user = stakes[msg.sender];
        if (user.amount > 0) {
            distributeRewards(msg.sender);
        }

        user.amount += _amount;
        totalStakingBalance += _amount;

        if (!user.hasStaked) {
            stakers.push(msg.sender);
            user.hasStaked = true;
        }

        user.isStaking = true;
        user.checkpoint = block.number;

        emit Deposited(msg.sender, _amount);
    }

    /**
     * @notice Retira todos los tokens LP en staking.
     */
    function withdraw() external onlyStaker {
        StakeInfo storage user = stakes[msg.sender];
        uint256 balance = user.amount;
        require(balance > 0, "No hay tokens para retirar");

        distributeRewards(msg.sender);

        user.amount = 0;
        user.isStaking = false;
        totalStakingBalance -= balance;

        lpToken.transfer(msg.sender, balance);
        emit Withdrawn(msg.sender, balance);
    }

    /**
     * @notice Reclama recompensas pendientes con comisión.
     */
    function claimRewards() external onlyStaker {
        StakeInfo storage user = stakes[msg.sender];
        uint256 pending = user.pending;
        require(pending > 0, "No hay recompensas");

        uint256 fee = (pending * feePercentage) / 100;
        uint256 net = pending - fee;
        user.pending = 0;
        feeAccumulated += fee;

        dappToken.mint(msg.sender, net);
        emit RewardsClaimed(msg.sender, net, fee);
    }

    /**
     * @notice Distribuye recompensas a todos los usuarios en staking.
     */
    function distributeRewardsAll() external onlyOwner {
        uint256 affected = 0;
        for (uint256 i = 0; i < stakers.length; i++) {
            address staker = stakers[i];
            if (stakes[staker].isStaking) {
                distributeRewards(staker);
                affected++;
            }
        }
        emit RewardsDistributed(affected);
    }

    /**
     * @notice Calcula y actualiza las recompensas pendientes.
     */
    function distributeRewards(address beneficiary) private {
        StakeInfo storage user = stakes[beneficiary];
        if (block.number <= user.checkpoint || totalStakingBalance == 0) return;

        uint256 blocksPassed = block.number - user.checkpoint;
        uint256 share = (user.amount * 1e18) / totalStakingBalance;
        uint256 reward = (rewardPerBlock * blocksPassed * share) / 1e18;

        user.pending += reward;
        user.checkpoint = block.number;
    }

    function setRewardPerBlock(uint256 _amount) external onlyOwner {
        require(_amount > 0, "Debe ser mayor a 0");
        rewardPerBlock = _amount;
        emit RewardPerBlockUpdated(_amount);
    }

    function withdrawFees() external onlyOwner {
        uint256 amount = feeAccumulated;
        require(amount > 0, "Sin comisiones acumuladas");
        feeAccumulated = 0;
        dappToken.mint(owner, amount);
        emit FeeWithdrawn(owner, amount);
    }
}
