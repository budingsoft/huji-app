# Hackathon Integration Module

Adds three new pages (CraftsmanRegisterPage, VerifyPage, MyTeapotsPage)
and a thin ApiClient talking to the .NET backend that orchestrates 0G
Storage uploads and on-chain minting via the HuJiOrigin ERC-721 contract.

Wire each page into your app's main tab/router container to enable the flows.
Configure `BASE` in `ApiClient.ets` to your deployed backend host.

Related repos:
- https://github.com/budingsoft/huji-backend (.NET 8 orchestrator)
- https://github.com/budingsoft/huji-contracts (Solidity on 0G EVM)
