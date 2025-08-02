const { buildModule } = require("@nomicfoundation/hardhat-ignition/modules");

module.exports = buildModule("TokenFarm", (m) => {
  //const [deployer] = m.getSigners();

  const dappToken = m.contract("DAppToken", ["0x0000000000000000000000000000000000000001"]);
  const lpToken = m.contract("LPToken", ["0x0000000000000000000000000000000000000001"]);
  const tokenFarm = m.contract("TokenFarm", [dappToken, lpToken]);

  return { dappToken, lpToken, tokenFarm };
});
