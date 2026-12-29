# Changelog

## v1.0.61

- fix: the run log no longer shows the values of the properties in the "JMeter parameter" parameter whose name looks like a secret (it contains key, token, secret, pass, pwd, credential, auth, cookie, session, bearer, jwt or dsn), nor the passwords in URL values, when the test plan prints them, e.g. in a URL or a header. Other properties are settings and stay readable
- chore(deps): replace jmeter's bundled xstream (1.4.21), json-smart and accessors-smart (2.5.2), freemarker (2.3.35), jsoup (1.23.2), rhino (1.7.14.1), batik (1.17) and dnsjava (3.6.5) with the releases that fix CVE-2024-47072, CVE-2024-57699, CVE-2026-84939, CVE-2026-75140, CVE-2025-66453, CVE-2022-44729, CVE-2024-25638, CVE-2023-50387 and CVE-2023-50868. The replaced libraries are now listed in `jmeter-lib-overrides.txt`
- feat(chart): optional NetworkPolicy that only admits the Steadybit agent to the extension port (`networkPolicy.create` or `global.networkPolicy.create`, off by default)

### Dependency updates

- github.com/cenkalti/backoff/v5 v5.0.3 (removed)
- github.com/klauspost/compress v1.20.5 → v1.21.0
- github.com/steadybit/extension-kit v1.13.4 → v1.13.7
- go.opentelemetry.io/contrib/instrumentation/net/http/otelhttp v0.72.0 → v0.73.0
- go.opentelemetry.io/otel/exporters/otlp/otlptrace/otlptracegrpc v1.47.0 → v1.48.0
- go.opentelemetry.io/proto/otlp v1.11.1 → v1.12.0
- golang.org/x/sys v0.50.0 → v0.51.0
- google.golang.org/genproto/* v0.0.0-20261202194610-22e8acf14972 → v0.0.0-20261208174415-ec42e8b014cb (2 modules)

## v1.0.60

### Dependency updates

- github.com/antchfx/xmlquery v1.5.2 → v1.6.0
- github.com/antchfx/xpath v1.3.9 → v1.4.0
- github.com/steadybit/action-kit/go/action_kit_test v1.4.18 → v1.4.19

## v1.0.59

- Maintenance release

## v1.0.58

### Dependency updates

- github.com/steadybit/action-kit/go/action_kit_test v1.4.17 → v1.4.18
- github.com/steadybit/discovery-kit/go/discovery_kit_api v1.8.0 → v1.9.0
- golang.org/x/net v0.63.0 → v0.64.0
- k8s.io/api v0.37.2 → v0.37.3
- k8s.io/apimachinery v0.37.2 → v0.37.3
- k8s.io/client-go v0.37.2 → v0.37.3
- k8s.io/streaming v0.37.2 → v0.37.3

## v1.0.57

- fix: hints and error details state the fact or the next step directly, without "please"
- fix: the run error title says "failed with exit code", like the run log
- fix: sentence case for all user-visible labels, following the [wording guide](https://github.com/steadybit/extension-kit/blob/main/docs/wording.md)

### Dependency updates

- github.com/cenkalti/backoff/v7 v7.0.3 (added)
- github.com/ebitengine/purego v0.11.2 (added)
- github.com/elastic/go-sysinfo v1.15.5 → v1.16.0
- github.com/getkin/kin-openapi v0.153.0 → v0.154.0
- github.com/grpc-ecosystem/grpc-gateway/v2 v2.31.0 → v2.34.0
- github.com/steadybit/action-kit/go/action_kit_sdk v1.4.3 → v1.4.4
- github.com/steadybit/discovery-kit/go/discovery_kit_sdk v1.6.0 → v1.6.1
- github.com/steadybit/extension-kit v1.13.2 → v1.13.4
- go.opentelemetry.io/auto/sdk v1.2.1 → v1.2.2
- go.opentelemetry.io/otel/* v1.47.0 → v1.48.0 (7 modules)
- go.yaml.in/yaml/v3 v3.0.5 → v3.0.6
- golang.org/x/exp v0.0.0-20260908205506-85c1c2202aba → v0.0.0-20261113113407-e3970619a1a4
- golang.org/x/net v0.62.0 → v0.63.0
- golang.org/x/term v0.47.0 → v0.48.0
- google.golang.org/genproto/* v0.0.0-20260928230214-8a89bd6388cc → v0.0.0-20261202194610-22e8acf14972 (2 modules)
- google.golang.org/grpc v1.84.0 → v1.85.0

## v1.0.56

- chore(deps): bump extension-kit to v1.13.1 and discovery-kit SDK to v1.5.1
- chore(deps): update action_kit_sdk to v1.4.3 and discovery_kit_sdk to v1.5.2
- chore(deps): update discovery_kit_sdk to v1.5.3
- chore(deps): update discovery_kit_sdk to v1.6.0
- chore: stop passing the unused token to ghcr-cleanup (#170)
- fix: property values are masked in the logged JMeter command
- fix: targets no longer disappear while the extension runs its first discovery after a restart. Until that discovery has finished, the extension tells the agent that it is not ready yet instead of reporting no targets, and the agent keeps the targets it already had. Needs [agent 2.5.1](https://changelog.steadybit.com/#agent-2.5.1) or later.

## v1.0.55

- chore(deps): bump github.com/KimMachineGun/automemlimit
- chore(deps): bump github.com/steadybit/action-kit/go/action_kit_test
- chore(deps): bump github.com/steadybit/extension-kit
- chore: remove invalid artifacthub.io/images annotation
- ci: CLA check with a GitHub App token (#163)
- ci: restart test environments without the deployer token (#166)
- ci: stop passing unused secrets to the shared workflow (#165)

## v1.0.54

- chore(deps): bump the steadybit group with 2 updates

## v1.0.53

- chore(deps): verify the replaced jackson jars with SHA-256 (#161)

## v1.0.52

- chore(deps): bump github.com/steadybit/action-kit/go/action_kit_api/v2
- chore(deps): bump golang.org/x/net to v0.62.0
- chore(deps): replace jmeter's bundled jackson 2.16.1 with 2.22.4

## v1.0.51

- chore(deps): bump github.com/KimMachineGun/automemlimit
- chore(deps): bump github.com/steadybit/action-kit/go/action_kit_test
- chore(deps): bump github.com/steadybit/extension-kit

## v1.0.50

- chore(deps): bump github.com/antchfx/xmlquery from 1.5.1 to 1.5.2

## v1.0.49

- chore(deps): bump golang.org/x/net to v0.61.0
- chore: ignore JMeter-bundled jackson-core and jsoup CVEs, remove stale entry

## v1.0.48

- chore(deps): bump github.com/steadybit/action-kit/go/action_kit_test

## v1.0.47

- Add OpenTelemetry tracing support
- Update dependencies

## v1.0.46

- chore(deps): bump github.com/KimMachineGun/automemlimit from 0.7.5 to 1.0.0

## v1.0.45

- Zip log artifacts in-process instead of shelling out to zip (#145)
- Update dependencies

## v1.0.44

- chore(deps): bump steadybit kits and drop Go patch pin (#144)

## v1.0.43

- feat: support filtering targets out of discovery

## v1.0.42

- chore(deps): update dependencies

## v1.0.41

- ci: skip build on .trivyignore.yml-only changes [skip ci]

## v1.0.40

- chore(deps): bump go to 1.26.5 (#142)
- refactor: register extension index via exthttp.RegisterRevisionedHandler (#143)

## v1.0.39

- chore(deps): bump github.com/steadybit/action-kit/go/action_kit_sdk
- chore(deps): bump github.com/steadybit/discovery-kit/go/discovery_kit_sdk
- chore(deps): bump github.com/steadybit/extension-kit
- chore: add Claude Code workflows (#137)
- chore: silence SonarQube finding on secrets: inherit in Claude workflows
- fix: resolve data race on the process exit code (#138)
- fix: resolve the data race on the JMeter process exit code between the process-reaping goroutine and the status/stop handlers (via `extcmd.CmdState.Wait`/`ExitCode`)

## v1.0.38

- chore(deps): bump github.com/steadybit/extension-kit

## v1.0.37

- chore(deps): bump golang.org/x/net to v0.55.0 (CVE-2026-39821) (#133)

## v1.0.36

- Maintenance release

## v1.0.35

- chore: update to go 1.26.4
- feat: add weekly auto patch-release workflow

## v1.0.34

- Support discovery group attribute via `STEADYBIT_EXTENSION_DISCOVERY_GROUP` env var (or `discovery.group` Helm value) — when set, the extension adds `steadybit.group=<value>` to every discovered target
- Update dependencies

## v1.0.33

- Bump Go to 1.26.3
- Update dependencies

## v1.0.32

- Bump Go to 1.26.2
- Update alpine packages in Docker image

## v1.0.31

- Bump Go to 1.25.9
- Update dependencies

## v1.0.30

- Update dependencies

## v1.0.29

- Support if-none-match for the extension list endpoint
- feat(chart): split image.name into image.registry + image.name
- Align clusterName template to use dig-based nil-safe pattern
- Support global.priorityClassName
- Update dependencies

## v1.0.28

- Update dependencies

## v1.0.27

- Update dependencies

## v1.0.26

- Update dependencies

## v1.0.25

- Update dependencies

## v1.0.24

- Updated dependencies

## v1.0.23

- Updated dependencies

## v1.0.22

- Updated dependencies
- Parameters are optional

## v1.0.21

- Updated dependencies
- Fix CVE-2025-48924

## v1.0.20

- Updated dependencies

## v1.0.20

- Update dependencies
- Remove unused OS dependencies in image

## v1.0.19

- Update dependencies

## v1.0.18

- Update dependencies

## v1.0.17

- Optional location selection (can be enabled via STEADYBIT_EXTENSION_ENABLE_LOCATION_SELECTION env var, requires platform => 2.1.27)
- Use uid instead of name for user statement in Dockerfile

## v1.0.16

- Set new `Technology` property in extension description
- Update dependencies (go 1.23)

## v1.0.15

- Update dependencies

## v1.0.14

- Update dependencies (go 1.22)
- Update to JMeter 5.6.3

## v1.0.13

- Update dependencies

## v1.0.12

- Update dependencies

## v1.0.11

- Update dependencies

## v1.0.10

- Update dependencies

## v1.0.9

- Update dependencies

## v1.0.8

- Update dependencies

## v1.0.7

- Update dependencies

## v1.0.6

- Added `pprof` endpoints for debugging purposes
- Update dependencies

## v1.0.4

- update dependencies
-
## v1.0.3

- migration to new unified steadybit actionIds and targetTypes

## v1.0.2

- update dependencies

## v1.0.1

 - zip log files and metrics if > 1 MB

## v1.0.0

 - Initial release
