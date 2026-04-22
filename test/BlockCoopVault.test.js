const { loadFixture, time } = require("@nomicfoundation/hardhat-network-helpers");
const { anyValue } = require("@nomicfoundation/hardhat-chai-matchers/withArgs");
const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("BlockCoopVault", function () {
  const ONE_BTC = 100_000_000n;
  const BTC_PRICE = ethers.parseEther("100000");
  const YEAR = 365 * 24 * 60 * 60;
  const SMALL_TOLERANCE = ethers.parseEther("0.0001");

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

  it("allows borrowing within the approved credit limit", async function () {
    const fixture = await loadFixture(deployVaultFixture);
    const { member, musd, vault } = fixture;

    await depositAndApproveCredit(fixture, ethers.parseEther("50000"));

    const borrowAmount = ethers.parseEther("40000");

    await expect(vault.connect(member).borrow(borrowAmount))
      .to.emit(vault, "Borrowed")
      .withArgs(member.address, borrowAmount, 100n, borrowAmount);

    const [principalDebt, accruedInterest, totalDebt] = await vault.debtOf(member.address);
    expect(principalDebt).to.equal(borrowAmount);
    expect(accruedInterest).to.equal(0);
    expect(totalDebt).to.equal(borrowAmount);
    expect(await musd.balanceOf(member.address)).to.equal(borrowAmount);
    expect(await vault.availableCredit(member.address)).to.equal(ethers.parseEther("10000"));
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
    expect(principalDebt).to.be.closeTo(ethers.parseEther("30000"), SMALL_TOLERANCE);
    expect(accruedInterest).to.equal(0);
    expect(totalDebt).to.be.closeTo(ethers.parseEther("30000"), SMALL_TOLERANCE);
    expect(await musd.balanceOf(vault.target)).to.be.lessThan(SMALL_TOLERANCE);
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
    expect(principalDebt).to.equal(principal);
    expect(accruedInterest).to.be.closeTo(ethers.parseEther("365"), SMALL_TOLERANCE);
    expect(totalDebt).to.be.closeTo(ethers.parseEther("36865"), SMALL_TOLERANCE);

    await musd.mint(member.address, ethers.parseEther("365"));
    await musd.connect(member).approve(vault.target, totalDebt);

    await expect(vault.connect(member).repay(totalDebt)).to.emit(vault, "ReserveContributionAllocated");

    expect(await reserveFund.availableReserves()).to.be.closeTo(ethers.parseEther("73"), SMALL_TOLERANCE);
    expect(await vault.totalInterestCollected()).to.be.closeTo(ethers.parseEther("365"), SMALL_TOLERANCE);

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
});
