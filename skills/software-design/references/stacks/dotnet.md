# .NET stack adapter

`scripts/stacks/dotnet.sh` implements contract §6 for C# repos. Only `dotnet` (SDK 8+) is required, as
`preflight.sh` checks. Everything else is optional: when absent, the adapter prints one stderr line and
returns 1, and the gate turns that into a skip notice (or exit 1 under `--harness git|none`). It never
prints a stack trace. Config already in the repo wins: templates in `assets/templates/dotnet/` are
installed only when the target file is absent, and `install.sh` prints a `merge:` snippet otherwise.

| Layer | Tool | Scope behaviour |
| --- | --- | --- |
| Format (fix) | `dotnet format` | `file`/`closure`: `--include <changed .cs files>` per owning project; `full`: every target |
| Types + lint | `dotnet build --no-incremental` diagnostics | `file`: file's project, diagnostics for that file only; `closure`: affected projects; `full`: solution or every project |
| Architecture | NetArchTest test project | `dotnet test --filter Category=Architecture` when any C# or project file changed |
| Dead code | IDE0051 / IDE0052 | reported by the build diagnostics |
| Affected tests | `dotnet test --filter "Category!=Architecture"` | `closure`: test projects that reference a changed project; `full`: all |

## Format and lint

`sd_dotnet_fix` runs `dotnet format` (whitespace, style and analyzers, severity `warn`) and never fails
the run because code is unfixable: a nonzero exit is left to the check step. Only exit 126/127 returns 1.
`--include` takes repo-relative paths. A format run costs about 4-6 s, so it belongs to `fix`, not to
`sd_dotnet_check_file`, which is a single-project build (about 1.2 s in the fixture).

Build output lines `path(line,col): warning CODE: message [project]` become `path:line CODE message`.
Warnings from NuGet restore (`NU*`) and MSBuild (`MSB*`) are dropped so results do not depend on restore
history; an `error MSB*`/`NU*` is an infrastructure failure (return 1, reason on stderr). `--no-incremental`
is required: MSBuild skips CoreCompile when inputs are unchanged, so analyzer warnings would vanish on
the second run. `closure` keeps warnings only for changed files and every error in the affected projects.

## Types

`Directory.Build.props` sets `<Nullable>enable</Nullable>`, `<ImplicitUsings>` and
`<EnforceCodeStyleInBuild>true</EnforceCodeStyleInBuild>` for every project below it. Nullable flow
warnings (CS86xx) are violations the gate reports; they are not silenced per file.
`TreatWarningsAsErrors` is opt-in per project with `<SdStrict>true</SdStrict>`, so brownfield projects
keep building and the baseline ratchet (below) carries the existing warnings. Severities live in
`.editorconfig` (`dotnet_diagnostic.<ID>.severity`).

## Architecture fitness

Template: `tests/Architecture.Tests/` (xUnit + `NetArchTest.Rules`). The csproj references every
project under `src/**` and passes the names to the test as assembly metadata, because the compiler drops
a project reference that no code uses. `LayeringTests` holds one rule: types in a `Domain` namespace
must not depend on an `Infrastructure`, `Application`, `Presentation`, `Web` or `Api` namespace.
Tag every architecture test `[Trait("Category", "Architecture")]`. A failure message carries one
machine line, `ARCH|<rule>|<TypeA>;<TypeB>`, which the adapter maps to the declaring file:
`src/App.Domain/Bad.cs:5 arch.domain-no-outer-layer App.Domain.Bad depends on a layer it must not ...`.
Add rules by copying the `[Fact]`; keep the `ARCH|` message shape. ArchUnitNET also works if the project
references it; detection is `NetArchTest|ArchUnitNET` in a csproj, but only the NetArchTest template ships.

## Dead code

IDE0051 (unused private member) and IDE0052 (unread private member) are set to `warning` in the
`.editorconfig` fragment and reported by the build because `EnforceCodeStyleInBuild` is on. The format
step removes IDE0051 members automatically when it runs first. IDE0005 (unused using) is not enabled:
it needs `GenerateDocumentationFile` to report in build, which adds CS1591 noise.

## Mutation

Optional and off by default. The gate calls `sd_dotnet_mutation` only under `--scope full` with
`SD_MUTATION=1`. It runs `dotnet-stryker` (or `dotnet stryker` from a tool manifest) with
`--since:<HEAD sha> --break-at 0 --reporter cleartext -O <tmpdir>` from each test project, so only code
changed since HEAD is mutated, and nothing is written into the repo. A score below `SD_MUTATION_MIN`
(default 60) yields `path:1 mutation.score <test-project> mutation score N% is below M%`. Tool missing,
no git HEAD, or Stryker failing without a score returns 1. Install: `dotnet tool install -g dotnet-stryker`.

## Property / stateful

Deferred. FsCheck or CsCheck properties run as ordinary `dotnet test` tests and are covered by the
affected-tests step. No dedicated tool is wired and none is verified here.

## Contracts

Deferred. Consumer-driven contract tests (for example Pact) are plain test projects and run with the
affected-tests step. No dedicated tool is wired and none is verified here.

## Formal

Not applicable to the adapter. State-machine checks are authored per project as ordinary tests.

## Runtime

Not gated by the adapter. Runtime fail-closed and tenant-scoping rules are code review items
(`references/review-checklist.md`), enforced by tests the project writes.

## Cross-cutting checks

`diff-guard.sh` (removed assertions) and `ratchet.sh` run from the gate and need nothing from this
adapter. `sd_dotnet_fingerprints` feeds the baseline and ratchet: build diagnostics become
`msbuild|CODE|path|message` (line and column dropped, whitespace collapsed) and architecture failures
become `netarchtest|arch.<rule>|path|message`, so baselines live in `design/baseline/dotnet-msbuild.txt`
and `dotnet-netarchtest.txt`. Failing unit tests are not fingerprinted. Codemods: Roslyn code fixes
through `dotnet format style|analyzers --diagnostics <ID>`.

Fragments: `.github/workflows/software-design-dotnet.yml` (full gate on pull requests) and
`lefthook-dotnet.yml` (staged-file `dotnet format --verify-no-changes`, to merge by hand). Install renders the gate path into the CI fragment.

## Verified

Context7 was over quota on 2026-12-16, so docs came from the vendor sites above and from running the
tools. `--since:HEAD` is rejected by Stryker 4.x ("No branch or tag or commit found"); the adapter passes
the commit sha. dotnet-stryker 5.2.0 failed to install under SDK 9.0.100, so 4.16.0 is the verified version.

| Tool | Version or doc page | Flags | Checked |
| --- | --- | --- | --- |
| dotnet format | https://learn.microsoft.com/en-us/dotnet/core/tools/dotnet-format (SDK 9.0.100) | `--include`, `--verify-no-changes`, `--no-restore`, `--severity`, `--diagnostics`; subcommands `style`, `analyzers`, `whitespace` | 2026-12-16 |
| dotnet build | SDK 9.0.100, `dotnet build --help` | `--no-incremental`, `--no-restore`, `-v q`, `-nologo` | 2026-12-16 |
| dotnet test | SDK 9.0.100, `dotnet test --help` | `--filter "Category=Architecture"`, `--filter "Category!=Architecture"`, `-nologo` | 2026-12-16 |
| NetArchTest.Rules | 1.3.2 (nuget.org; https://github.com/BenMorris/NetArchTest README) | `Types.InAssemblies`, `ResideInNamespaceMatching`, `ShouldNot().HaveDependencyOnAny`, `GetResult().FailingTypeNames` | 2026-12-16 |
| IDE0051 / IDE0052 | https://learn.microsoft.com/dotnet/fundamentals/code-analysis/style-rules/ide0051 and ide0052 | `dotnet_diagnostic.<ID>.severity = warning` | 2026-12-16 |
| xunit / Microsoft.NET.Test.Sdk / xunit.runner.visualstudio | 2.9.3 / 17.11.1 / 2.8.2 (nuget.org, restored and run) | `[Trait("Category", ...)]` | 2026-12-16 |
| Stryker.NET | dotnet-stryker 4.16.0 (https://stryker-mutator.io/docs/stryker-net/configuration/; flags run against the installed tool) | `--since:<committish>`, `--break-at`, `--reporter cleartext`, `-O`, `--skip-version-check` | 2026-12-16 |
