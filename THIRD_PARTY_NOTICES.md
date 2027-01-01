# Third-party notices / Créditos

- Espressif Systems (Shanghai) CO LTD, ESP-CSI, csi_send and csi_recv: https://github.com/espressif/esp-csi . Local source headers identify Apache-2.0 and also retain an older public-domain/CC0 example notice. Preserve both; use Apache-2.0 obligations conservatively. Firmware is an external dependency, not relicensed by FABX.
- Processing and its Serial library: https://processing.org/ . External dependencies retain their respective licenses.
- FFmpeg and xwininfo: external recording tools, not bundled or relicensed.
- WifiSpaceMapper: https://github.com/okupacolossal/WifiSpaceMapper . Historical research reference. The earlier Python-derived detector is excluded from the intended release. R03 uses logarithmic amplitude differences and median/MAD calibration. This distinction does not by itself establish independent authorship of all remaining code; provenance review is required before public distribution.

GPL v3 is intended for FABX-owned code only. Third-party notices and rights remain intact.

## Bundled firmware / Firmwares incluídos

Firmware/csi_send and Firmware/csi_recv contain Espressif
source files and build configurations under their original terms.

See Firmware/LICENSE and original source notices.
Automatically managed dependencies are not bundled.
The ESP32 gain-control dependency includes precompiled
libraries distributed separately by Espressif.

A licença GPL v3 do FABX não substitui as licenças de terceiros.
