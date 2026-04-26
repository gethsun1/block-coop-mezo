const fs = require("fs");
const path = require("path");
const hre = require("hardhat");

const OFFICIAL_MEZO_TESTNET = {
  musd: "0x118917a40FAF1CD7a13dB0Ef56C86De7973Ac503"
};

const GOVERNANCE_MODES = {
  direct: "direct",
  contract: "contract"
};

function envValue(name, fallback = "") {
  return (process.env[name] || fallback).trim();
}

function envAddress(name, fallback = "") {
  const value = envValue(name, fallback);
  return value || "";
}

function normalizeRpcUrl(value) {
  const trimmed = (value || "").trim();
  if (!trimmed) {
    return "";
  }

  try {
    const url = new URL(trimmed);
    if (!url.pathname) {
      url.pathname = "/";
    }
    return url.toString();
  } catch (_) {
    return trimmed;
  }
}

async function hasContractCode(provider, address) {
  if (!address) {
    return false;
  }

  const code = await provider.getCode(address);
  return code && code !== "0x";
}

async function requireExistingContract(provider, name, fallback = "") {
  const address = envAddress(name, fallback);
  if (!address) {
    throw new Error(`Missing ${name} in environment`);
  }

  if (!(await hasContractCode(provider, address))) {
    throw new Error(`${name} does not point to a deployed contract on the active network: ${address}`);
  }

  return address;
}

async function deployMusd(ethers) {
  const useExternal = envValue("USE_EXTERNAL_MUSD", "false").toLowerCase() === "true";

  if (useExternal) {
    const address = await requireExistingContract(
      ethers.provider,
      "MUSD_ADDRESS",
      OFFICIAL_MEZO_TESTNET.musd
    );

    return {
      address,
      contractName: null,
      source: "existing"
    };
  }

  const MockMUSD = await ethers.getContractFactory("MockMUSD");
  const musd = await MockMUSD.deploy();
  await musd.waitForDeployment();

  return {
    address: await musd.getAddress(),
    contractName: "contracts/mocks/MockMUSD.sol:MockMUSD",
    source: "deployed",
    constructorArguments: []
  };
}

function writeJson(outputPath, value) {
  fs.mkdirSync(path.dirname(outputPath), { recursive: true });
  fs.writeFileSync(outputPath, `${JSON.stringify(value, null, 2)}\n`);
}

async function deployWrappedBtc(ethers, deployer) {
  const configured = envAddress("WRAPPED_BTC_ADDRESS");
  if (configured && (await hasContractCode(ethers.provider, configured))) {
    return {
      address: configured,
      contractName: null,
      source: "existing"
    };
  }

  const MockERC20 = await ethers.getContractFactory("MockERC20");
  const wrappedBtc = await MockERC20.deploy("BlockCoop Wrapped BTC", "bcWBTC", 8);
  await wrappedBtc.waitForDeployment();

  return {
    address: await wrappedBtc.getAddress(),
    contractName: "contracts/mocks/MockERC20.sol:MockERC20",
    source: "deployed",
    constructorArguments: ["BlockCoop Wrapped BTC", "bcWBTC", 8]
  };
}

async function deployPassportRegistry(ethers, owner) {
  const useExternal = envValue("USE_EXTERNAL_PASSPORT_REGISTRY", "false").toLowerCase() === "true";
  const configured = envAddress("PASSPORT_REGISTRY_ADDRESS");

  if (useExternal) {
    if (!configured) {
      throw new Error("USE_EXTERNAL_PASSPORT_REGISTRY=true but PASSPORT_REGISTRY_ADDRESS is missing");
    }
    if (!(await hasContractCode(ethers.provider, configured))) {
      throw new Error(`PASSPORT_REGISTRY_ADDRESS has no deployed code on Mezo Testnet: ${configured}`);
    }
    return {
      address: configured,
      contractName: null,
      source: "existing"
    };
  }

  const PassportRegistry = await ethers.getContractFactory("PassportRegistry");
  const passportRegistry = await PassportRegistry.deploy(owner);
  await passportRegistry.waitForDeployment();

  return {
    address: await passportRegistry.getAddress(),
    contractName: "contracts/PassportRegistry.sol:PassportRegistry",
    source: "deployed",
    constructorArguments: [owner]
  };
}

async function deployOracleIfNeeded(ethers) {
  const useExternal = envValue("USE_EXTERNAL_BTC_PRICE_ORACLE", "false").toLowerCase() === "true";
  const configured = envAddress("BTC_PRICE_ORACLE_ADDRESS");

  if (useExternal) {
    if (!configured) {
      throw new Error(
        "USE_EXTERNAL_BTC_PRICE_ORACLE=true but BTC_PRICE_ORACLE_ADDRESS is missing"
      );
    }

    if (!(await hasContractCode(ethers.provider, configured))) {
      throw new Error(
        `BTC_PRICE_ORACLE_ADDRESS has no deployed code on Mezo Testnet: ${configured}`
      );
    }

    return {
      address: configured,
      contractName: null,
      source: "existing"
    };
  }

  const mockPrice = envValue("MOCK_BTC_PRICE_E18", hre.ethers.parseEther("100000").toString());
  const MockBtcPriceOracle = await ethers.getContractFactory("MockBtcPriceOracle");
  const oracle = await MockBtcPriceOracle.deploy();
  await oracle.waitForDeployment();

  const setPriceTx = await oracle.setPrice(BigInt(mockPrice));
  await setPriceTx.wait();

  return {
    address: await oracle.getAddress(),
    contractName: "contracts/mocks/MockBtcPriceOracle.sol:MockBtcPriceOracle",
    source: "deployed",
    constructorArguments: [],
    mockPriceE18: mockPrice
  };
}

async function main() {
  const { ethers, network } = hre;
  const [deployer] = await ethers.getSigners();
  const providerNetwork = await ethers.provider.getNetwork();

  const owner = envAddress("BLOCKCOOP_OWNER_ADDRESS", deployer.address) || deployer.address;
  const treasury = envAddress("BLOCKCOOP_TREASURY_ADDRESS", deployer.address) || deployer.address;
  const governanceMode = envValue("BLOCKCOOP_GOVERNANCE_MODE", GOVERNANCE_MODES.direct).toLowerCase();

  if (!Object.values(GOVERNANCE_MODES).includes(governanceMode)) {
    throw new Error(
      `Unsupported BLOCKCOOP_GOVERNANCE_MODE "${governanceMode}". Use ${GOVERNANCE_MODES.direct} or ${GOVERNANCE_MODES.contract}.`
    );
  }

  const musd = await deployMusd(ethers);
  const wrappedBtc = await deployWrappedBtc(ethers, deployer);
  const passportRegistry = await deployPassportRegistry(ethers, owner);
  const btcPriceOracle = await deployOracleIfNeeded(ethers);

  const initialGovernor = envAddress("BLOCKCOOP_GOVERNOR_ADDRESS", deployer.address) || deployer.address;

  console.log(`Deploying BlockCoop to ${network.name} (${providerNetwork.chainId}) with ${deployer.address}`);
  console.log(`Owner: ${owner}`);
  console.log(`Treasury: ${treasury}`);
  console.log(`Governance mode: ${governanceMode}`);
  console.log(`Governor bootstrap: ${initialGovernor}`);
  console.log(`MUSD: ${musd.address} (${musd.source})`);
  console.log(`Wrapped BTC: ${wrappedBtc.address} (${wrappedBtc.source})`);
  console.log(`Passport registry: ${passportRegistry.address} (${passportRegistry.source})`);
  console.log(`BTC price oracle: ${btcPriceOracle.address} (${btcPriceOracle.source})`);

  const ReserveFund = await ethers.getContractFactory("ReserveFund");
  const reserveFund = await ReserveFund.deploy(owner, musd.address, deployer.address, initialGovernor);
  await reserveFund.waitForDeployment();

  const BlockCoopVault = await ethers.getContractFactory("BlockCoopVault");
  const vault = await BlockCoopVault.deploy(
    owner,
    wrappedBtc.address,
    musd.address,
    passportRegistry.address,
    await reserveFund.getAddress(),
    initialGovernor,
    treasury,
    btcPriceOracle.address
  );
  await vault.waitForDeployment();

  const setVaultTx = await reserveFund.setVault(await vault.getAddress());
  await setVaultTx.wait();

  let governorDeployment = null;
  let finalGovernor = initialGovernor;

  if (governanceMode === GOVERNANCE_MODES.contract) {
    const CoopGovernor = await ethers.getContractFactory("CoopGovernor");
    const governor = await CoopGovernor.deploy(owner, passportRegistry.address, await vault.getAddress());
    await governor.waitForDeployment();

    finalGovernor = await governor.getAddress();
    governorDeployment = {
      address: finalGovernor,
      contractName: "contracts/CoopGovernor.sol:CoopGovernor",
      constructorArguments: [owner, passportRegistry.address, await vault.getAddress()]
    };

    await (await vault.setGovernor(finalGovernor)).wait();
    await (await reserveFund.setGovernor(finalGovernor)).wait();
  }

  const verificationTargets = [
    {
      name: "ReserveFund",
      contract: "contracts/ReserveFund.sol:ReserveFund",
      address: await reserveFund.getAddress(),
      constructorArguments: [owner, musd.address, deployer.address, initialGovernor]
    },
    {
      name: "BlockCoopVault",
      contract: "contracts/BlockCoopVault.sol:BlockCoopVault",
      address: await vault.getAddress(),
      constructorArguments: [
        owner,
        wrappedBtc.address,
        musd.address,
        passportRegistry.address,
        await reserveFund.getAddress(),
        initialGovernor,
        treasury,
        btcPriceOracle.address
      ]
    }
  ];

  if (wrappedBtc.source === "deployed") {
    verificationTargets.push({
      name: "MockWrappedBtc",
      contract: wrappedBtc.contractName,
      address: wrappedBtc.address,
      constructorArguments: wrappedBtc.constructorArguments
    });
  }

  if (musd.source === "deployed") {
    verificationTargets.push({
      name: "MockMUSD",
      contract: musd.contractName,
      address: musd.address,
      constructorArguments: musd.constructorArguments
    });
  }

  if (passportRegistry.source === "deployed") {
    verificationTargets.push({
      name: "PassportRegistry",
      contract: passportRegistry.contractName,
      address: passportRegistry.address,
      constructorArguments: passportRegistry.constructorArguments
    });
  }

  if (btcPriceOracle.source === "deployed") {
    verificationTargets.push({
      name: "MockBtcPriceOracle",
      contract: btcPriceOracle.contractName,
      address: btcPriceOracle.address,
      constructorArguments: btcPriceOracle.constructorArguments
    });
  }

  if (governorDeployment) {
    verificationTargets.push({
      name: "CoopGovernor",
      contract: governorDeployment.contractName,
      address: governorDeployment.address,
      constructorArguments: governorDeployment.constructorArguments
    });
  }

  const deployment = {
    network: network.name,
    chainId: Number(providerNetwork.chainId),
    deployedAt: new Date().toISOString(),
    governanceMode,
    deployer: deployer.address,
    owner,
    treasury,
    initialGovernor,
    finalGovernor,
    components: {
      musd,
      wrappedBtc,
      passportRegistry,
      btcPriceOracle,
      reserveFund: {
        address: await reserveFund.getAddress(),
        source: "deployed"
      },
      blockCoopVault: {
        address: await vault.getAddress(),
        source: "deployed"
      },
      coopGovernor: governorDeployment
        ? {
            address: governorDeployment.address,
            source: "deployed"
          }
        : {
            address: initialGovernor,
            source: "external-eoa"
          }
    },
    verificationTargets
  };

  const outputPath = path.join(__dirname, "..", "deployed_addresses.json");
  writeJson(outputPath, deployment);

  const mobileConfigPath = path.join(__dirname, "..", "mobile", "assets", "config", "runtime.json");
  const mobileRpcUrl = normalizeRpcUrl(
    envValue("SPECTRUM_MEZO_TESTNET_RPC", "https://rpc.test.mezo.org/")
  );
  const officialMezoRpcUrl = "https://rpc.test.mezo.org/";
  writeJson(mobileConfigPath, {
    rpcUrl: mobileRpcUrl,
    walletRpcUrl: mobileRpcUrl,
    walletExtraRpcUrls:
      mobileRpcUrl === officialMezoRpcUrl ? [] : [officialMezoRpcUrl],
    chainId: Number(providerNetwork.chainId),
    explorerBaseUrl: "https://explorer.test.mezo.org",
    ownerAddress: owner,
    vaultAddress: deployment.components.blockCoopVault.address,
    reserveAddress: deployment.components.reserveFund.address,
    governorAddress: deployment.components.coopGovernor.address,
    musdAddress: musd.address,
    wrappedBtcAddress: wrappedBtc.address,
    passportRegistryAddress: passportRegistry.address,
    btcPriceOracleAddress: btcPriceOracle.address,
    governanceMode,
    defaultMemberAddress: envAddress("MEZO_MEMBER_ADDRESS", deployer.address) || deployer.address,
    signerPrivateKey: "",
    reownProjectId: envValue("REOWN_PROJECT_ID")
  });

  console.log(`ReserveFund deployed to: ${deployment.components.reserveFund.address}`);
  console.log(`BlockCoopVault deployed to: ${deployment.components.blockCoopVault.address}`);
  console.log(`Deployment manifest written to ${outputPath}`);
  console.log(`Mobile runtime config written to ${mobileConfigPath}`);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
