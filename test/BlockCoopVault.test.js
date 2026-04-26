const { loadFixture, time } = require("@nomicfoundation/hardhat-network-helpers");
const { anyValue } = require("@nomicfoundation/hardhat-chai-matchers/withArgs");
const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("BlockCoopVault", function () {
  const ONE_BTC = 100_000_000n;
  const BTC_PRICE = ethers.parseEther("100000");
  const YEAR = 365 * 24 * 60 * 60;
  const SMALL_TOLERANCE = ethers.parseEther("0.0001");
  const GAS_COMPENSATION = ethers.parseEther("200");

  async function deployVaultFixture() {
    const [owner, governor, treasury, member, liquidator, outsider] = await ethers.getSigners();

    const MockERC20 = await ethers.getContractFactory("MockERC20");
    const wrappedBtc = await MockERC20.deploy("Wrapped BTC", "WBTC", 8);

    const MockMUSD = await ethers.getContractFactory("MockMUSD");
    const musd = await MockMUSD.deploy();

    const MockMezoPassport = await ethers.getContractFactory("MockMezoPassport");
    const passport = await MockMezoPassport.deploy();

    const MockBtcPriceOracle = await ethers.getContractFactory("MockBtcPriceOracle");
    const oracle = await MockBtcPriceOracle.deploy();
    await oracle.setPrice(BTC_PRICE);

    const ReserveFund = await ethers.getContractFactory("ReserveFund");
    const reserveFund = await ReserveFund.deploy(owner.address, musd.target, owner.address, governor.address);

    const BlockCoopVault = await ethers.getContractFactory("BlockCoopVault");
    const vault = await BlockCoopVault.deploy(
      owner.address,
      wrappedBtc.target,
      musd.target,
      passport.target,
      reserveFund.target,
      governor.address,
      treasury.address,
      oracle.target
    );

    await reserveFund.connect(owner).setVault(vault.target);

    await passport.setStatus(member.address, true, true, ethers.id("member"));
    await passport.setStatus(liquidator.address, true, true, ethers.id("liquidator"));

    await wrappedBtc.mint(member.address, ONE_BTC * 10n);
    await wrappedBtc.connect(member).approve(vault.target, ethers.MaxUint256);

    return {
      owner,
      governor,
      treasury,
      member,
      liquidator,
      outsider,
      wrappedBtc,
      musd,
      passport,
      oracle,
      reserveFund,
      vault
    };
  }

  async function depositAndApproveCredit(fixture, creditLimit = ethers.parseEther("50000")) {
    const { member, governor, vault } = fixture;
    await vault.connect(member).joinCoop();
    await vault.connect(member).depositWrapped(ONE_BTC);
    await vault.connect(governor).setCreditLimit(member.address, creditLimit);
  }

  it("handles deposit flow and tracks pooled collateral", async function () {
    const { member, vault } = await loadFixture(deployVaultFixture);

    await expect(vault.connect(member).depositWrapped(ONE_BTC))
      .to.emit(vault, "WrappedDeposited")
      .withArgs(member.address, ONE_BTC, ethers.parseEther("1"));

    const position = await vault.getPosition(member.address);
    expect(position.shares).to.equal(ethers.parseEther("1"));
    expect(position.wrappedCollateral).to.equal(ONE_BTC);
    expect(position.normalizedCollateral).to.equal(ethers.parseEther("1"));

    expect(await vault.totalWrappedCollateral()).to.equal(ONE_BTC);
    expect(await vault.totalShares()).to.equal(ethers.parseEther("1"));
    expect(await vault.totalValueLocked()).to.equal(BTC_PRICE);
  });

  it("allows native deposits through depositNative without triggering reentrancy guard", async function () {
    const { member, vault } = await loadFixture(deployVaultFixture);

    await expect(vault.connect(member).depositNative({ value: ethers.parseEther("1") }))
      .to.emit(vault, "NativeDeposited")
      .withArgs(member.address, ethers.parseEther("1"), ethers.parseEther("1"));

    const position = await vault.getPosition(member.address);
    expect(position.nativeCollateral).to.equal(ethers.parseEther("1"));
    expect(position.shares).to.equal(ethers.parseEther("1"));
  });

  it("allows native deposits through receive()", async function () {
    const { member, vault } = await loadFixture(deployVaultFixture);

    await expect(member.sendTransaction({ to: vault.target, value: ethers.parseEther("0.5") }))
      .to.emit(vault, "NativeDeposited")
      .withArgs(member.address, ethers.parseEther("0.5"), ethers.parseEther("0.5"));

    const position = await vault.getPosition(member.address);
    expect(position.nativeCollateral).to.equal(ethers.parseEther("0.5"));
  });

  it("records coop membership through joinCoop for the dashboard flow", async function () {
    const { member, vault } = await loadFixture(deployVaultFixture);

    await expect(vault.connect(member).joinCoop())
      .to.emit(vault, "CoopJoined")
      .withArgs(member.address, anyValue);

    expect(await vault.isActiveMember(member.address)).to.equal(true);
    expect(await vault.joinedCoopAt(member.address)).to.be.greaterThan(0);
  });

  it("allows borrowing within the approved credit limit", async function () {
    const fixture = await loadFixture(deployVaultFixture);
    const { member, musd, vault } = fixture;

    await depositAndApproveCredit(fixture, ethers.parseEther("50000"));

    const borrowAmount = ethers.parseEther("40000");

    await expect(vault.connect(member).borrow(borrowAmount))
      .to.emit(vault, "Borrowed")
      .withArgs(member.address, borrowAmount, 100n, borrowAmount + GAS_COMPENSATION);

    const [principalDebt, accruedInterest, totalDebt] = await vault.debtOf(member.address);
    expect(principalDebt).to.equal(borrowAmount + GAS_COMPENSATION);
    expect(accruedInterest).to.equal(0);
    expect(totalDebt).to.equal(borrowAmount + GAS_COMPENSATION);
    expect(await musd.balanceOf(member.address)).to.equal(borrowAmount);
    expect(await musd.balanceOf(vault.target)).to.be.closeTo(GAS_COMPENSATION, SMALL_TOLERANCE);
    expect(await vault.availableCredit(member.address)).to.equal(ethers.parseEther("9800"));
  });

  it("requires joining the coop before governance can approve credit", async function () {
    const fixture = await loadFixture(deployVaultFixture);
    const { member, governor, vault } = fixture;

    await expect(vault.connect(governor).setCreditLimit(member.address, ethers.parseEther("50000"))).to.be.revertedWith(
      "BlockCoopVault: coop not joined"
    );
  });

  it("requires joining the coop before borrowing", async function () {
    const fixture = await loadFixture(deployVaultFixture);
    const { member, vault } = fixture;

    await vault.connect(member).depositWrapped(ONE_BTC);
    await expect(vault.connect(member).borrow(ethers.parseEther("1"))).to.be.revertedWith(
      "BlockCoopVault: coop not joined"
    );
  });

  it("requires a registered Mezo passport before borrowing", async function () {
    const fixture = await loadFixture(deployVaultFixture);
    const { member, passport, vault } = fixture;

    await depositAndApproveCredit(fixture, ethers.parseEther("50000"));
    await passport.setRegistered(member.address, false);

    await expect(vault.connect(member).borrow(ethers.parseEther("1"))).to.be.revertedWith(
      "BlockCoopVault: member not verified"
    );
  });

  it("reverts when borrowing above the coop-approved or collateral-backed limit", async function () {
    const fixture = await loadFixture(deployVaultFixture);
    const { member, vault } = fixture;

    await depositAndApproveCredit(fixture, ethers.parseEther("30000"));

    await expect(vault.connect(member).borrow(ethers.parseEther("30000.000000000000000001"))).to.be.revertedWith(
      "BlockCoopVault: credit limit exceeded"
    );
  });

  it("applies repay logic and reduces principal debt", async function () {
    const fixture = await loadFixture(deployVaultFixture);
    const { member, musd, reserveFund, vault } = fixture;

    await depositAndApproveCredit(fixture, ethers.parseEther("50000"));
    await vault.connect(member).borrow(ethers.parseEther("40000"));

    const repayAmount = ethers.parseEther("10000");
    await musd.connect(member).approve(vault.target, repayAmount);

    await expect(vault.connect(member).repay(repayAmount)).to.emit(vault, "Repaid");

    const [principalDebt, accruedInterest, totalDebt] = await vault.debtOf(member.address);
    expect(principalDebt).to.be.closeTo(ethers.parseEther("30200"), SMALL_TOLERANCE);
    expect(accruedInterest).to.equal(0);
    expect(totalDebt).to.be.closeTo(ethers.parseEther("30200"), SMALL_TOLERANCE);
    expect(await musd.balanceOf(vault.target)).to.be.closeTo(GAS_COMPENSATION, SMALL_TOLERANCE);
    expect(await reserveFund.availableReserves()).to.be.lessThan(SMALL_TOLERANCE);
  });

  it("accrues 1 percent annual interest and routes reserve share on repayment", async function () {
    const fixture = await loadFixture(deployVaultFixture);
    const { member, musd, reserveFund, vault } = fixture;

    await depositAndApproveCredit(fixture, ethers.parseEther("50000"));

    const principal = ethers.parseEther("36500");
    await vault.connect(member).borrow(principal);

    await time.increase(YEAR);

    const [principalDebt, accruedInterest, totalDebt] = await vault.debtOf(member.address);
    expect(principalDebt).to.equal(principal + GAS_COMPENSATION);
    expect(accruedInterest).to.be.closeTo(ethers.parseEther("367"), SMALL_TOLERANCE);
    expect(totalDebt).to.be.closeTo(ethers.parseEther("37067"), SMALL_TOLERANCE);

    const memberBalanceBeforeRepay = await musd.balanceOf(member.address);
    const mintTopUp = totalDebt - memberBalanceBeforeRepay;
    await musd.mint(member.address, mintTopUp);
    await musd.connect(member).approve(vault.target, totalDebt);

    await expect(vault.connect(member).repay(totalDebt)).to.emit(vault, "ReserveContributionAllocated");

    expect(await reserveFund.availableReserves()).to.be.closeTo(ethers.parseEther("73.4"), SMALL_TOLERANCE);
    expect(await vault.totalInterestCollected()).to.be.closeTo(ethers.parseEther("367"), SMALL_TOLERANCE);

    const debtAfter = await vault.debtOf(member.address);
    expect(debtAfter[0]).to.be.lessThan(SMALL_TOLERANCE);
    expect(debtAfter[1]).to.be.lessThan(SMALL_TOLERANCE);
    expect(debtAfter[2]).to.be.lessThan(SMALL_TOLERANCE);
  });

  it("liquidates an unsafe position after an oracle price drop", async function () {
    const fixture = await loadFixture(deployVaultFixture);
    const { member, liquidator, oracle, wrappedBtc, musd, vault } = fixture;

    await depositAndApproveCredit(fixture, ethers.parseEther("50000"));
    await vault.connect(member).borrow(ethers.parseEther("40000"));

    await oracle.setPrice(ethers.parseEther("40000"));

    expect(await vault.isLiquidatable(member.address)).to.equal(true);
    expect(await vault.collateralRatioBps(member.address)).to.be.lessThan(10000n);
    expect(await vault.healthFactor(member.address)).to.be.lessThan(ethers.parseEther("1"));

    const [, , debtToRepay] = await vault.debtOf(member.address);
    await musd.mint(liquidator.address, debtToRepay + ethers.parseEther("1"));
    await musd.connect(liquidator).approve(vault.target, ethers.MaxUint256);

    await expect(vault.connect(liquidator).liquidate(member.address))
      .to.emit(vault, "PositionLiquidated")
      .withArgs(
        member.address,
        liquidator.address,
        anyValue,
        anyValue,
        anyValue,
        anyValue,
        0,
        ONE_BTC
      )
      .and.to.emit(vault, "PositionHealthUpdated")
      .withArgs(member.address, anyValue, anyValue, 0);

    const position = await vault.getPosition(member.address);
    expect(position.wrappedCollateral).to.equal(0);
    expect(position.principalDebt).to.equal(0);
    expect(await wrappedBtc.balanceOf(liquidator.address)).to.equal(ONE_BTC);
    expect(await vault.totalWrappedCollateral()).to.equal(0);
    expect(await vault.totalOutstandingPrincipal()).to.equal(0);
  });

  it("keeps repayment available even after passport registration is removed", async function () {
    const fixture = await loadFixture(deployVaultFixture);
    const { member, musd, passport, vault } = fixture;

    await depositAndApproveCredit(fixture, ethers.parseEther("50000"));
    await vault.connect(member).borrow(ethers.parseEther("1000"));
    await passport.setRegistered(member.address, false);

    const [, , totalDebt] = await vault.debtOf(member.address);
    await musd.mint(member.address, totalDebt);
    await musd.connect(member).approve(vault.target, totalDebt);

    await expect(vault.connect(member).repay(totalDebt)).to.emit(vault, "Repaid");
  });

  it("blocks new borrowing when the projected protocol TCR would enter recovery mode", async function () {
    const fixture = await loadFixture(deployVaultFixture);
    const { owner, member, governor, vault } = fixture;

    await vault.connect(owner).setRiskParameters(2000, 8000, 12000);
    await depositAndApproveCredit(fixture, ethers.parseEther("80000"));

    await expect(vault.connect(member).borrow(ethers.parseEther("70000"))).to.be.revertedWith(
      "BlockCoopVault: recovery mode active"
    );

    await expect(vault.connect(member).borrow(ethers.parseEther("65000"))).to.emit(vault, "Borrowed");
    expect(await vault.inRecoveryMode()).to.equal(false);
  });
});
