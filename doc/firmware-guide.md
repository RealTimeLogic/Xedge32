# Xedge32 firmware guide

Use this guide when building firmware, selecting a cryptographic backend,
or preparing a device for deployment. To start with prebuilt firmware and Lua
application development, return to the [Xedge32 overview](../README.md#getting-started).

- [Build and flash](#compiling-the-c-code-for-experts)
- [Feature configuration](#configuring-xedge32)
- [Certificates and local HTTPS](#automatic-certificate-management)
- [softTPM, PSA and key retention](#tpm)
- [Performance measurements](#https-performance)
- [Connection capacity](#http-connection-and-socket-capacity)
- [Manufacturing images](#embedding-lua-apps-and-configuring-nvs)

## Compiling the C Code (for experts)

Use a Linux shell to build the firmware. On Windows, you can use the
[Windows Subsystem for Linux](https://learn.microsoft.com/en-us/windows/wsl/about);
WSL1 is often more convenient when access to a Windows serial port is needed.
Install Git, zip, curl, and [ESP-IDF 6.1](https://docs.espressif.com/projects/esp-idf/en/v6.1/esp32/get-started/index.html),
then activate the ESP-IDF environment in your shell. This checkout requires
ESP-IDF version 6.1 or later, but earlier than 6.2.

On Debian or Ubuntu, install the additional tools with:

```bash
sudo apt -y update
sudo apt -y install git zip curl
```

### Clone the repository

```bash
git clone https://github.com/RealTimeLogic/xedge32.git xedge
cd xedge
# Install the latest published BAS and resource dependencies.
git submodule update --init --recursive --remote
```

For an existing checkout, pull the Xedge32 update and rerun the submodule
command above before building. If you already have a build directory, run
`idf.py reconfigure` to refresh its resource dependencies (include `-B` if
using a separate build directory).

The build embeds CA certificates and generates the matching Lua and web
resources automatically.

### Select a target and build

From the repository root, set `IDF_TARGET` to your board and select the same
target with `idf.py set-target`. Keep `IDF_TARGET` set in the shell while
configuring and building so Xedge32 loads the matching defaults. This example
selects ESP32-S3:

```bash
export IDF_TARGET=esp32s3
idf.py set-target esp32s3

# For another board, change both lines above to esp32 or esp32p4.
# idf.py set-target esp32
# idf.py set-target esp32p4

# Configure features and board-specific settings, then build.
idf.py menuconfig
idf.py build
```

The supplied defaults are development profiles, so check the board's flash,
PSRAM, console, and peripheral configuration before flashing. ESP32-P4 does
not have integrated Wi-Fi; the supplied ESP-Hosted profile requires a compatible
companion device and firmware. See the [getting started guide](https://realtimelogic.com/ba/ESP32/source/GettingStarted.html)
for board and connection details. Existing `sdkconfig` files retain their saved
values when defaults change.

#### IPv6 and large UDP packets

IPv6 follows `CONFIG_LWIP_IPV6` in `idf.py menuconfig`. The supplied defaults
enable IPv6, address autoconfiguration (SLAAC), and IPv6 reassembly. Existing
`sdkconfig` files keep their saved settings.

**Warning:** with IPv6 reassembly enabled, the tested ESP-IDF 6.1 stack on
ESP32-S3 asserted in `ip6_reass` and rebooted when receiving a fragmented IPv6
UDP payload of **65,488 bytes**; 65,487 bytes passed. The failure occurs in
lwIP before BAS receives the packet. Xedge32 uses the SDK's unmodified IPv6
reassembler and permits builds with reassembly enabled. It does not apply an
automatic lwIP patch; the native-stack issue remains until fixed in the SDK.

#### Optional: Separate builds for each target

To keep configurations and build outputs for multiple targets, use a separate
directory for each target. The following example uses ESP32-S3:

```bash
target=esp32s3
export IDF_TARGET="$target"
build_dir="$PWD/build/$target"
config_file="$build_dir/sdkconfig"

# Configure and build using the selected target's own paths.
idf.py -B "$build_dir" -D SDKCONFIG="$config_file" menuconfig
idf.py -B "$build_dir" -D SDKCONFIG="$config_file" build
```

### Embedded resources

`idf.py build` automatically generates the embedded Lua and web resources.
[Resources.cmake](../main/Resources.cmake) calls
[build_resources.py](../Build-Resources/build_resources.py) to select the PSA or
softTPM Lua implementation, optional OPC UA resources, and firmware-update
support for the target. The helper checks the archive contents and adds
compile-time checks for mismatched PSA and OPC UA settings. Enabled OPC UA
uses the minimal native model and Lua profile (`BA_ENABLE_LUA_OPCUA=3`).
The helper verifies the exact Lua file set against the dependency's minimal
profile mask; disabling OPC UA removes both the native model and Lua files.

The generated `XedgeZip.zip` and `XedgeZip.c` are stored under
`esp-idf/main/resources/` in the selected build directory. Each build has its
own resources instead of sharing one generated C file inside the BAS source
tree. This prevents a resource build for one configuration from overwriting
another's. Existing resource inputs and configuration changes trigger rebuilding.

No separate resource-generation step is required before building. To generate
only resources, call the `xedge-resources` build target directly:

```bash
# Generate only resources using the default build directory and configuration.
idf.py xedge-resources

# For the separate build/configuration paths shown above:
idf.py -B "$build_dir" -D SDKCONFIG="$config_file" xedge-resources
```

### Flash the firmware

Replace `PORT` with the board's serial port. For an application update on a
device with a compatible partition layout:

```bash
# Flash the application and open its serial console.
idf.py -p PORT -b 230400 app-flash
idf.py -p PORT monitor
```

For a separate build directory, add `-B "$build_dir" -D SDKCONFIG="$config_file"`
to both commands so they use the intended firmware and configuration.

A first installation or a partition-layout change also needs the matching
bootloader and partition table. Review the [getting started guide](https://realtimelogic.com/ba/ESP32/source/GettingStarted.html)
and [partition guide](../partitions/README.md) before flashing. Factory provisioning
can replace configuration, application files, and PSA keys.

## Configuring Xedge32

Use `idf.py menuconfig` to select Xedge32 features and board settings. If you
use separate builds, include the `-B` and `SDKCONFIG` options shown above. Among
the available options:

- **Multicast DNS (mDNS):** Keep `CONFIG_mDNS_ENABLED` enabled for
  [SharkCA's local HTTPS names](#sharkca-and-mdns). It also provides the
  default `xedge32.local` name for development access.
- **[OPC UA](https://realtimelogic.com/products/opc-ua/):** Enable the
  industrial communication feature in menuconfig. The build includes matching
  Lua resources automatically.
- **Camera:** Configure the camera support and hardware to match your board.
- **TPM backend:** Keep the default softTPM, or select PSA Crypto on ESP32-S3
  and ESP32-P4. Read [TPM](#tpm) before changing an existing device's backend.

## Automatic Certificate Management

Start with the [introduction to automatic certificate management](https://realtimelogic.com/services/SharkTrust/) for the public and private trust options. Then follow the [Xedge certificate manual](https://realtimelogic.com/ba/doc/en/Xedge.html#cert) to configure SharkTrustX or SharkCA. The manual covers enrollment, renewal, portal credentials, and browser trust.

For IDE users and access control, follow the [Xedge authentication and configuration guide](https://realtimelogic.com/ba/doc/en/Xedge.html#conf).

### SharkCA and mDNS

Xedge's multicast DNS (mDNS) support is primarily for **SharkCA's local HTTPS names**. SharkCA issues the certificate; mDNS lets a browser find the device by its assigned `.local` name. Xedge manages that registration automatically. Connecting computers must also trust the zone's device CA root; resolving a name alone does not establish HTTPS trust.

Use the [SharkCA user manual](https://github.com/RealTimeLogic/SharkCA/blob/main/doc/user-manual.md) for portal and trust setup. Application-managed names are an optional use of the [mDNS Lua API](https://realtimelogic.com/ba/doc/en/lua/auxlua.html#mdns).

On ESP32, `CONFIG_mDNS_ENABLED` enables the native responder and the `ba.createmdns` API used by SharkCA. The development name `xedge32.local` can coexist with the certificate's name. See the [ESP32 hostname controls](https://realtimelogic.com/ba/ESP32/source/misc.html#esp32-execute-label) to change or disable that extra default name while retaining SharkCA's registration. Use the certificate's assigned hostname for trusted HTTPS.

## TPM

Xedge32 provides the Lua [Trusted Platform Module (TPM) API, `ba.tpm`](https://realtimelogic.com/ba/doc/en/lua/auxlua.html#TPM)
for named keys, signing, certificates, and encryption-key derivation. Applications
use key names instead of handling private-key files. Two backends implement
this API:

| Backend | Targets | Cryptographic implementation |
| --- | --- | --- |
| **softTPM (default)** | ESP32, ESP32-S3, ESP32-P4 | BAS softTPM and native SharkSSL cryptography |
| **PSA Crypto (optional)** | ESP32-S3, ESP32-P4 | ESP-IDF's provider of the Platform Security Architecture (PSA) Crypto API |

SharkSSL remains the TLS implementation in both modes. PSA changes its crypto
provider and the TPM key store; it does not replace SharkSSL with an mbedTLS
TLS server. Neither backend requires a separate TPM chip.

**Our recommendation: softTPM with native SharkSSL.** We believe softTPM is the
more secure choice for Xedge32 products on ESP32 chips than the flash-backed PSA
configuration supplied here. It derives named private keys when needed instead
of storing them as persistent private keys in flash. With a protected product
secret and device-specific input in eFuse, copying application storage alone
is not enough to reproduce a device's identity.

That protection depends on the product secret, firmware integrity, and correct
provisioning. softTPM runs in software, and its eFuse input is software-readable.
Our comparison is with the ESP32 PSA configuration used by Xedge32; a PSA
provider with hardware-isolated keys has a different security boundary.

**Faster HTTPS connections with SharkSSL.** Native SharkSSL delivered more than
twice the fresh HTTPS request rate of PSA on ESP32-S3 and more than five times
on the tested ESP32-P4 profile. That gives device web interfaces and clients
less time to wait when opening secure connections. See the
[HTTPS performance comparison](#https-performance) for measurements and settings.

**PSA support for API experimentation.** The optional backend makes ESP32-S3 and
ESP32-P4 useful platforms for exploring the standard PSA Crypto API, evaluating
provider integration, and testing BAS and SharkSSL with that interface. Choose
it when your project needs to work with PSA. Enabling the API does not by itself
provide hardware-isolated keys or PSA certification.

### softTPM

The [softTPM](https://realtimelogic.com/ba/doc/en/SoftTPM.html) derives named keys
from product-wide secret material and device-specific input. **For deployed
devices, eFuse is the preferred location for the device-specific input:** it
remains on the chip when application storage is erased or replaced and cannot
be lost by deleting a file.

Xedge32 defaults to storing this input in `softpmkey.bin` in application
storage because programming eFuse is permanent. The file-based default lets
you evaluate and develop with softTPM without making an irreversible change
to the chip. Preserve this file when retaining identities and data derived
from it.

**Before production, replace the example product secret.** The checkout includes
example key material in [EncryptionKey.h](https://github.com/RealTimeLogic/BAS/blob/main/examples/xedge/src/EncryptionKey.h).
Use a unique, confidential secret for each product or deployment and protect
it as part of the firmware design. The [BAS build guide](https://github.com/RealTimeLogic/BAS/blob/main/doc/compiling.md#xedge-rtos)
describes selecting a generated header with `XEDGE_SOFTTPM_KEY_HEADER`.
Changing the product secret on an existing device changes derived keys, so plan
the migration of its identities and encrypted data first.

To use eFuse for the device-specific input:

1. Confirm that the eFuse field used in [main/main.c](../main/main.c) is available
   for this purpose on your target.
2. Run `idf.py menuconfig`, including your build and configuration paths if
   you use a separate build. Keep **Xedge config > Use PSA Crypto for Xedge**
   disabled; this setting applies to softTPM.
3. Enable **Xedge config > softTPM > Use eFuse**. This sets the Boolean option
   `CONFIG_softTPM_EFUSE_ENABLED=y` (default: disabled).
4. Save, rebuild, and flash the firmware. At startup, Xedge32 generates and
   permanently writes a random value if the field is empty; subsequent starts
   reuse the stored value.

Enabling this option does not copy `softpmkey.bin` into eFuse. On an existing
device, plan migration of identities and encrypted data before changing the
input. Software still reads the eFuse value; this is not hardware-isolated
key storage.

### PSA Crypto

Run `idf.py menuconfig`, including your build and configuration paths if you
use a separate build, and enable **Xedge config > Use PSA Crypto for Xedge**.
The Boolean option `CONFIG_XEDGE_PSA` defaults to disabled. Build normally;
the build selects matching C definitions and Lua TPM resources automatically.
Use `ba.tpm` for private-key operations. PEM-based private-key Lua APIs are
unavailable in this mode.

PSA builds automatically create a persistent device root in the separate
`psa` Non-Volatile Storage (NVS) partition. Xedge32 derives both `globalkey`
and `uniquekey` from that root, making encrypted configuration device-specific.
Unlike softTPM's product-wide `globalkey`, it is not shared across devices.
Losing the root makes data encrypted with its derived keys unreadable; creating
a new root does not recover that data.

The ESP-IDF provider stores persistent keys in NVS and can use supported
on-chip crypto accelerators. Acceleration does not imply key isolation:
hardware-protected keys require a suitable provider, key location, and chip
revision. Enabling this option alone does not supply that protection.
Protect production devices with appropriate ESP32 security features, including
secure boot and storage encryption. **Enabling NVS encryption for the default
`nvs` partition does not automatically encrypt the separate `psa` partition.**
Xedge32 initializes `psa` without NVS encryption. Encrypting it requires
additional firmware integration, key provisioning, and validation;
see [ESP-IDF's custom NVS encryption guidance](https://docs.espressif.com/projects/esp-idf/en/v6.1/esp32s3/api-reference/storage/nvs_encryption.html#encrypted-read-write).

### Random-generator startup

Native builds initialize the heap first, enable the ESP-IDF bootloader entropy
source for a short interval, fill a 48-byte buffer, and disable that source
before network, ADC or other peripheral use. Startup checks
`sharkssl_entropyEx` and aborts on failure. The allocator's lifetime cookie
does not depend on the cryptographic generator. PSA builds keep provider-owned
initialization and do not inject native seed data.

The BAS Lua bootstrap preserves earlier entropy contributions. Shared Xedge
resources can later add public Internet data, after the ACME clock check
`(os.time()+86400) > xedge.compileTime` or an SNTP event. This is supplemental
input; it does not replace hardware entropy or protect keys generated earlier.
`ba.rndseed` accepts actual numbers through its compatibility adapter and
32..65535-byte strings unchanged. PSA returns `nil,error` for this function.

### HTTPS performance

Native SharkSSL gives Xedge32 a clear advantage when clients open fresh HTTPS
connections. In earlier ESP-IDF 6.1 capacity tests, it served **over twice as many requests
per second on ESP32-S3** and **over five times as many on ESP32-P4** as the PSA
configurations below:

| Target | Native SharkSSL / softTPM | ESP-IDF PSA crypto | Native request-rate advantage |
| --- | ---: | ---: | ---: |
| ESP32-S3 | 6.12 requests/s | 2.87 requests/s | 2.1x |
| ESP32-P4 | 12.86 requests/s | 2.39 requests/s | 5.4x |

Each backend completed 48 of 48 requests at 16 concurrent clients with a
30-second socket timeout. Every request opened a full TLS 1.3 connection,
using a TPM-backed P-384 server certificate and AES-256-GCM, without session
resumption. These measurements cover connection setup and short HTTPS requests.
Signing and sustained encrypted transfers have different performance profiles;
PSA can be faster for those operations.

The S3 test used a 240 MHz ESP32-S3 with 8 MiB PSRAM and Wi-Fi. Its PSA provider
used `-O2` and fixed-point optimization. The P4 test used a 360 MHz revision 1.3
chip with 32 MiB PSRAM and IP101 Ethernet; its PSA provider used size optimization,
no fixed-point precomputation, and software ECDSA. The P4 result applies to that
profile, not to newer chip revisions with hardware-accelerated ECDSA.

These November 2026 provider comparisons use SharkSSL for TLS in both builds.
The PSA build delegates cryptography to ESP-IDF's TF-PSA-Crypto provider,
distributed with Mbed TLS; see [Espressif's crypto architecture](https://docs.espressif.com/projects/esp-idf/en/v6.1/esp32/migration-guides/release-6.x/6.0/security.html#mbed-tls-v4-0-migration).
The table measures the crypto-provider choice inside Xedge32, rather than a
standalone Mbed TLS HTTPS server. The P4 results above predate the acceleration
update below.

#### P4 assembly and hardware acceleration

**6.4x faster X25519 TLS handshakes and 2.4x faster HTTPS downloads than
performance-tuned ESP-IDF PSA on the same P4.** Native SharkSSL combines
RISC-V/PIE assembly, P4 peripherals, and PSRAM-compatible AES-GCM buffering.
Both builds use the SharkSSL TLS stack; this measures the crypto-provider
choice, including ESP-IDF's hardware-enabled PSA implementation.

| Workload | ESP-IDF PSA crypto | Native SharkSSL acceleration | Native speedup |
| --- | ---: | ---: | ---: |
| TLS 1.3 handshake, X25519 / AES-128-GCM | 177.86 ms | 27.78 ms | 6.40x |
| TLS 1.3 handshake, P-256 / AES-256-GCM | 32.51 ms | 26.31 ms | 1.24x |
| P-384 signature | 60.20 ms | 27.70 ms | 2.17x |
| AES-256-GCM encrypt, 16 KiB | 3.72 MiB/s | 12.99 MiB/s | 3.49x |
| AES-256-GCM decrypt, 16 KiB | 3.62 MiB/s | 13.33 MiB/s | 3.68x |
| HTTPS AES-256-GCM download | 2.85 MiB/s | 6.73 MiB/s | 2.36x |
| HTTPS AES-256-GCM upload | 2.27 MiB/s | 4.44 MiB/s | 1.96x |

PSA remains faster in some operations: SHA-256 reached **47.62 MiB/s** versus
**37.04 MiB/s** native, and P-256 verification took **21.30 ms** versus
**24.40 ms**. Choose the backend for your workload and key-management needs.

Measured November 25, 2026, on a 360 MHz P4 revision 1.3 with 32 MiB PSRAM,
IP101 Ethernet and ESP-IDF 6.1. Both builds used `-O2` and a 16 KiB TCP send
buffer; PSA also used fixed-point optimization. Its ECDSA peripheral is
unsupported on this chip revision, so that path falls back to software.
These are medians for classical TLS 1.3 with a P-256 certificate, no session
resumption, and 2 MiB transfers. Post-quantum TLS was disabled in both test
builds because this ESP-IDF provider lacks ML-KEM. These are tuned profiles,
not untouched ESP-IDF defaults or an isolated assembly-only comparison.

See the [matched P4 comparison](../tests/ESP32-P4-PSA-vs-Native-2026-11-25.md)
for all results and validation, and the [earlier acceleration experiments](../tests/ESP32-P4-Crypto-Acceleration-2026-11-24.md)
for the separate assembly/peripheral gains. To enable the native backends,
see [native P4 crypto acceleration](#native-crypto-acceleration-on-esp32-p4).

#### Tuning the PSA provider on ESP32-S3

Xedge32's S3 defaults select these provider options for faster elliptic-curve
operations:

| Boolean option | Setting |
| --- | --- |
| `CONFIG_MBEDTLS_COMPILER_OPTIMIZATION_PERF` | Enable **Optimize for performance (-O2)** |
| `CONFIG_MBEDTLS_ECP_FIXED_POINT_OPTIM` | Enable **fixed-point multiplication optimisations** |

For an existing S3 configuration, use menuconfig search (`/`) to check both
options; saved `sdkconfig` values take precedence over defaults. These settings
affect the ESP-IDF crypto provider. PSA remains optional and disabled by default.
Measure your application's connection latency, transfer rate, and memory use
when choosing a backend or tuning its provider.

### Retaining keys and changing backends

The Lua API is shared, but the keys and encrypted data are not interchangeable.
Before switching from softTPM to PSA, switching back, or changing a PSA
derivation profile, recover the data while its existing keys are still
available and plan its migration, or deliberately reset it. Certificates need
matching keys or re-enrollment. There is no automatic migration or fallback.

### Native crypto acceleration on ESP32-S3

Native ESP32-S3 builds select SharkSSL's Xtensa assembly for BigInt, P-256,
P-384, X25519, Keccak, ML-KEM polynomial multiplication and ML-DSA transforms.
The linker drops the ML-DSA transforms when the firmware has no ML-DSA caller.
The source files are in `main/BAS/src/crypto/ESP32S3_GCC`. Missing backend
files stop the build; update the BAS submodule to its latest published revision.
To build without these kernels, run
`idf.py -D XEDGE_S3_ASM=OFF build`.
Use `-D XEDGE_S3_ASM=ON` to re-enable them. S3 builds with `CONFIG_XEDGE_PSA`
use the ESP-IDF crypto provider.

`XEDGE_S3_HW_CRYPTO` also defaults to `ON`. It selects the native hardware
adapters for AES block/CBC/GCM and SHA-1/256/384/512. Set it to `OFF` for
software AES and SHA while retaining the assembly selected above. The AES
adapters retain their software fallbacks for unsupported keys, buffer layouts
and message sizes. These switches do not affect PSA builds.

### Native crypto acceleration on ESP32-P4

P4 builds with PSA disabled use SharkSSL's RISC-V/PIE assembly and P4
peripherals for public-key operations, SHA-1/256/384/512, and AES block/CBC/GCM.
Keccak and ML-KEM also use the RISC-V/PIE assembly selected by `XEDGE_P4_ASM`. P-384
retains its C field implementation. AES-GCM stages PSRAM buffers in bounded
internal DMA memory and retains the software fallback for unsupported sizes
or staging-allocation failure. PSA builds use ESP-IDF's provider instead.

The CMake switches `XEDGE_P4_ASM`, `XEDGE_P4_HW_CRYPTO` (AES block/CBC, SHA and P-256), and
`XEDGE_P4_HW_GCM` are Boolean options, each defaulting to `ON` for native P4.
For example, `idf.py -D XEDGE_P4_HW_GCM=OFF build` selects software AES-GCM
while retaining the other acceleration. These switches do not change S3,
classic ESP32, or PSA builds.

Native P4 also enables `XEDGE_P4_MLDSA` by default, using SharkSSL's ML-DSA
PIE assembly (requires BAS packaged from SharkSSL r6965 or later). Set it to
`OFF` to disable this backend; native C ML-DSA can still be enabled separately
with `SHARKSSL_USE_MLDSA=1`. Keccak remains independently selectable.
ESP-IDF supplies the `xespv2p1` architecture for C and preprocessed assembly
on pre-v3 P4 and handles PIE enablement and task-state preservation; no custom
startup hook is needed.

This adds the crypto backend, not ML-DSA certificates or TLS signing. Those
remain separately configured; the linker removes unused ML-DSA code when no
enabled feature calls it.

Post-quantum cryptography (PQC) is disabled in S3/P4 PSA builds
(`SHARKSSL_ENABLE_PQC=0`) due to limitations in Espressif's ESP-IDF 6.1 PSA
provider, which lacks the ML-KEM interface required by SharkSSL. The build
includes [PsaConfig.h](../main/PsaConfig.h) before BAS configuration headers
to select this setting automatically. Keep this provider check when updating
BAS. Native builds retain their configured PQC support.

Hardware AES-GCM requires the cleanup correction in
[PatchP4Gcm.cmake](../main/PatchP4Gcm.cmake). For the known affected ESP-IDF 6.1
driver, the build patches a private copy and leaves the installed SDK intact.
It also accepts the known corrected driver. If an SDK update changes that
source, configuration stops for review; check whether the upstream fix makes
the workaround unnecessary before adapting it.

### PSA key storage and configuration recovery

ESP32-S3 and ESP32-P4 keep PSA keys in a separate `psa` NVS partition. Ordinary
flashing and application OTA preserve data partitions, but factory images and
explicit partition-flash commands can erase settings, files, or keys. Preserve
the `psa` partition when retaining device identities and encrypted data. Check
the partition guide before changing the storage layout or reprovisioning keys.

See [PSA key storage and recovery](../partitions/README.md#psa-key-storage-s3p4)
for the partition layout, recovery behavior, and provisioning details.

## HTTP connection and socket capacity

ESP32-S3 and ESP32-P4 provide capacity for browser requests alongside
background services. The defaults are the same with softTPM or PSA:

| Target | HTTP connection slots | lwIP sockets | TCP accept queue |
| --- | ---: | ---: | ---: |
| ESP32-S3 | **16** | **32** | **16** |
| ESP32-P4 | **16** | **32** | **16** |
| Classic ESP32 | 8 | 16 | 6 |

These are three different budgets. The HTTP pool holds incoming HTTP/HTTPS
connections, including pending requests and idle keep-alive connections. The
lwIP socket budget also serves listeners, WebSockets, UDP and outgoing clients.
The accept queue holds established TCP connections waiting for the application
to accept them, separately for each listener. A browser can use several
connections; none of these numbers is a browser-user limit.

**PSA does not impose a separate 16-socket limit.** The S3/P4 defaults come from
[sdkconfig.defaults.esp32s3](../sdkconfig.defaults.esp32s3) and
[sdkconfig.defaults.esp32p4](../sdkconfig.defaults.esp32p4). For an existing S3/P4
configuration, use menuconfig search (`/`) to set the integer options
`LWIP_MAX_SOCKETS` to `32` and `LWIP_TCP_ACCEPTMBOX_SIZE` to `16`, then rebuild.
Saved `sdkconfig` values take precedence over defaults. Both S3 release console
variants and the P4 release use these settings with either crypto backend.

The HTTP connection pool is configured separately from lwIP's socket budget.
Increasing the socket count alone does not enlarge the HTTP pool. When the pool
is full, BAS may reclaim a pooled connection or reject a new one.

Both S3 and P4 completed the [HTTPS benchmark](#https-performance) at 16
concurrent clients with both backends. At 32 clients, both backends completed
16 of 48 requests with the same 30-second socket timeout and remained responsive
after the burst. Treat these as workload measurements, not browser-user limits.
Reuse HTTPS connections where possible, and size your application for its peak
RAM use, long-lived connections, and acceptable response time.

## Embedding Lua Apps and configuring NVS

For manufacturing, you can prepare filesystem and NVS images containing Lua
applications, Xedge configuration, certificates, and network settings. See the
[partition guide](../partitions/README.md) for image generation and provisioning.

