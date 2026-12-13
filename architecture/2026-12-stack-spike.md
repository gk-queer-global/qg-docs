# QueerGlobal stack spike: what to keep, change and build in 2026

As of 12 December 2026.

**Recommendation:** keep the product idea, the React screens and Cloudflare as the host. Build the working prototype as one small app on Cloudflare Workers, with a SQLite database (D1), file storage (R2) and an open-source login library (Better Auth). Its backend runs on a new, small edge version of the hub, kept in hub-framework beside the Go server version, which takes over parts of the backend once more people work on it. The app runs on Cloudflare's free tier, deploys from GitHub, and can be driven from a phone.

The hub was designed so many volunteers could each write a piece of the backend in their own language. The original maintainer's last commit was 17 October 2024, so today there is one maintainer. For now the Go server would be a framework that one person maintains on top of the product itself, and it saves no data yet.

## What exists today

Every repo was cloned and tried on 12 December 2026 (Go 1.24.7, Node 22.23.5).

| Repo | What it is | Stack | Last real work | Builds and runs today |
| --- | --- | --- | --- | --- |
| hub-framework | Custom backend framework plus a "recipe" example app | Go 1.22, Echo web server, Badger (an on-disk key-value store), HashiCorp Raft, OpenTelemetry, Sentry; a Python (Flask) side service | 26 Oct 2026 | Builds; `go vet` clean; 15 test packages pass. Boots and answers `/health`. A POST returns 200 but stores nothing: every storage target in the example is `Noop`. Deployed on Railway (project qg-hub-staging, last deploy 21 Nov 2026 from commit 9ca23ab) with no public address. |
| qg-config-go | Small Go library that reads settings from a file or environment variables | Go 1.18 module | 18 Oct 2026 | Builds; tests pass. Nothing uses it. |
| qg-frontend-v2 | The intended web app | Create React App 5, React 17, React Router 5, React-Bootstrap 1, styled-components 5, Storybook 8.6; Cloudflare Pages with a password gate | 11 Dec 2026 | Installs and builds for production. Gate tests 11 of 11 pass. Home and About have real screens; the other routes are headings only. No backend. |
| queerglobal.com | Marketing site | Hand-written HTML and CSS; Cloudflare Pages with the same password gate | 30 Oct 2026 | Tests 14 of 14 pass. |
| qg-docs | Contributor guides | Markdown | 7 Nov 2023 | Not code. Still describes a plan of 10 microservices. |
| qg-artwork-api | API description for uploaded artwork | OpenAPI spec and mock scripts | 22 Jul 2023 | Spec only; useful as a data model reference. |
| qg-application | Placeholder for the app on the hub | README only | 22 Sep 2024 | Empty. |
| blog | Placeholder | LICENSE only | 6 Mar 2024 | Empty. |

Today nothing talks to anything. Both websites are static and password-gated, the web app has no backend to call, and the hub runs on Railway with no address and no storage. This matches the November architecture review ([GKT-1895](https://linear.app/gkt/issue/GKT-1895)) and is unchanged since.

## Why the current design does not fit 2026

- **It was built for a crowd that is not there.** The hub's main idea is "write any endpoint in any language". That only pays off with many contributors. With one maintainer, it adds a framework to maintain, a network hop per task, and a contract between services to keep in step.
- **Small teams are moving back to one deployable app.** Current guidance for small and early teams is to start with a monolith and give it clear internal modules (a "modular monolith"), splitting out a service only for a named reason ([Encore, Oct 2026](https://encore.dev/articles/monolith-vs-microservices)).
- **The parts are aging out.** Go 1.22 lost support on 11 February 2025; Go 1.26 and 1.27 are current ([endoflife.date](https://endoflife.date/golang)). Create React App was retired by the React team in February 2025 ([react.dev](https://vi.react.dev/blog/2025/02/14/sunsetting-create-react-app)). React 17 gets security fixes only; React 19.3.1 is current ([endoflife.date](https://endoflife.date/react)). React Router 8 (June 2026) needs React 19.2.7+, Vite 7+ and Node 22 ([Remix blog](https://remix.run/blog/react-router-v8)).
- **The hard parts are missing.** There is no storage, no login and no permission model in the hub ([GKT-1935](https://linear.app/gkt/issue/GKT-1935), [GKT-1937](https://linear.app/gkt/issue/GKT-1937)). Those are exactly what the prototype needs first.

## Recommendation by layer

"Keep" means use as is, "Upgrade" means same thing on newer versions, "Replace" means use something else.

| Layer | Today | Call | 2026 choice | Why |
| --- | --- | --- | --- | --- |
| Hosting | Cloudflare Pages for the sites, Railway for the hub | Upgrade | Cloudflare Workers with static assets for everything | Workers can do everything Pages does plus databases, queues, cron and containers. Static asset requests are free on both. Cloudflare publishes a Pages-to-Workers migration guide ([Cloudflare](https://developers.cloudflare.com/workers/static-assets/migrate-from-pages/)). Railway is no longer needed. |
| Web app | Create React App, React 17, React Router 5 | Upgrade | React 19 with React Router 8 in "framework mode" (the router also runs server code for each page), built with Vite | The React team names React Router as a recommended path off Create React App. Cloudflare's own scaffold targets React Router 8 on Workers, with the database reachable from page code ([Cloudflare](https://developers.cloudflare.com/workers/frameworks/framework-guides/react-router)). Existing components and pages carry over. Supersedes [GKT-1314](https://linear.app/gkt/issue/GKT-1314). |
| Backend | hub-framework (Go) plus a Python side service | Split | The edge version of the hub (TypeScript, new, in `hub-framework/edge`) running inside the React Router app, with Resource, Profile, Event and Artwork as hub aggregates | One deploy and one language while one person builds it. The Go server version stays in the same repo and takes over an aggregate when more people join ([section below](#one-hub-framework-two-versions)). |
| Database | Badger on the container's disk (nothing written today) | Replace | Cloudflare D1, a managed SQLite database | Free tier: 5 million rows read and 100,000 rows written per day, 5 GB stored ([Cloudflare](https://developers.cloudflare.com/d1/platform/pricing/)). Since 1 September 2026 queries over the daily free limit fail until midnight UTC rather than bill ([Cloudflare](https://developers.cloudflare.com/changelog/post/2026-09-01-d1-free-tier-limit-enforcement/)). Settles [GKT-1935](https://linear.app/gkt/issue/GKT-1935). |
| Search | A planned search microservice | Replace | SQLite full-text search (FTS5) inside D1 | D1 supports the FTS5 module ([Cloudflare](https://developers.cloudflare.com/d1/reference/sql-statements)). No separate search service to run. |
| File uploads (artwork) | Planned artwork microservice | Replace | Cloudflare R2 object storage | Same account and bindings as the app. The artwork OpenAPI spec is kept as the field list. |
| Login for members | None | Replace | Better Auth, an open-source TypeScript login library | Version 1.5 (Feb 2026) accepts a D1 database directly ([Better Auth](https://better-auth.com/blog/1-5)). Its Cloudflare guide covers the Worker settings it needs, such as reading the visitor IP from `cf-connecting-ip` for rate limits ([Better Auth](https://better-auth.com/docs/beta/guides/cloudflare)). Settles [GKT-1937](https://linear.app/gkt/issue/GKT-1937). |
| Staging and admin gate | Basic Auth middleware copied into two repos | Replace | Cloudflare Access (Zero Trust) in front of staging | Free for up to 50 users ([Cloudflare](https://www.cloudflare.com/plans/sase-zero-trust.md)). Already used on staging.grandkru.com with GitHub sign-in. Removes the duplicated gate code. |
| Settings and secrets | qg-config-go | Replace | Worker bindings and secrets, fed from Doppler | Workers already get settings this way. Archive qg-config-go (settles [GKT-1938](https://linear.app/gkt/issue/GKT-1938)). |
| Side jobs (emails, notifications) | Hub "remote tasks" over HTTP | Replace | n8n webhooks called from the app | Uses the n8n instance already running for Grand Kru. Cloudflare Queues or Workflows only if n8n stops being enough. |
| Marketing site | Static HTML on Pages | Keep | Same files, moved to Workers static assets when convenient | Works and is tested. Later it can become the public pages of the app. |
| Docs | qg-docs from 2023 | Upgrade | Rewrite the architecture section around the new design; keep these spikes here | The current text describes 10 microservices that will not be built. |
| Placeholder repos | blog, qg-application, qg-artwork-api | Archive | Read-only on GitHub | Nothing to keep running. |

### Options looked at and not picked

- **Rails 8 monolith.** Strong fit for Mark's skills: first-party SQLite support, and Solid Queue, Solid Cache and Solid Cable by default, so no Redis; Kamal 2 deploys it ([Honeybadger](https://honeybadger.io/blog/rails-8)). It needs an always-on server, though: Railway's free plan sleeps idle apps and caps a service at 0.5 GB RAM ([Railway](https://docs.railway.com/pricing/plans)), and Cloudflare Containers need the $5 Workers Paid plan ([Cloudflare](https://developers.cloudflare.com/containers/pricing/)). It also means rewriting the React screens or running two stacks. Good second choice if server-side Ruby matters more than free hosting.
- **PocketBase.** A single Go program with SQLite, logins, file storage, live updates and an admin screen, MIT licensed ([pkg.go.dev](https://pkg.go.dev/github.com/pocketbase/pocketbase@v0.40.3)). Closest to the hub in spirit and very quick to stand up. Not picked because it is still pre-1.0 with no promise of backward compatibility, and it needs a server with a disk volume.
- **Keep and finish the hub.** It builds and its tests pass, so this is possible. It would need storage, login, permissions, a Go upgrade and a module path change ([GKT-1939](https://linear.app/gkt/issue/GKT-1939)) before it does anything a user sees. That is more work than the whole prototype today; the section on the two versions says when it pays off.
- **All Go.** Laravel Go, a full-stack Go framework from the Laravel team, released its first beta (v0.1.0) on 2 December 2026: MIT licensed, Go 1.27 or later, React screens through Inertia, Postgres, MySQL or SQLite. Before 1.0 its APIs and settings may break, and there is no date for a stable release ([Laravel Magazine](https://laravelmagazine.com/laravel-go-beta-full-stack-framework)). Go inside a Worker is still marked experimental, with D1 support in alpha ([workers-go](https://pkg.go.dev/github.com/syumai/workers-go)). So an all-Go stack today means an always-on server, like Rails, plus betting the prototype on a ten-day-old beta. Worth another look when Laravel Go reaches 1.0; the Go server version of the hub is the Go path in the meantime.
- **Federated social protocols (ActivityPub, AT Protocol).** Worth a later spike if QueerGlobal wants members to follow each other across networks. Not needed for a resource directory prototype.

## Target shape

```text
Visitor (phone or desktop)
   |
   v
Cloudflare Access  (staging only: Mark and testers sign in with GitHub)
   |
   v
One Cloudflare Worker: QueerGlobal app (React 19 + React Router 8)
   |-- pages: home, resources, resource detail, submit, profile, admin queue
   |-- hub edge version (from hub-framework/edge): /api/<aggregate> routes, steps, D1 adapter
   |-- aggregates: Resource, Profile, Event, Artwork (JSON Schema + YAML in the hub's format)
   |-- Better Auth (member sign-in) -----------> D1 (users, sessions)
   |-- data access ----------------------------> D1 (resources, profiles, events; FTS5 search)
   |-- uploads --------------------------------> R2 (artwork, images)
   `-- side jobs ------------------------------> n8n webhooks (emails, alerts)

queerglobal.com (static marketing pages) stays as is until it is folded into the app.
```

## Plan to a working prototype

Done when: on qg.staging.grandkru.com, a tester signs in, submits a resource, an admin approves it, and it shows up in search. The host name follows the `<app>.staging.grandkru.com` standard; "qg" is a placeholder Mark can change.

1. **Upgrade the web app in place.** In qg-frontend-v2, move to Vite, React 19 and React Router 8 framework mode on Workers, using Cloudflare's React Router scaffold. Port the existing Home and About screens. Keeps the repo's history and open pull requests.
2. **Build the edge version and model the core data.** In hub-framework/edge, write the small runtime: load the aggregate files, run the steps, store through a D1 adapter, serve `/api/<aggregate>`, with the recipe example and the conformance suite passing. Then write the Resource aggregate in the app, as a JSON Schema file in the hub's format plus its steps (title, kind such as medical, financial, business or event, location, link, description, status of pending or approved, submitter). D1 migration plus seed data. Add an FTS5 search table.
3. **Build the read path.** Resource list, detail page and search, rendered on the server.
4. **Add member sign-in.** Better Auth with email links and GitHub or Google sign-in, stored in D1.
5. **Build the write path.** Submit form for signed-in members; an admin queue to approve or reject.
6. **Add uploads.** Artwork and resource images into R2, using the fields from the qg-artwork-api spec.
7. **Put staging behind Cloudflare Access** and deploy from GitHub Actions on every merge to main.
8. **Tests at every level.** Unit tests for the domain modules, integration tests against a local D1 with Cloudflare's Vitest pool, and end-to-end tests with Playwright (already in the repo), plus written manual test steps.
9. **Tidy the old pieces.** Stop the Railway project until the Go server version is needed, archive qg-config-go and the three placeholder repos, and update qg-docs.

Steps 2, 3, 5 and 8 now exist as prototype B, built in qg-application instead of in place in qg-frontend-v2 so it could be compared side by side with the existing stack. The measured comparison, AI coding-agent evals and decision matrix are in [the prototype comparison](2026-12-prototype-comparison.md).

## One hub framework, two versions

The hub's real strength is that each contributor can write a workflow step in their own language. That pays off once several people work on the backend. So hub-framework holds two versions that run the same aggregates: a small edge version for Workers, which the prototype uses, and the existing Go server version, which takes over one aggregate at a time when more people join, with no rewrite of the app. The repo's own guide, [When to upgrade](https://github.com/gk-queer-global/hub-framework/blob/claude/project-thread-varrr5/docs/when-to-upgrade.md), covers the same ground for contributors.

**Shared by both versions**

- **Same data model.** Each module is an aggregate (a main record with everything nested inside it, such as a Resource) described by a JSON Schema file in the hub's own format, draft 2020-12, as in `example/recipe-app/schemas`. The edge version checks requests against those files with @cfworker/json-schema, a validator made for Workers, which cannot run the generated code the usual validator (Ajv) relies on ([README](https://cdn.jsdelivr.net/npm/@cfworker/json-schema@4.1.1/README.md)).
- **Same pipeline.** Each aggregate has ordered inbound steps, a store and ordered outbound steps, matching the hub's `inbound`, `target` and `outbound`. In the edge version these are `WorkflowStep` and `AggregateRepository` interfaces; in Go they are the existing task and target types. This is "ports and adapters", Alistair Cockburn's pattern: the core talks to the outside only through interfaces, and adapters plug in behind them ([Wikipedia](https://en.wikipedia.org/wiki/Hexagonal_architecture_(software))).
- **Same routes.** Both serve `/api/<aggregate>` with GET, POST, PUT and DELETE, the methods the hub's handlers take, so an aggregate can move between versions without touching the screens.
- **One conformance suite.** `conformance/` holds HTTP test cases written as data (a request plus the expected status and body), run against the recipe example on both versions in CI. If both pass, an aggregate behaves the same after it moves. This is Martin Fowler's contract test idea applied to two implementations of one contract ([Martin Fowler](https://martinfowler.com/bliki/ContractTest.html)).
- **A private door into the store, opened only when an aggregate moves.** An `/internal/<aggregate>` route lets another service save into D1. It ships at step 3 of the move below, not before, and it fails closed: the Worker checks a shared secret from a binding (`INTERNAL_WRITE_SECRET`, set from Doppler) on every request, on every hostname, with a constant-time comparison, and returns 401 without it. Cloudflare Access on staging (plan step 7) is an extra gate for browsers, not the lock on writes. The `workers.dev` address and preview URLs stay off (`workers_dev = false`, `preview_urls = false`), so the Worker answers only on its own domains ([workers.dev](https://developers.cloudflare.com/workers/configuration/routing/workers-dev/), [preview URLs](https://developers.cloudflare.com/changelog/2025-09-17-update-preview-url-setting)). The Go server's remote HTTP target (`service/target/remotehttpservice`) then writes there with the secret, so all data stays in one database. D1's own REST API is meant for managing databases, not app traffic ([Cloudflare](https://developers.cloudflare.com/d1/best-practices/query-d1/)).
- **One repository.** Each version gets its own CI job filtered by path, plus a conformance job; Dependabot watches both Go modules and npm; the edge package uses `edge-vX.Y.Z` release tags so Go never reads them as module versions. The Go server keeps its CI on every pull request. GitHub reported 46 open Dependabot alerts on its main branch on 12 December 2026 (9 critical), so it needs a dependency pass before it serves anyone.

**When to move an aggregate to the Go server version (any one of these)**

- Two or more people contribute to the backend regularly, and at least one wants to work in a language other than TypeScript.
- A step needs something Workers cannot run, such as a Python library for image or text processing.
- One aggregate needs to deploy or scale on its own schedule.

**How an aggregate moves**

This follows the strangler fig pattern: new parts grow beside the old ones and take over piece by piece ([Martin Fowler](https://www.martinfowler.com/bliki/StranglerFigApplication.html)).

1. Get the Go server ready once: a current Go release, sign-in and permissions ([GKT-1937](https://linear.app/gkt/issue/GKT-1937)) and the module path ([GKT-1939](https://linear.app/gkt/issue/GKT-1939)). Teach the remote HTTP target to send the shared secret as a header; today it sends only `Content-Type` and an allowlist of the incoming request's headers. Storage ([GKT-1935](https://linear.app/gkt/issue/GKT-1935)) is settled by the remote HTTP target into D1.
2. Deploy it at hub.staging.grandkru.com ([GKT-1462](https://linear.app/gkt/issue/GKT-1462)), on Railway or on Cloudflare Containers (needs the $5 a month Workers Paid plan).
3. Pick one aggregate, open its `/internal/<aggregate>` route with the secret check above, and switch it to the `HubRepository` adapter, which sends its requests to the Go server. A setting per aggregate chooses the D1 adapter or the hub adapter, so going back is one setting change.
4. Contributors write that aggregate's steps in their own language. The Go server runs them and saves through the Worker's private door into D1. Moving back is the same setting change; the data never left D1.
5. Repeat for other aggregates only where it pays off.

```text
Edge:      Screen -> /api/resource -> edge steps -> D1 adapter -------------------> D1
Server:    Screen -> /api/resource -> hub adapter -> Go server (steps in any language)
                                                     `-> remote HTTP target -> /internal/resource -> D1
```

## Security reviews

Security gets several checks, spread across the build, so no single review has to catch everything. Each one has a named owner and a written result in qg-docs.

1. **Dependency pass on hub-framework, now.** GitHub reported 46 open Dependabot alerts on its main branch (9 critical, 9 high, 27 moderate, 1 low). Run `govulncheck ./...`, which narrows the list to problems in code the hub actually calls, fix or upgrade those first, and add govulncheck to CI so new ones fail the build.
2. **Threat model before the write path (plan step 5).** One short session on the four questions: what are we building, what can go wrong, what will we do about it, and did we do a good enough job. Walk the sign-in, submit, approve and upload flows through STRIDE (spoofing, tampering, repudiation, information disclosure, denial of service, elevation of privilege). Each threat becomes a ticket or a test.
3. **Every pull request.** Dependabot for npm and Go, `npm audit` and govulncheck in CI, a code scanner (Semgrep Community Edition or its open fork Opengrep), and the review bots already on the repos. Any change that touches sign-in, permissions, uploads, secrets or the private `/internal` route also needs a second reviewer who did not write it: the hub's original author.
4. **Checklist review before testers and before launch.** Use OWASP ASVS 5.0 (May 2025): Level 1 across the app, Level 2 for sign-in, sessions, access control and stored member data. Once before staging opens to testers (plan step 7) and again before the public launch.
5. **Before any aggregate moves to the Go server.** Review the `/internal` secret check, how the secret is rotated, the Go server's sign-in and permissions ([GKT-1937](https://linear.app/gkt/issue/GKT-1937) hub-framework: write an ADR for identity and authorization before it serves user data), and repeat the threat model for the new path.
6. **Monthly.** Clear new alerts, rotate the Doppler secrets that have a rotation date, and check who has access to Cloudflare, GitHub and Doppler.

## Decisions for Mark

- Go with the Cloudflare Workers path, or prefer Rails 8 (second choice) or PocketBase?
- Staging host name: qg.staging.grandkru.com unless he picks another.
- Are the three signals for moving an aggregate to the Go server the right ones?

## Related tickets

- [GKT-1885](https://linear.app/gkt/issue/GKT-1885) gk-queer-global org up to spec: roadmap Nov 16 to Dec 27
- [GKT-1895](https://linear.app/gkt/issue/GKT-1895) gk-queer-global P4: architecture evaluation of the QueerGlobal stack (Nov 21 to 24)
- [GKT-1314](https://linear.app/gkt/issue/GKT-1314) QueerGlobal frontend: move the site's build from Create React App to Vite (bigger change)
- [GKT-1935](https://linear.app/gkt/issue/GKT-1935) hub-framework: choose where aggregate data is stored before any real data (every example target is Noop today)
- [GKT-1937](https://linear.app/gkt/issue/GKT-1937) hub-framework: write an ADR for identity and authorization before it serves user data
- [GKT-1938](https://linear.app/gkt/issue/GKT-1938) qg-config-go: decide whether hub-framework adopts it or the library is archived
- [GKT-1462](https://linear.app/gkt/issue/GKT-1462) hub-framework: deploy hub-app and python-handler on Railway at hub.staging.grandkru.com
- [GKT-1939](https://linear.app/gkt/issue/GKT-1939) gk-queer-global Go repos: decide the Go module path (still github.com/QueerGlobal/...)

## Sources

All pages opened 11 to 12 December 2026.

- [Sunsetting Create React App](https://vi.react.dev/blog/2025/02/14/sunsetting-create-react-app), React team, 14 Feb 2025
- [React Router v8](https://remix.run/blog/react-router-v8), Remix blog, 17 Jun 2026
- [React Router on Workers](https://developers.cloudflare.com/workers/frameworks/framework-guides/react-router), Cloudflare docs
- [React release support](https://endoflife.date/react), endoflife.date
- [Go release support](https://endoflife.date/golang), endoflife.date
- [Migrate from Pages to Workers](https://developers.cloudflare.com/workers/static-assets/migrate-from-pages/), Cloudflare docs
- [D1 pricing](https://developers.cloudflare.com/d1/platform/pricing/) and [D1 free tier enforcement](https://developers.cloudflare.com/changelog/post/2026-09-01-d1-free-tier-limit-enforcement/), Cloudflare
- [D1 SQL statements (FTS5)](https://developers.cloudflare.com/d1/reference/sql-statements), Cloudflare docs
- [Containers GA](https://developers.cloudflare.com/changelog/post/2026-04-13-containers-sandbox-ga/) and [Containers pricing](https://developers.cloudflare.com/containers/pricing/), Cloudflare
- [Zero Trust plans](https://www.cloudflare.com/plans/sase-zero-trust.md), Cloudflare
- [Better Auth 1.5](https://better-auth.com/blog/1-5) and [Better Auth on Cloudflare](https://better-auth.com/docs/beta/guides/cloudflare)
- [Railway plans](https://docs.railway.com/pricing/plans), Railway docs
- [PocketBase on pkg.go.dev](https://pkg.go.dev/github.com/pocketbase/pocketbase@v0.40.3)
- [Rails 8](https://honeybadger.io/blog/rails-8), Honeybadger
- [Strangler Fig](https://www.martinfowler.com/bliki/StranglerFigApplication.html), Martin Fowler, 22 Aug 2024
- [Hexagonal architecture (ports and adapters)](https://en.wikipedia.org/wiki/Hexagonal_architecture_(software)), Wikipedia
- [@cfworker/json-schema README](https://cdn.jsdelivr.net/npm/@cfworker/json-schema@4.1.1/README.md)
- [Contract Test](https://martinfowler.com/bliki/ContractTest.html), Martin Fowler, 12 Jan 2011
- [Laravel Go beta](https://laravelmagazine.com/laravel-go-beta-full-stack-framework), Laravel Magazine, 4 Dec 2026
- [workers-go](https://pkg.go.dev/github.com/syumai/workers-go), pkg.go.dev
- [Query D1](https://developers.cloudflare.com/d1/best-practices/query-d1/), Cloudflare docs
- [workers.dev route](https://developers.cloudflare.com/workers/configuration/routing/workers-dev/) and [Preview URLs opt-in](https://developers.cloudflare.com/changelog/2025-09-17-update-preview-url-setting), Cloudflare
- [Monolith vs microservices](https://encore.dev/articles/monolith-vs-microservices), Encore, Oct 2026
- [OWASP ASVS](https://github.com/OWASP/ASVS), version 5.0.0, May 2025
- [Threat Modeling Cheat Sheet (STRIDE)](https://cheatsheetseries.owasp.org/cheatsheets/Threat_Modeling_Cheat_Sheet.html), OWASP
- [govulncheck](https://pkg.go.dev/golang.org/x/vuln/cmd/govulncheck), Go team
- [Opengrep launches as a free fork after Semgrep licence change](https://thenewstack.io/opengrep-launches-as-free-fork-after-semgrep-license-shift/), The New Stack, 20 Feb 2025
- November review: [QueerGlobal architecture evaluation](https://linear.app/gkt/document/queerglobal-architecture-evaluation-p4-draft-2026-11-19-f5f4c331a5c2), Linear
