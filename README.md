# Xedge32

**Build connected ESP32 products in Lua, right from your browser.** Xedge32
combines a web application server, networking, security services, and hardware
APIs on ESP32, ESP32-S3, and ESP32-P4. Use it for device dashboards, sensor
gateways, protocol bridges, and [edge controllers](https://realtimelogic.com/products/edge-controller/).

[Install firmware](https://realtimelogic.com/downloads/bas/ESP32/) |
[Build your first app](https://realtimelogic.com/articles/Your-First-Xedge32-Project) |
[Explore the hardware APIs](https://realtimelogic.com/ba/ESP32/)

## Why Xedge32?

- **Shorten the edit-test cycle.** Edit and run Lua applications on the device
  without rebuilding and reflashing firmware for every application change.
- **Give your product a browser interface.** Build dashboards, configuration
  pages, and live updates with HTTP/HTTPS, Lua Server Pages, and WebSockets.
- **Connect hardware to services.** Use Lua for GPIO, I2C, UART, PWM, and ADC,
  and exchange data through MQTT, SMQ, or optional OPC UA support.
- **Start with integrated security services.** Use authentication, encrypted
  configuration, named keys, and automatic certificate management in the
  same application environment.
- **Keep control of the firmware.** Write application behavior in Lua and
  extend C code for custom drivers and performance-critical functionality.

Xedge32 brings the [Barracuda App Server (BAS)](https://github.com/RealTimeLogic/BAS)
and [Xedge](https://realtimelogic.com/products/xedge/) to ESP32 hardware. You get
a working reference platform for evaluating the runtime and building your
own product integration.

![Xedge browser IDE](https://realtimelogic.com/images/xedge/v1/Xedge.png)

*Edit and run Lua applications on the device from your browser.*

## Getting Started

1. [Install the prebuilt firmware](https://realtimelogic.com/downloads/bas/ESP32/)
   on a supported board. The download page includes a browser installer.
2. Follow [Your First Xedge32 Project](https://realtimelogic.com/articles/Your-First-Xedge32-Project)
   to create and run a Lua application.
3. Explore the [tutorials](https://realtimelogic.com/xedge32-tutorials/),
   [hardware APIs](https://realtimelogic.com/ba/ESP32/), and
   [Xedge manual](https://realtimelogic.com/ba/doc/en/Xedge.html).

You do not need to compile the firmware to start developing. The
[getting started guide](https://realtimelogic.com/ba/ESP32/source/GettingStarted.html)
covers board setup, Wi-Fi, Ethernet, and firmware updates. ESP32-P4 has no
integrated Wi-Fi radio; use supported Ethernet hardware or a compatible
wireless companion.

**Working with an AI agent?** Use [LSP-Claw](https://github.com/RealTimeLogic/LSP-Claw)
to develop and test Lua applications against the running device. For firmware
builds and flashing, give your coding agent [AGENTS.md](AGENTS.md).

## HTTPS performance

**Faster secure connections and encrypted transfers.** Native SharkSSL combines
processor-specific assembly and hardware acceleration. On ESP32-P4, it delivered
**6.4x faster X25519 TLS handshakes** and **2.4x the HTTPS download throughput**
of ESP-IDF's performance-tuned Platform Security Architecture (PSA) Crypto
provider:

| ESP32-P4 workload | ESP-IDF PSA | Native SharkSSL | Native speedup |
| --- | ---: | ---: | ---: |
| TLS 1.3 handshake, X25519 / AES-128-GCM | 177.86 ms | 27.78 ms | **6.4x** |
| HTTPS download, AES-256-GCM | 2.85 MiB/s | 6.73 MiB/s | **2.4x** |
| AES-256-GCM decrypt, 16 KiB | 3.62 MiB/s | 13.33 MiB/s | **3.7x** |

These median results use the same 360 MHz P4 revision 1.3 board with 32 MiB
PSRAM, Ethernet, and ESP-IDF 6.1. Both builds use `-O2` and a 16 KiB TCP send
buffer; PSA also uses fixed-point optimization. TLS uses a P-256 certificate
without session resumption or post-quantum key exchange. The download measures
2 MiB from RAM, excluding the handshake. This chip revision cannot use the PSA
ECDSA peripheral. Results depend on the chip, workload, and configuration;
PSA was faster for hashing and P-256 signature verification.

**ESP32-S3 benefits too:** native SharkSSL served **2.1x as many fresh HTTPS
requests per second** as performance-tuned PSA (6.12 versus 2.87). This separate
workload used a 240 MHz S3 with 8 MiB PSRAM over Wi-Fi, 16 concurrent clients,
and a new TLS 1.3 connection for each short request, with a P-384 certificate
and AES-256-GCM. PSA used `-O2` and fixed-point optimization.

Native SharkSSL is our recommended backend for Xedge32 performance. The optional
PSA backend is useful for projects evaluating or requiring that API. Both
configurations use SharkSSL for TLS; the comparisons measure the cryptographic
provider beneath it.

## Automatic Certificate Management

Start with the [introduction to automatic certificate management](https://realtimelogic.com/services/SharkTrust/)
to choose the public or private trust model for your deployment. Xedge supports
SharkTrustX and SharkCA; follow the
[certificate setup guide](https://realtimelogic.com/ba/doc/en/Xedge.html#cert)
to configure certificate enrollment and renewal. Configure IDE users and access
control with the [authentication guide](https://realtimelogic.com/ba/doc/en/Xedge.html#conf).

Multicast DNS (mDNS) primarily supports SharkCA's local HTTPS names. Xedge
registers the certificate's `.local` name automatically. Keep mDNS enabled and
install the zone's CA root on connecting computers; name resolution alone does
not establish trust. See [SharkCA and mDNS](doc/firmware-guide.md#sharkca-and-mdns)
for the ESP32 settings and the [SharkCA user manual](https://github.com/RealTimeLogic/SharkCA/blob/main/doc/user-manual.md)
for portal and trust setup.

## TPM

The Lua Trusted Platform Module (TPM) API, [`ba.tpm`](https://realtimelogic.com/ba/doc/en/lua/auxlua.html#TPM),
lets applications use named keys for signing, certificates, and key derivation
without managing private-key files. No separate TPM chip is required.

| Backend | Targets | Best fit |
| --- | --- | --- |
| **softTPM + native SharkSSL (default)** | ESP32, S3, P4 | Derived device identities and native crypto acceleration |
| **PSA Crypto (optional)** | S3, P4 | Projects evaluating or requiring the standard PSA Crypto API |

**We recommend softTPM with native SharkSSL for Xedge32 products.** softTPM
derives named private keys instead of storing them persistently in flash.
With a protected product secret and device-specific input in eFuse, copying
application storage alone is insufficient to reproduce the device identity.
The supplied PSA configuration stores persistent keys in flash-backed NVS.
Neither configuration provides hardware-isolated keys by enabling it alone.

Post-quantum cryptography (PQC) is disabled in S3/P4 PSA builds
(`SHARKSSL_ENABLE_PQC=0`) because Espressif's ESP-IDF 6.1 PSA provider lacks
the ML-KEM interface required by SharkSSL. The build selects this setting
automatically; native SharkSSL builds retain their configured PQC support.

Development defaults keep the softTPM input in `softpmkey.bin` because eFuse
programming is permanent. Before production, replace the example product
secret and plan provisioning. Before changing backends or device-specific
input, plan migration of identities and encrypted data.

The [TPM configuration guide](doc/firmware-guide.md#tpm) covers eFuse activation,
PSA menuconfig settings, security boundaries, and key retention.

## Compiling the C Code (for experts)

Build from source when you need custom native functionality or firmware
configuration. Use a Linux shell, including WSL on Windows, with Git, zip,
curl, and an activated **ESP-IDF 6.1** environment (`>=6.1,<6.2`).

```bash
# Install the latest BAS and resource dependencies.
git clone https://github.com/RealTimeLogic/xedge32.git xedge
cd xedge
git submodule update --init --recursive --remote

# Select your board: use esp32, esp32s3, or esp32p4 in both lines.
export IDF_TARGET=esp32s3
idf.py set-target esp32s3
idf.py menuconfig
idf.py build
```

Keep `IDF_TARGET` set while configuring and building. Check flash, PSRAM,
console, and peripheral settings for your board. For an existing checkout,
run `git submodule update --init --recursive --remote` and then
`idf.py reconfigure` after pulling changes. The `--remote` option obtains
the latest dependency revisions, including BAS and resource build fixes.
Lua and web resources are generated automatically; use `idf.py xedge-resources`
only when you want to generate resources separately.

For an application update with a compatible partition layout, replace `PORT`
with your serial port:

```bash
# Update the application and open the serial console.
idf.py -p PORT -b 230400 app-flash
idf.py -p PORT monitor
```

First installations and partition-layout changes also need the matching
bootloader and partition table. Follow the [firmware guide](doc/firmware-guide.md)
for complete build/flash instructions, separate target builds, resource
generation, and the [known IPv6 reassembly limitation](doc/firmware-guide.md#ipv6-and-large-udp-packets).
The [partition guide](partitions/README.md) covers factory provisioning and
preserving configuration, applications, and keys.

## HTTP connection and socket capacity

ESP32-S3 and P4 default to **16 HTTP connection slots, 32 lwIP sockets, and a
16-entry TCP accept queue**, with either crypto backend. Classic ESP32 uses
8, 16, and 6 respectively. These budgets also serve background connections;
they are not browser-user limits. See [capacity and tuning](doc/firmware-guide.md#http-connection-and-socket-capacity).

## Xedge32 and OEM Integration

Use Xedge32 to develop your device's web interface, services, and application
logic, then integrate the runtime into your product firmware. Lua keeps
application changes separate from native drivers. BAS supplies the underlying
server, security, and networking services; Xedge adds application management
and browser development tools.

Learn about [Lua alongside C](https://realtimelogic.com/articles/Using-Lua-for-Embedded-Development-vs-Traditional-C-Code),
[custom Lua-to-C bindings](https://tutorial.realtimelogic.com/Lua-Bindings.lsp),
and [standalone Xedge integration](https://realtimelogic.com/ba/examples/xedge/readme.html).
For production integration and licensing, [contact Real Time Logic](https://realtimelogic.com/contactus/).

## Xedge on Other Platforms

Xedge brings the same browser-based Lua and LSP development workflow to several
embedded platforms. Explore the port that fits your hardware and RTOS.

- [Xedge for ThreadX](https://github.com/RealTimeLogic/Xedge4ThreadX): Xedge integrated with ThreadX, NetX Duo, and FileX.
- [Xedge for Zephyr](https://github.com/RealTimeLogic/Xedge4Zephyr): Xedge for the Zephyr RTOS.
- [Xedge for FreeRTOS](https://realtimelogic.com/downloads/bas/rt1020/): Ready-to-run project for the NXP i.MX RT1020 evaluation board.
- [Xedge for NuttX](https://nuttx.apache.org/docs/latest/applications/examples/xedge_demo/index.html): Example and build instructions in the Apache NuttX documentation.
- [Generic Xedge port](https://github.com/RealTimeLogic/BAS/blob/main/doc/compiling.md#xedge-rtos): BAS build instructions for integrating Xedge with your own RTOS target.

## Licensing and Dependencies

See this repository's [LICENSE](LICENSE), the [BAS license](https://github.com/RealTimeLogic/BAS/blob/main/LICENSE),
and the [BAS-Resources license](https://github.com/RealTimeLogic/BAS-Resources/blob/main/LICENSE). Other dependencies
retain their own licenses and notices.

## Export restrictions

This distribution includes cryptographic software. The country in
which you currently reside may have restrictions on the import,
possession, use, and/or re-export to another country, of
encryption software. BEFORE using any encryption software, please
check your country's laws, regulations and policies concerning the
import, possession, or use, and re-export of encryption software, to
see if this is permitted. See https://www.wassenaar.org/ for more
information.

The U.S. Government Department of Commerce, Bureau of Industry and
Security (BIS), has classified this software as Export Commodity
Control Number (ECCN) 5D002.C.1, which includes information security
software using or performing cryptographic functions with asymmetric
algorithms. The form and manner of this distribution makes it
eligible for export under the License Exception ENC Technology
Software Unrestricted (TSU) exception (see the BIS Export
Administration Regulations, Section 740.13) for both object code and
source code.

The following page provides details on the included cryptographic
software: https://github.com/RealTimeLogic/SharkSSL
