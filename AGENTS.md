# Xedge32 Agent Guide

Xedge32 embeds the Barracuda App Server (BAS) and Xedge on ESP32, ESP32-S3,
and ESP32-P4. Use the shared BAS skills for native and Lua code; this guide
adds repository setup, board selection, and firmware build instructions.

## Start here

Read [README.md](README.md) and [the BAS agent guide](https://github.com/RealTimeLogic/BAS/blob/main/AGENTS.md).
Before editing, run `git status --short`, `git branch --show-current`, and
`git rev-parse HEAD`. Inspect relevant submodule status too; the parent
repository can hide dirty submodule files. Preserve existing work and treat
submodules as read-only. Make shared changes in their standalone repositories
and update parent dependency pointers only to published, tested revisions.

| Work | Guidance |
| --- | --- |
| Native C/C++, startup, ownership, porting | [BAS/BWS native skill](https://github.com/RealTimeLogic/BAS/blob/main/skills/build-bas-bws-native-apps/SKILL.md) |
| Lua/LSP applications and runtime integration | [Xedge/Mako Lua skill](https://github.com/RealTimeLogic/BAS/blob/main/skills/build-xedge-mako-lua-apps/SKILL.md) |
| Lua/C/C++ bindings | [Lua binding skill](https://github.com/RealTimeLogic/BAS/blob/main/skills/build-bas-lua-bindings/SKILL.md) and its shared [binding guide](https://github.com/RealTimeLogic/BAS/blob/main/skills/build-xedge-mako-lua-apps/references/upstream/Lua-Binding-Skill.md) |
| GPIO and peripherals | [Hardware binding guide](https://github.com/RealTimeLogic/BAS/blob/main/skills/build-xedge-mako-lua-apps/references/hardware-bindings.md), together with the binding guide |

The links point to the BAS repository because GitHub file links cannot traverse
the `main/BAS` submodule. The hardware guide covers portable BAS Lua binding
concerns; keep that shared guidance in BAS and board-specific setup here.

For local work, read corresponding files under `main/BAS` when present. If the
pinned revision lacks a skill or reference, use the linked BAS repository or
a separate BAS checkout; do not copy files into the submodule. No global skill
installation is required. Verify APIs against the headers in the checkout
being built, since newer guidance may describe a different runtime version.
If an agent tool needs installed skills, copy the complete sibling skill
folders from one BAS revision to its skill directory, preserving references
and scripts.

## Design Additional Device Bindings

Xedge32 already supplies ESP32 peripheral bindings. Start with the
[ESP32 Lua API](https://realtimelogic.com/ba/ESP32/) and the selected chip's
supported features; a sensor may need only a Lua driver over an existing I2C
or SPI binding. Design new native bindings when the required hardware or
firmware service is not exposed by the existing APIs.

For device integration, ask early unless the task already defines the scope:

> Which device functions should Lua control or monitor beyond the existing
> ESP32 bindings? Which peripherals, connections, and native drivers are
> involved? I can help design and implement the additional Lua bindings.

Help define a small API with argument/return types, units, errors, callbacks,
blocking limits, resource ownership, and close/restart behavior before building
the device's Lua application. Reuse answers already provided. Continue
independent board setup while clarifying the interface; keep build-only or
documentation tasks within their scope.

Use the binding and hardware guides above. Put native additions in this
repository's `main/` sources and [component build](main/CMakeLists.txt).
Preserve the registration and network initialization order in
`xedgeOpenAUX()` in [main/main.c](main/main.c), including `installESP32Libs()`
before `netInit()`. Verify the new Lua calls and peripheral behavior on the
selected target. Do not add device code to `main/BAS` or `main/BAS-Resources`.

## Development Workflow and LSP-Claw

Help the user select a suitable prebuilt image or follow the source-build
steps below. Identify the actual board, firmware, console, and network
address, and complete [runtime verification](#verify-the-running-device).
Discuss the device binding design above before starting its application UI.

Recommend [LSP-Claw](https://github.com/RealTimeLogic/LSP-Claw) for Lua/LSP
development and help install and connect it, using the current
[instructions](https://github.com/RealTimeLogic/LSP-Claw/blob/main/Instructions.md):

1. Check for an existing installation and preserve its labs. Download
   [lsp-claw.zip](https://makoserver.net/download/packages/lsp-claw.zip).
2. Open the device's `/rtl/`, choose **App Upload** or **Firmware Update & App
   Upload**, upload the ZIP, and click **Save** with unpacking disabled. Use
   writable application storage; the package starts itself at `/lsp-claw/`.
3. Open `/lsp-claw/` on that same device and configure an MCP authentication
   token. Help add its `/lsp-claw/mcp.lsp` HTTP endpoint to the AI client's
   Model Context Protocol (MCP) settings with that token as a bearer token.
   The client must reach the actual device address and port. Use HTTPS for
   remote access; isolated HTTP lab use is a deliberate development choice.
   A GitHub token for examples is optional and separate from the MCP token.
   Keep tokens out of source files, logs, and handoff messages.
4. Reconnect the client, then call `getRuntimeInfo` and `listLabs`. Use
   `selectLab` for the intended lab when needed; ask the user if the choice
   is unclear. Before `createLab`, obtain a lab name if none was supplied.
   Check `getLabStatus`, run a small Lua/LSP example, inspect `readRuntimeTrace`,
   and open the lab URL returned by the tools. Help resolve setup failures
   rather than treating an uploaded ZIP or a configuration page as a working
   connection.

LSP-Claw manages Lua applications; adding native bindings still requires a
firmware rebuild and deployment. Verify calls to those bindings on the device.

## Set up the checkout

These Git commands work in Windows CMD or a Linux shell:

```text
git clone --recurse-submodules https://github.com/RealTimeLogic/Xedge32.git
cd Xedge32
git submodule update --init --recursive --remote
```

For an existing checkout, run the last command after updating Xedge32, with
local submodule changes preserved first. The supported setup uses `--remote`
to obtain the latest published dependency revisions, including BAS and
resource build fixes. Preserve this option in the README and setup commands.
Do not change the user workflow to pinned dependency revisions without an
explicit request. Record the actual revisions used when validating a build.

Use a Linux shell, including WSL1 on Windows, for the resource/build commands
below. Install Git, zip, curl, and ESP-IDF as described in the
[README](README.md#compiling-the-c-code-for-experts), then activate the SDK
environment in that shell. Check `idf.py --version` and `echo "$IDF_PATH"`.
[main/idf_component.yml](main/idf_component.yml) currently requires
ESP-IDF `>=6.1,<6.2`; preserve its component pins unless upgrading them is part
of the task. Do not hand-edit generated managed-component integrity files.

## Select the board profile

These are the supplied development defaults, not universal settings for every
board using the same chip. All profiles enable PSRAM. Check actual memory,
chip revision, console connection, and peripheral wiring before flashing.

| Target | Target defaults | Supplied profile |
| --- | --- | --- |
| `esp32` | [sdkconfig.defaults.esp32](sdkconfig.defaults.esp32) | 4 MB flash, PSRAM, UART console; Ethernet disabled |
| `esp32s3` | [sdkconfig.defaults.esp32s3](sdkconfig.defaults.esp32s3) | 8 MB flash, octal PSRAM, native USB Serial/JTAG console; SPI W5500 support |
| `esp32p4` | [sdkconfig.defaults.esp32p4](sdkconfig.defaults.esp32p4) | 16 MB flash, PSRAM, pre-v3 chip profile, native USB Serial/JTAG console; Function EV Board Ethernet/ESP-Hosted and OV5647 camera profile |

The common defaults are in [sdkconfig.defaults](sdkconfig.defaults).
The root [CMakeLists.txt](CMakeLists.txt) also selects
[sdkconfig.defaults.camera](sdkconfig.defaults.camera) for ESP32/S3 when
`IDF_TARGET` is set. Keep that environment variable set as shown below.
Defaults seed new configurations; changing a defaults file does not replace
values already saved in an existing `sdkconfig`.

P4 has no integrated Wi-Fi radio. Its ESP-Hosted profile needs a compatible
ESP32-C6 companion and firmware; Ethernet does not establish that Wi-Fi works.
The IP101 example and wiring caveats are in
[GettingStarted.rst](doc/source/GettingStarted.rst). Check console selection
in `menuconfig`: a USB-to-UART adapter cannot provide input to a native USB
Serial/JTAG console. ROM output on UART followed by silence can be a console
switch, not a failed boot.

## Generate resources and build

Resources are generated automatically by `idf.py build` in its build directory.
`CONFIG_XEDGE_PSA` (S3/P4 only, default disabled) and `CONFIG_OPCUA_ENABLED`
select both native definitions and matching Lua resources. Enabled OPC UA
always selects the minimal profile (`BA_ENABLE_LUA_OPCUA=3`); keep the native
model and the resource helper's profile mask aligned. The native build
requires `BA_ENABLE_EMBEDDED_CA=1`; the ZIP omits `cacert.shark`.

Keep [PsaConfig.h](main/PsaConfig.h) force-included before BAS configuration
headers only in PSA builds. It selects `SHARKSSL_ENABLE_PQC=0` when the
provider lacks the required ML-KEM interface, as in ESP-IDF 6.1. Preserve this
check when updating BAS and keep native crypto builds independent.

An explicit `ZIP_FILE_NAME` override must be generated by the resource helper
with matching options; its compile-time checks reject a mismatched backend
or native OPC UA profile.

Use a separate build directory and configuration for each target. In Bash:

```bash
# Choose esp32, esp32s3, or esp32p4. Keep these paths for later actions.
target=esp32s3
export IDF_TARGET="$target"
build_dir="$PWD/build/$target"
config_file="$build_dir/sdkconfig"

# Optional board-specific configuration before building:
idf.py -B "$build_dir" -D SDKCONFIG="$config_file" menuconfig
idf.py -B "$build_dir" -D SDKCONFIG="$config_file" build
idf.py -B "$build_dir" -D SDKCONFIG="$config_file" size
```

Outputs include `xedge.bin`, `xedge.elf`, bootloader, and partition-table files
under the selected build directory. Do not reuse another target's build or
configuration. To validate changed defaults, use a fresh build/configuration
pair rather than deleting someone's configured build.

For the final three-target compile, after generating resources, run serially
because managed components and the dependency lock are shared by the checkout:

```bash
# Existing per-target configurations are retained; these are incremental builds.
for target in esp32 esp32s3 esp32p4; do
    IDF_TARGET="$target" idf.py -B "$PWD/build/$target" \
        -D SDKCONFIG="$PWD/build/$target/sdkconfig" build size || break
done
```

## Flash and validate

Use the same target, build directory, and configuration as the intended image.
Confirm the connected board and serial port. In WSL1, Windows COMn typically
maps to `/dev/ttySn`; Linux device names depend on the serial interface.
Close other monitors before flashing.

For an application update with a compatible existing partition layout, using
the variables from the single-target example above:

```bash
# Replace PORT with the actual board port. Preserve existing partitions/settings.
idf.py -B "$build_dir" -D SDKCONFIG="$config_file" -p PORT -b 230400 app-flash
idf.py -B "$build_dir" -D SDKCONFIG="$config_file" -p PORT monitor
```

A first installation or partition-layout change needs the matching bootloader,
partition table, and data images. Review the generated flash arguments before
using full `flash`: configuration NVS, separate PSA key NVS and storage images
are generated but excluded from ordinary flashing. Explicit factory provisioning
uses `nvs-flash storage-flash` and, on S3/P4, `psa-flash`; it replaces those
partitions. The first upgrade from shared-NVS PSA firmware needs the new
partition table and key reprovisioning; no migration is provided. Do not reuse flash
offsets from another target. See [GettingStarted.rst](doc/source/GettingStarted.rst)
and [the partition guide](partitions/README.md).

Keep changes minimal and preserve compact argument parsing and single-character
switches. Follow BAS formatting, Lua ownership, and dispatcher-mutex rules.
Check [PatchRmt.cmake](main/PatchRmt.cmake) and
[PatchMdns.cmake](main/PatchMdns.cmake) and
[PatchPsaNvs.cmake](main/PatchPsaNvs.cmake) when upgrading dependencies; their
source-fragment checks can intentionally stop configuration for review.

After shared native changes, compile all three targets before declaring the
work complete, unless the user specifies a narrower stage. Report image sizes
and distinguish compilation, flashing, console, network, peripheral, and
charger-only tests. Internal loopback does not prove external hardware timing.
Documentation-only changes need link/content checks, not firmware builds.

## Verify the Running Device

After an authorized installation or update, inspect the current console log
for startup errors, resets, storage, and the selected network interface. Use
the reported address to open `/rtl/`. Save and run a small Lua/LSP application,
check its expected output and runtime trace, then stop/start it. Verify that
the saved application persists across an authorized device restart.

Check time and the actual TLS trust result when the application uses HTTPS.
For device work, test a harmless read or an explicitly requested output change
through the relevant Lua binding, including one error path. Report the board,
firmware/build configuration, observed IDE and lab URLs, and the checks that
actually ran. Leave the device usable and preserve its existing applications,
settings, and keys. If hardware or access is unavailable, identify that gap;
a build or browser page alone is not a hardware-runtime pass.
