const { simulateTx, parseUnits, vaultInterface } = require("./_shared");

async function main() {
  const governor = process.env.SIM_GOVERNOR;
  const defaulter = process.env.SIM_DEFAULTER;
  const vault = process.env.BLOCKCOOP_VAULT_ADDRESS;

  if (!governor || !defaulter || !vault) {
    throw new Error("Missing SIM_GOVERNOR, SIM_DEFAULTER or BLOCKCOOP_VAULT_ADDRESS");
  }

  const iface = vaultInterface();
  const amount = parseUnits(process.env.DEFAULT_COVER_AMOUNT || "2500", 18);

  await simulateTx({
    from: governor,
    to: vault,
    gas: "0x0f4240",
    gasPrice: "0x0",
    value: "0x0",
    data: iface.encodeFunctionData("coverPrincipalDefault", [defaulter, amount])
  });
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});

