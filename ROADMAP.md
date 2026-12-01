# Besu QBFT Operations Roadmap

Goal: learn to run and operate Hyperledger Besu networks by building one end to end, breaking it on purpose, fixing it, and publishing both the failure and the fix.

Three rules apply to every phase:

1. **Break and fix, published.** Every phase includes deliberate failures. Each one gets a write-up in `docs/incidents/NNN-title.md`: symptom, how it was detected (which metric, alert, or log), root cause, fix, and prevention. The fixes are committed and the write-ups are public.
2. **Observability from the start.** Prometheus is part of the Phase 0 walking skeleton and Grafana arrives in Phase 1 with the first validators, not at the end. A failure you cannot see on a dashboard does not count as understood.
3. **CD from the first commit.** Follow the [CD Migration Guide](https://github.com/bdfinst/cd-migration) greenfield path (pipeline first, hello world to production on day one): trunk-based development (Path 1, short-lived branches merged within a day via PR), one pipeline as the only path to any environment, build once and promote the same artifact, fast feedback, and every commit releasable.

Each phase ends with a **checkpoint** you can verify. Aim for about one week per phase.

## Phase 0: Feature zero - the pipeline, deployed end to end

Per the [greenfield guide](https://beyond.minimumcd.org/docs/greenfield/): "The pipeline is feature zero." Nothing chain-related is written until a trivial change has gone through the pipeline all the way to production and back out again.

### Vertical slices (tracer bullets)

Build thin end-to-end slices in this order. Each slice goes through the pipeline to production, so the path is proven first and then thickened. Do not start a slice until the previous one is deployed. Each is small enough to finish in a day or two and merges to trunk on its own.

| # | Slice | What it proves | Done when (demo) |
|---|-------|----------------|------------------|
| 0.1 | **Tracer bullet: commit to CI** | Trunk, CI and branch protection work | `make ci` runs one trivial passing test; GitHub Actions runs it on push; direct push to `main` is rejected; a failing test turns the build red |
| 0.2 | **Hello world to production** | The whole path: build, package, deploy, verify | Pipeline deploys one Besu node (single-validator QBFT genesis, throwaway key, pinned image digest, config bundle as the artifact) to the production target; `eth_blockNumber` advances and the pipeline checks it after deploy |
| 0.3 | **Rollback** | You can undo before you need to | A deliberately broken release fails the post-deploy check; re-running the pipeline on the previous artifact restores service; time to restore is recorded |
| 0.4 | **Format and lint gate** | The quality standard is enforced from line one | yamllint, shellcheck, shfmt, markdownlint, `docker compose config` run in CI and in pre-commit (under about 10 s); a badly formatted file is rejected |
| 0.5 | **Security gate** | Findings block from day one | gitleaks and Trivy (image and config, fail on HIGH/CRITICAL) in the pipeline; a committed fake secret and a known-vulnerable image each fail the build; Dependabot or Renovate enabled |
| 0.6 | **Contract tests** | Dependencies you rely on are asserted | Deterministic tests assert the JSON-RPC methods you use (`eth_blockNumber`, `net_peerCount`, `qbft_*`) and the Besu metric names your alerts will use; they gate deployment |
| 0.7 | **Observability tracer** | Monitoring is wired before there is anything to monitor | Prometheus deployed alongside the node by the same pipeline and scraping it; the post-deploy check also asserts the target is `up` and block height metric increases |
| 0.8 | **Unit and integration test layers** | The test architecture exists | Unit tests for genesis/extraData templating and key-to-address helpers; one integration test against a real Besu container; a separate component test with test doubles |
| 0.9 | **Delivery metrics** | You can see how you deliver | Pipeline appends deploy time, lead time, and result to `docs/metrics.md` (or a CSV); change failure rate and time to restore are derivable |
| 0.10 | **Gaps and conventions** | Compromises are explicit | `docs/production-gaps.md` lists every difference between your target and real production; PR/commit convention check added if you chose one; config toggles (compose profiles, Helm values) documented |

Rules for every slice: never use `latest` (images, runners, tools); pin GitHub Actions by full commit SHA with the version in a comment, and container images by version plus digest; a single `make` target runs it locally and in CI; artifacts stay immutable (build once, promote); tests that block deployment are deterministic; write the test first.

The checklists below are the full inventory the slices cover. Use them to check nothing was missed, not as an order of work.

**Repo and flow**
- [ ] Public repo, trunk-based development **Path 1: short-lived branches** (per the guide). Decision: every change goes through a pull request; no direct pushes to `main`.
  - Branch lives under 24 hours: pull latest trunk, branch, small focused change, PR, merge to trunk the same day, delete the branch.
  - Ruleset on `main`: require a pull request, require the `ci` status check, block force pushes and deletion; delete head branches on merge. Consider "require branches up to date" only if you see stale-merge breakage.
  - Review: solo repo, so no required approvals; self-review the diff before merging. Revisit if others join.
  - Squash merge, so each PR is one small atomic commit on trunk.
  - Track branch age (target under 24 h) and integration frequency (at least one merge per day) in `docs/metrics.md`.
  - The post-merge run on `main` builds the artifact and deploys; if it goes red, fix or revert immediately before anything else merges.
- [ ] Repo layout: `compose/`, `helm/`, `terraform/`, `monitoring/`, `tests/`, `docs/runbook.md`, `docs/incidents/`, `.github/workflows/`.

**Validations that exist before the first feature** (these define the quality standard)
- [ ] Formatting and linting: yamllint, shellcheck, shfmt, markdownlint, `docker compose config`, later `helm lint` and `terraform fmt/validate`. The pipeline rejects unformatted code.
- [ ] Test framework configured with a first passing test (for example bats for scripts, plus a trivial "stack config is valid" test). The test runner is never something to set up later.
- [ ] Security scanning that blocks the build from day one: secret scan (gitleaks), Trivy on images and config (fail on HIGH/CRITICAL), dependency updates (Dependabot or Renovate).
- [ ] Commit message or PR convention check, if you choose to enforce one.
- [ ] Pre-commit hooks run the fast subset of the same checks locally (about 10 seconds).
- [ ] One command builds, tests, and packages (`make ci` or similar); the pipeline just calls it.

**Test architecture, designed before there are tests** (everything that blocks deployment is deterministic)
- [ ] Unit: script and config logic (key and address derivation, extraData encoding, genesis templating).
- [ ] Integration: each external boundary against a real dependency (Besu container, Prometheus scrape).
- [ ] Component: one service in isolation with test doubles.
- [ ] Contract: assert the JSON-RPC responses you depend on (`qbft_*`, `net_peerCount`, `eth_blockNumber`) and the Besu metric names your alerts use, so a Besu upgrade that renames one fails the build.

**Walking skeleton: deploy "hello world" to production on day one**
- [ ] Define "production" for this project (a small cloud VM, or the target environment you will actually use). Deploy a minimal single Besu node plus Prometheus, through the pipeline, with a health check (`eth_blockNumber`/`/liveness`) verified after deploy.
- [ ] Build once, immutable artifact (pinned image digest plus versioned config bundle), externalized configuration, no per-environment rebuilds.
- [ ] Rollback is tested now: deploy a deliberately broken version, watch the post-deploy check fail, roll back by re-running the pipeline on the previous artifact.
- [ ] If you cannot deploy to a real production environment, deploy as close as you can and keep a **gaps list** in `docs/production-gaps.md` (network, credentials, scale, data volume). Every non-production environment is an approximation; track each gap until it closes.

**Delivery metrics from day one** (`docs/metrics.md`)
- [ ] Deployment frequency, lead time for changes, change failure rate, and time to restore (MTTR). MTTR is fed by your break-and-fix incidents.

**Ways of working**
- [ ] Small vertical slices: every later item in this roadmap is delivered as a thin, independently deployable change, not a batch.
- [ ] Feature flags or equivalent toggles (compose profiles, Helm values) so deploy is decoupled from release.

**Avoid** (greenfield "common mistakes"): "add tests later", "add the pipeline later", feature branches, designing for scale before you have users.

**Checkpoint (greenfield checklist)**: pipeline runs on every push to trunk; a first test passes; hello world is deployed to production by the pipeline; rollback is tested; artifacts are immutable; a PR with bad YAML or a leaked fake secret is blocked; DORA metrics are being recorded.

## Phase 1: 4-validator QBFT with Docker Compose, with monitoring

**Build**
- [ ] Generate 4 node keys (`besu public-key export --node-private-key-file=...`) and derive addresses (`export-address`).
- [ ] Hand-write `genesis.json`: `config.qbft` (`blockperiodseconds`, `epochlength`, `requesttimeoutseconds`), `chainId`, fork blocks, gas settings.
- [ ] Build `extraData` with `besu rlp encode --from=toEncode.json --type=QBFT_EXTRA_DATA`.
- [ ] Compose file: 4 services, static IPs, `--bootnodes` with enodes, `--genesis-file`, `--node-private-key-file`, a volume per node, `--rpc-http-api=ETH,NET,QBFT`.
- [ ] **Monitoring in the same compose file**: `--metrics-enabled` on every node, Prometheus scraping all nodes, Grafana provisioned from files (datasource and Besu dashboard committed, not clicked together).
- [ ] First alerts as code: block height not advancing, peer count below 3.
- [ ] Pipeline adds a smoke test: bring up the compose stack in CI, assert 4 validators, blocks advancing, 3 peers per node, Prometheus targets all up.

**Learn**: how extraData encodes validators, enode URLs, peering, proposer rotation, which Besu metrics matter (block height, peers, round changes).

**Checkpoint**: `qbft_getValidatorsByBlockNumber` returns 4; blocks advance; `net_peerCount` = 3 on each node; the Grafana dashboard shows all of it; CI smoke test is green.

## Phase 2: Operations, break and fix

Each item below is an incident: break it, observe it on the dashboard first, diagnose, fix, then publish `docs/incidents/NNN-*.md`.

- [ ] **RPC node**: non-validator, same genesis, bootnodes only. Send a tx through it (Foundry `cast send`).
- [ ] **Add a validator**: start node 5, then `qbft_proposeValidatorVote(addr, true)` from a majority (3 of 4). Watch `qbft_getValidatorsByBlockNumber`.
- [ ] **Remove a validator**: vote `false`, then stop the node.
- [ ] **Incident: quorum loss.** BFT needs ⌈2n/3⌉ validators (n=4 → 3). Stop 2 validators: the chain halts and txs stay pending. Confirm the stalled-block alert fires, then restart one and watch recovery. Note the round-change logs and `qbft_getPendingVotes`.
- [ ] **Incident: genesis mismatch.** Start a node with a different genesis; capture the error and how the dashboard looks.
- [ ] **Incident: lost or wiped node DB.** Wipe it, resync, record time to restore.
- [ ] **Incident: wrong or missing node key.** The node comes up with a different identity and the enode no longer matches the bootnode list.
- [ ] **Incident: stuck vote.** A validator vote that never reaches majority; find it with `qbft_getPendingVotes` and discard it.
- [ ] **Incident: network partition.** Split 2/2 with `docker network disconnect`; observe the halt and heal.
- [ ] Each fix lands through the pipeline. Where a failure can be detected earlier (a config check, an alert rule), add that check and note it in the write-up.

**Checkpoint**: at least 5 published incident write-ups, each with a detecting alert or a new check; a `docs/runbook.md` index of "symptom → check → fix".

## Phase 3: Kubernetes + Helm, then Terraform

- [ ] **kind** (or k3s) cluster.
- [ ] Helm chart: a StatefulSet per validator (PVC), a headless Service for stable DNS, Secrets for node keys, a ConfigMap for genesis, and a separate RPC Deployment/Service.
- [ ] Monitoring moves with it: ServiceMonitors (kube-prometheus-stack), dashboards and alert rules as ConfigMaps/PrometheusRules in the chart.
- [ ] Gotchas: the enode needs a resolvable host (`--p2p-host`, DNS names, `--Xdns-enabled`), pod restarts, PVC retention, stable node identity.
- [ ] Rolling upgrade of the Besu version, one validator at a time, without halting (quorum math). Build once, promote the same chart and image digest.
- [ ] **Terraform**: provision the cluster (`tehcyx/kind` provider, or a cloud cluster), deploy the chart with the Helm provider; use variables, outputs, and local or remote state.
- [ ] **Incidents**: pod deleted (identity and PVC survive), PVC lost, bad rolling upgrade that drops below quorum (and the rollback), node key Secret rotated by mistake, DNS not resolving. Publish each write-up.

**Checkpoint**: `terraform apply` from scratch gives a working chain with dashboards; `terraform destroy` cleans up; 4 or more new incident write-ups.

## Phase 4: Security hardening and the full delivery pipeline

- [ ] **Lock down RPC**: no external RPC on validators; RPC node behind an ingress or reverse proxy with auth (JWT via `--rpc-http-authentication-enabled`, or nginx plus allow-list); restrict `--rpc-http-api` (drop ADMIN/DEBUG/MINER); `--host-allowlist`; NetworkPolicies; secrets management (sealed-secrets/SOPS); non-root containers.
- [ ] **Alerts review**: block height stalled, peer count < 3, validator count changes, round changes rising, disk filling. Every alert links to its runbook entry.
- [ ] **Extend the Phase 0 pipeline** (it already exists; add stages, do not rebuild it):
  - Commit stage (fast, minutes): add `helm lint`, `terraform fmt/validate`, tflint, `trivy config` on Helm and Terraform.
  - Acceptance stage: deploy the exact built artifact into a fresh kind cluster, assert blocks advance, RPC auth rejects anonymous calls, and the quorum-loss scenario halts and recovers.
  - Security: SBOM generation, Trivy image scan on every build.
  - Deploy: the same pipeline promotes the tested artifact to production; no manual deploys, no rebuilds per environment.
- [ ] Pipeline is fast and trusted: track pipeline duration and flaky-test rate; fix flakiness immediately rather than rerunning.
- [ ] Rollback is a pipeline run of the previous artifact; test it.
- [ ] **Incidents**: anonymous RPC call succeeds (misconfigured allowlist), vulnerable image blocked by Trivy, leaked key caught by the secret scan. Publish each write-up.

**Checkpoint**: kill a validator in kind and see the alert fire; an unauthenticated RPC call is rejected; the pipeline is green end to end; delivery metrics are populated.

## Phase 5: Publish

README sections:
- **What I built**: architecture diagram and how to run each phase.
- **What I broke and fixed**: table linking every incident write-up with symptom, detection, time to restore.
- **How it is delivered**: pipeline diagram and delivery metrics.
- **What I did not do**, for example: no HA across zones, no key management/HSM, no permissioning (node/account or onchain), no privacy (Tessera), no load testing, no production-grade backup/DR, test keys only.
- **Lessons learned**.

Never commit real keys; label the generated ones as throwaway.

**Checkpoint**: a stranger can clone the repo and reach a working chain with dashboards by following the README; every incident write-up is public.

## Stretch goals (from `things-to-learn.md`)

- [ ] Permissioning: file-based node and account permissioning, then onchain.
- [ ] Key management: a Vault or KMS-backed signing approach, with a write-up of the trade-offs versus keys on disk.
- [ ] Storage and sync: Bonsai vs Forest, sync modes, full vs archive nodes, RocksDB I/O.
- [ ] Validator selection via a contract instead of RPC voting.
- [ ] Image signing (cosign) and provenance attestation.

## Resources

- Besu docs: QBFT, "Create a private network", metrics and monitoring, `qbft_*` API reference.
- [CD Migration Guide](https://beyond.minimumcd.org/) and [MinimumCD.org](https://minimumcd.org) for pipeline and trunk-based practices.
- Consensys `quorum-dev-quickstart` and `quorum-kubernetes`: compare against your own build afterwards.
- QBFT / IBFT 2.0 specifications.
