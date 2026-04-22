const { simulateTx, parseUnits, vaultInterface } = require("./_shared");

async function main() {
  const borrower = process.env.SIM_BORROWER;
  const vault = process.env.BLOCKCOOP_VAULT_ADDRESS;

  if (!borrower || !vault) {
    throw new Error("Missing SIM_BORROWER or BLOCKCOOP_VAULT_ADDRESS");
  }

  const iface = vaultInterface();
  const amount = parseUnits(process.env.BORROW_AMOUNT || "5000", 18);

  await simulateTx({
    from: borrower,
    to: vault,
    gas: "0x0f4240",
    gasPrice: "0x0",
    value: "0x0",
    data: iface.encodeFunctionData("borrow", [amount])
  });
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});

