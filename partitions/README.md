# Factory Partition Images

Use the partition images to preload application files and network settings
during manufacturing. The Xedge32 build generates them from this directory
using ESP-IDF's filesystem and Non-Volatile Storage (NVS) tools.

Ordinary firmware updates preserve these data partitions. Flash a factory
image only when you intend to replace the corresponding saved data.

## Prepare the factory data

- Copy applications, configuration files, and certificates into [storage](storage/).
- Set network and hardware defaults in [nvs_xedge_values.csv](nvs_xedge_values.csv).
- On ESP32-S3 and ESP32-P4, [nvs_psa.csv](nvs_psa.csv) supplies an empty PSA key
  store for factory provisioning. It contains no device secrets.

For Wi-Fi, replace these entries in `nvs_xedge_values.csv` with the network's
SSID and password. Keep the existing CSV header and `xedge` namespace entry:

```csv
netAdapter,data,string,"wifi"
netSsid,data,string,"YOUR_SSID"
netPassword,data,string,"YOUR_PASSWORD"
```

Treat generated images containing network credentials or certificates as
provisioning material and control access to them.

## Build and install

Select and configure the board as described in the [firmware build guide](../README.md#compiling-the-c-code-for-experts).
From the repository root, with the matching ESP-IDF environment active:

```bash
# Generate firmware and the factory data images for the selected target.
idf.py build
```

For a new board or an intentional reset, replace `PORT` with the board's
serial port and flash the configuration and application files:

```bash
# Replace saved network settings and application files with the factory images.
idf.py -p PORT nvs-flash storage-flash
```

On S3/P4, reset PSA keys separately only when required:

```bash
# Erase existing PSA keys by installing the empty factory key store.
idf.py -p PORT psa-flash
```

If you use a separate build directory or SDK configuration, supply the same
`-B` and `-D SDKCONFIG=...` options used for the firmware build. First
installation also requires the matching bootloader, partition table, and
application; follow the [firmware guide](../doc/firmware-guide.md).

Use the build's partition targets to select the correct offsets and sizes.
For custom image generation, see Espressif's [FAT image tools](https://docs.espressif.com/projects/esp-idf/en/stable/esp32/api-reference/storage/fatfs.html)
and [NVS Partition Generator](https://docs.espressif.com/projects/esp-idf/en/stable/esp32/api-reference/storage/nvs_partition_gen.html).

## PSA key storage (S3/P4)

The `psa` partition reserves 24 KiB at `0x12000` in both PSA and softTPM
builds. Classic ESP32 has no PSA partition. Separating keys from configuration
NVS does not provide hardware-isolated key storage.

The `nvs` partition holds network and hardware settings. If initialization
reports no free pages or an unsupported newer format, Xedge32 erases `nvs`
and retries; configure network settings again afterward. A PSA partition
initialization error stops startup. Xedge32 does not automatically erase
`psa` or use configuration NVS as a fallback key store.

## Preserve an installed device

Ordinary `idf.py flash` and application over-the-air (OTA) updates preserve
the data partitions. Explicit `nvs-flash`, `storage-flash`, and `psa-flash`
commands replace the selected data. Factory release images replace all three
partitions on S3/P4 and permanently remove existing PSA keys.

PSA keys must reside in `psa`. Keys held in configuration `nvs` are not migrated
automatically: moving to the separate key store requires a factory installation
with the matching partition table and deliberate reprovisioning of keys,
certificates, and encrypted data. Application-only OTA cannot change that
layout. Keep the crypto backend consistent across application updates.
