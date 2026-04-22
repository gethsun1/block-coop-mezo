const { simulateTx, parseUnits, reserveInterface } = require("./_shared");

async function main() {
  const governor = process.env.SIM_GOVERNOR;
  const reserve = process.env.BLOCKCOOP_RESERVE_ADDRESS;
  const recipient = process.env.TREASURY_ADDRESS || process.env.SIM_GOVERNOR;

  if (!governor || !reserve || !recipient) {
    throw new Error("Missing SIM_GOVERNOR, BLOCKCOOP_RESERVE_ADDRESS or TREASURY_ADDRESS");
  }

  const iface = reserveInterface();
  const amount = parseUnits(process.env.RESERVE_WITHDRAW_AMOUNT || "100000", 18);

  await simulateTx({
    from: governor,
    to: reserve,
    gas: "0x0f4240",
    gasPrice: "0x0",
    value: "0x0",
    data: iface.encodeFunctionData("governanceWithdraw", [recipient, amount])
  });
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});

