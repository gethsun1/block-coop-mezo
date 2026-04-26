require("@nomicfoundation/hardhat-toolbox");
require("dotenv").config();

const PRIVATE_KEY = process.env.DEPLOYER_PRIVATE_KEY || "";
const MEZO_TESTNET_RPC =
  process.env.SPECTRUM_MEZO_TESTNET_RPC || "https://rpc.test.mezo.org";

module.exports = {
  solidity: {
    version: "0.8.28",
    settings: {
      evmVersion: "london",
      optimizer: {
        enabled: true,
        runs: 200
      }
    }
  },
  defaultNetwork: "hardhat",
  networks: {
    hardhat: {
      chainId: 31337
    },
    mezoTestnet: {
      url: MEZO_TESTNET_RPC,
      chainId: 31611,
      accounts: PRIVATE_KEY ? [PRIVATE_KEY] : []
    }
  },
  etherscan: {
    apiKey: {
      mezoTestnet: process.env.ETHERSCAN_API_KEY || "mezo-testnet"
    },
    customChains: [
      {
        network: "mezoTestnet",
        chainId: 31611,
        urls: {
          apiURL: "https://explorer.test.mezo.org/api/",
          browserURL: "https://explorer.test.mezo.org"
        }
      }
    ]
  }
};
