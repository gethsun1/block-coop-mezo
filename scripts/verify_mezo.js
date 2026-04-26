const fs = require("fs");
const path = require("path");
const hre = require("hardhat");

function readDeployment() {
  const deploymentPath = path.join(__dirname, "..", "deployed_addresses.json");
  if (!fs.existsSync(deploymentPath)) {
    throw new Error(`Missing deployment manifest at ${deploymentPath}. Run the deployment script first.`);
  }

  return JSON.parse(fs.readFileSync(deploymentPath, "utf8"));
}

async function main() {
  const deployment = readDeployment();
  const targets = Array.isArray(deployment.verificationTargets) ? deployment.verificationTargets : [];

  if (targets.length === 0) {
    throw new Error("No verification targets found in deployed_addresses.json");
  }

  for (const target of targets) {
    console.log(`Verifying ${target.name} at ${target.address}`);

    try {
      await hre.run("verify:verify", {
        address: target.address,
        contract: target.contract,
        constructorArguments: target.constructorArguments || []
      });
    } catch (error) {
      const message = error instanceof Error ? error.message : String(error);
      if (
        message.includes("Already Verified") ||
        message.includes("already verified") ||
        message.includes("Contract source code already verified")
      ) {
        console.log(`Skipping ${target.name}: already verified`);
        continue;
      }

      throw error;
    }
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
