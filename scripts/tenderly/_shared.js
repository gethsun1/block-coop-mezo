require("dotenv").config();

const { Interface, parseUnits } = require("ethers");

async function simulateTx(tx) {
  const rpcUrl = process.env.TENDERLY_NODE_RPC_URL;
  if (!rpcUrl) {
    throw new Error("Missing TENDERLY_NODE_RPC_URL");
  }

  const response = await fetch(rpcUrl, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      id: 1,
      jsonrpc: "2.0",
      method: "tenderly_simulateTransaction",
      params: [tx, "latest"]
    })
  });

  const payload = await response.json();
  console.log(JSON.stringify(payload, null, 2));
}

function vaultInterface() {
  return new Interface([
    "function borrow(uint256 amount)",
    "function coverPrincipalDefault(address member, uint256 amount)"
  ]);
}

function reserveInterface() {
  return new Interface(["function governanceWithdraw(address recipient, uint256 amount)"]);
}

module.exports = {
  simulateTx,
  parseUnits,
  vaultInterface,
  reserveInterface
};

