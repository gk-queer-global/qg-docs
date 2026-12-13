# QueerGlobal prototypes: existing stack vs the 2026 stack

Measured on 13 December 2026. Tracked in [GKT-2154](https://linear.app/gkt/issue/GKT-2154) (QueerGlobal: build two prototypes (existing Go hub vs Cloudflare Workers) and compare them with tests and evals).

**Recommendation: build on prototype B (one Cloudflare Worker with React Router and D1).** It scores 95 of 100 on the weighted decision matrix below; prototype A scores 70. B halves the code and dependencies, has no known vulnerable packages, has one fewer part to run, and matches the stack Grand Kru already runs. A is much faster on the same machine, and AI coding agents worked on it faster and with smaller changes. Neither difference matters at the traffic a resource directory gets. Keep the Go hub as the planned upgrade path when several teams or services need it, as [the hub's when-to-upgrade guide](https://github.com/gk-queer-global/hub-framework/blob/claude/project-thread-varrr5/docs/when-to-upgrade.md) describes.

## The two prototypes

Both build the same feature: a public resource directory with submit, search, kind filter, detail pages and an admin approval queue. Both pass the same 9-case HTTP contract suite.

| | A: existing stack | B: 2026 stack |
| --- | --- | --- |
| Server | Go hub (`hub-framework/apps/queerglobal`) with SQLite | One Cloudflare Worker serving pages and API, with D1 (Cloudflare's SQLite database) |
| UI | Create React App, React 17, in `qg-frontend-v2`, renders in the browser | React 19 and React Router 8, rendered on the server |
| Shared library | Go hub internals | `hub-framework/edge`, the hub's TypeScript version |
| Code | [hub-framework branch](https://github.com/gk-queer-global/hub-framework/tree/claude/project-thread-varrr5) (PR not opened yet), [qg-frontend-v2 PR 28](https://github.com/gk-queer-global/qg-frontend-v2/pull/28) | [qg-application PR 1](https://github.com/gk-queer-global/qg-application/pull/1), with the edge library on the hub-framework branch |
| Tests | Go unit, integration and end-to-end; Jest screen tests with axe accessibility checks | Vitest unit, integration inside the Workers runtime, end-to-end HTTP and page tests, Playwright browser tests in CI |

To make A work, 12 capabilities had to be added to the Go hub. They include sub-paths such as `/{id}/approve`, client error codes instead of 500 for every error, schema validation that actually runs, an auth step, persistent storage and CORS. Each is now a reusable, tested extension point. Three gaps are still open: process-wide registries, no generic storage target, and health checks living in the app.

## Measured results

Method and raw numbers: [evals/stack](https://github.com/gk-queer-global/hub-framework/tree/claude/project-thread-varrr5/evals/stack), with the report in `results/2026-12-13/report.md`. Both stacks ran on one 4-vCPU container with identical seed data (500 approved and 50 pending resources). B ran under `wrangler dev`, the local Workers runtime, not Cloudflare's network.

| Measure | A | B | Notes |
| --- | --: | --: | --- |
| Contract cases passed | 9/9 | 9/9 | |
| List p99 latency at 200 requests/s | 2.6 ms | 29.8 ms | p99 means 99% of requests were faster than this. |
| Search p99 at 200 requests/s | 7.1 ms | 41.9 ms | |
| Get-by-id p99 at 200 requests/s | 1.6 ms | 31.7 ms | |
| Write p99 at 50 requests/s | 1.9 ms | 15.4 ms | One B run had a 1.6 s outlier. |
| Max throughput, list | 2,331/s | 613/s | |
| Max throughput, write | 4,612/s | 749/s | |
| Start to first answer | 15 ms | 1,688 ms | B's figure is local dev-server start-up. On Cloudflare a Worker starts in an isolate, which Cloudflare's docs describe as about a hundred times faster than a Node process. |
| Memory under load | 30 MiB | 1,322 MiB | B's figure is the local dev tooling. On Cloudflare there is no process to size. |
| Shipped UI, gzip | 163 KiB | 120 KiB | |
| Server artifact, gzip | 5.9 MiB binary | 205 KiB Worker | |
| Known vulnerable npm packages | 1 critical, 18 high, 50 moderate | 0 | A's all come from the Create React App and Storybook build tools. |
| Go vulnerabilities (govulncheck) | 0 | n/a | |
| Static analysis (Semgrep) | 0 high, 40 low | 0 high, 7 medium, 47 low | B's mediums include 2 prototype-pollution patterns in the edge library to review. |
| Fresh clone to running | 59 s | 22 s | Median of 3 runs with empty caches. |
| Source lines | 6,103 | 3,217 | |
| Test lines | 3,859 | 2,046 | |
| Dependencies, direct / total | 53 / 1,738 | 27 / 484 | |
| Parts to run in production | 3 | 2 | A: Go server, SQLite file, static host. B: Worker, D1. |

### Cost at expected traffic

Prices come from the published pages, read on 13 December 2026: [Workers pricing](https://developers.cloudflare.com/workers/platform/pricing/), [D1 pricing](https://developers.cloudflare.com/d1/platform/pricing/) and [Railway plans](https://docs.railway.com/pricing/plans).

| Monthly traffic | A on Railway Hobby + free static host | B on Workers |
| --- | --: | --: |
| Up to 3 million requests | $5 | $0 on the Free plan, if each request stays under its 10 ms CPU limit; otherwise $5 |
| 10 million requests | about $5 plus egress (about $2.50 for 50 GB) | $5 (10 million requests and 30 million CPU ms included) |

A's server needs about 30 MiB of memory and a fraction of a vCPU, so it stays inside Railway's included $5 of usage. Cost does not decide between the two.

## AI coding-agent evals

Method and results: [evals/ai](https://github.com/gk-queer-global/hub-framework/tree/claude/project-thread-varrr5/evals/ai), round 1 in `results/2026-12-13/SUMMARY.md`.

- **Tasks:** five, each worded the same for both stacks: add a field, add a filter, fix a seeded search bug, add a stats endpoint, and tighten validation.
- **Solvers:** each attempt was a fresh Claude coding agent that saw only its workspace.
- **Grading:** hidden executable tests, plus the original contract suite and each stack's own tests. The method follows [SWE-bench](https://arxiv.org/abs/2310.06770).
- **Code quality:** scored separately by two blinded LLM-judge runs against a written rubric, following [Zheng et al. 2023](https://arxiv.org/abs/2306.05685).

| Measure | A | B |
| --- | --: | --: |
| Tasks resolved (pass@1, the share solved on the first try) | 5/5 | 5/5 |
| Agent working time, total | 1,030 s | 1,487 s |
| Agent tokens, total | 1.13 M | 1.27 M |
| Lines added | 1,624 | 2,127 |
| Judge: fits the object model (1–5) | 5.0 | 4.8 |
| Judge: tests added (1–5) | 5.0 | 5.0 |
| Judge: readability (1–5) | 4.7 | 4.3 |

Agents solved every task on both stacks. On B they spent more time, and they tended to build general, descriptor-driven features into the edge library for small asks. Those changes were sound and well tested, but heavier to review. Sample size is 1 attempt per task, so pass@1 cannot separate the stacks. Harder tasks or more attempts per task are the next step.

## Decision matrix

This is a weighted decision matrix (also called a Pugh matrix). Each criterion is scored from 1 to 5 based on the evidence above, multiplied by its weight, and the result is shown out of 100. The weights are a proposal and are open to change.

| Criterion | Weight | A | B | Evidence |
| --- | --: | --: | --: | --- |
| Security posture | 20 | 2 | 5 | 1 critical and 18 high in A's UI toolchain; CRA is no longer maintained |
| Operations: parts, deploys, patching | 20 | 3 | 5 | 3 parts vs 2; B has no server to patch |
| Maintenance surface | 15 | 3 | 5 | Half the code, 28% of the dependencies |
| AI-agent maintainability | 15 | 5 | 4 | Equal pass rate; B took 44% more agent time and gave bigger diffs |
| Performance at expected traffic | 10 | 5 | 4 | A is 4 to 18 times faster locally; both exceed directory traffic by far |
| Cost | 10 | 5 | 5 | About $5 a month each |
| Fit with Grand Kru's stack | 10 | 3 | 5 | Cloudflare Workers is the core stack |
| **Total out of 100** | | **70** | **95** | |

The result holds under different weights. Doubling AI-agent maintainability and performance together still leaves B ahead, 92 to 76.

## Limits of these measurements

- B's latency, start-up and memory figures come from the local Workers runtime. A short benchmark after a staging deploy would give production numbers.
- Load generator and server shared the same 4 vCPUs.
- AI evals: one attempt per task, solvers and judges from the same model family, and no sandbox around the solvers.
- Browser tests for B ran in GitHub Actions only, because browser downloads are blocked in the build environment.

## Glossary

- **p50 / p95 / p99:** the latency below which 50%, 95% or 99% of requests finished.
- **Coordinated omission:** a load-testing error where slow responses delay the next requests and hide the real waiting time. Fixed-rate runs here measure from the time each request should have been sent ([Gil Tene, "How NOT to Measure Latency"](https://www.infoq.com/presentations/latency-response-time/)).
- **pass@1:** the share of tasks an agent solves on its first attempt ([Chen et al. 2021](https://arxiv.org/abs/2107.03374)).
- **FAIL_TO_PASS / PASS_TO_PASS:** tests that must start passing because of the change, and tests that must keep passing.
- **Isolate:** a lightweight sandbox inside one runtime process, which is how Workers run code instead of starting a container.
