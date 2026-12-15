#![no_std]
use soroban_sdk::{contract, contracterror, contractimpl, symbol_short, Address, Env};

#[contract]
pub struct FirstRepair;

#[contracterror]
#[derive(Copy, Clone, Debug, Eq, PartialEq)]
#[repr(u32)]
pub enum Error {
    AlreadyIssued = 1,
}

#[contractimpl]
impl FirstRepair {
    // Set atomically at deployment. No public initialization or admin rotation.
    pub fn __constructor(env: Env, issuer: Address) {
        env.storage().instance().set(&symbol_short!("issuer"), &issuer);
    }

    pub fn issuer(env: Env) -> Address {
        env.storage().instance().get(&symbol_short!("issuer")).unwrap()
    }

    // Zero means absent. No player identity or off-chain session data.
    pub fn earned(env: Env, player: Address) -> u32 {
        env.storage().persistent().get(&player).unwrap_or(0)
    }

    pub fn award(env: Env, player: Address) -> Result<u32, Error> {
        Self::issuer(env.clone()).require_auth();
        let store = env.storage().persistent();
        if store.has(&player) {
            return Err(Error::AlreadyIssued);
        }
        let ledger = env.ledger().sequence();
        store.set(&player, &ledger);
        let ttl = env.storage().max_ttl().min(1_000_000);
        store.extend_ttl(&player, ttl / 2, ttl);
        env.storage().instance().extend_ttl(ttl / 2, ttl);
        Ok(ledger)
    }
}
