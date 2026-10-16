# Tests

Run commands from the repository root. Set `FACTORIO` to the game executable if it
isn't installed at `/opt/factorio/bin/x64/factorio`. On macOS:

```sh
export FACTORIO=/Applications/factorio.app/Contents/MacOS/factorio
```

```sh
bash tests/run.sh save-create                   # Smoke test map creation
bash tests/run.sh suites                        # All suites and configurations
bash tests/run.sh suite views                   # One suite
bash tests/run.sh suite views no-wagons          # One configuration
bash tests/run.sh suite lib normal Clipboard    # Filter case names with a Lua pattern
bash tests/run.sh suite quality                 # Native quality rules with actual crafters
bash tests/run.sh suite space-age               # Vulcanus mining and Simplex numerical regression
```

Each directory in `tests/suites/` contains a `suite.lua` manifest and its test
modules. The manifest returns an ordered array of named configurations:

```lua
local wagons = require("suite.wagons")

return {
    {name="normal", cases={testWagonViews=wagons.case(true, true)}},
    {name="no-wagons", cases={testWagonViews=wagons.case(false, false)}}
}
```

Every configuration gets a fresh Factorio launch using the same clean save.
Cases within it share the game's prototypes and runtime state. A case can supply
`setup()` for data-stage prototype changes and must supply `check(context)` for
runtime assertions. Cases run in name order; runtime checks should restore state
they modify. A setup failure stops that configuration before its runtime checks.

The quality suite enables the quality mod and runs 650 benchmark ticks. Its
configuration checks at tick 600; optional `prepare(context)` methods create the
entities needed for these checks. Other suites retain their one-tick launches.
The space-age suite enables Space Age, quality and elevated rails. It imports a
Vulcanus plan with its acid/electricity/mining cycle, removes and restores tungsten
mining, and checks that truly unbounded problems are still rejected.
The native oracle uses a guaranteed single upgrade, so its assertions are
deterministic rather than estimates of rare random outputs.

For rendered quality screenshots, use `FP_TEST_GRAPHICS=1`. On macOS,
`FACTORIO_GUI_LAUNCH=1` opens the application through Launch Services and collects
its log after it exits. For example, set the existing executable path in `FACTORIO`,
then run:

```sh
FP_TEST_GRAPHICS=1 FACTORIO_GUI_LAUNCH=1 bash tests/run.sh suite quality
```

Screenshots are written to the isolated instance's `script-output/quality-ui`
directory. `bash tests/factorio.sh --instance` prints that instance directory.
The application exits automatically after the graphical benchmark. No personal
save or active mod directory is used.

Keep compatible cases in one configuration. Add configurations when tests need
different prototypes, such as missing wagons. Single-configuration suites use the
same structure. Configuration names use letters, digits, hyphens, and underscores.

The first configuration reports the manifest to the launcher while it runs, so
suite discovery needs neither a separate game launch nor a standalone Lua
interpreter. A failure still allows the remaining configurations and suites to run
once their manifest has loaded.

Output lists individual tests directly under each suite, followed by a suite total.
Suites with multiple configurations append the configuration name to each test to
distinguish repeated cases. Failures include tracebacks. A filter matching no cases
is a failure.

Temporary mod copies and successful logs are removed after each invocation. Failed
logs are retained in a temporary directory whose path is printed with the failure.
The shared `tests/factorio.sh` wrapper also maintains one game instance per worktree.

CI runs each suite as a job. When adding a suite, add its name to the matrix in
`.github/workflows/ci.yml`; additional configurations need no CI changes.

For real persistence checks, run `python3 tests/validation/persistence.py` with
`FACTORIO` pointing to the existing executable. This creates isolated local servers,
migrates actual saves from the official 2.1.19 sources, reloads quality plans, then
removes a test quality. It never downloads the game or loads personal saves.

`python3 -B tests/validation/performance.py` records native LuaProfiler measurements
for the official reference, ordinary plans on the branch, and quality plans.
It uses three fresh processes per mode, three warmups and five measured iterations
per size. The GUI timings measure element construction, not GPU rendering.

For the technology selector's real Space Age pack combination, run
`FP_TEST_SPACE_AGE=1 bash tests/run.sh suite quality normal Technology`.
This enables the native Space Age dependencies only in the isolated test instance.
The technology catalogue validator in `tests/validation/technology-catalog.py` can
compare a compatible local pYanodon modset or import a local science-cost cache.
