const { ethers } = require("hardhat");

async function main() {
  console.log("Deploying YieldFarming...");

  const Factory = await ethers.getContractFactory("YieldFarming");
  const contract = await Factory.deploy();
  await contract.deployed();

  console.log("YieldFarming deployed to:", contract.address);
}

main().then(() => process.exit(0)).catch((error) => { console.error(error); process.exit(1); });
