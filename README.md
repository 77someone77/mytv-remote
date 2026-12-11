# MyTV+ Remote (BLE scanner/diagnostic + configurable remote)

Status: NOT compiled or run by the author (no Xcode available). The GitHub Action is the first compile.

## Build
Upload this folder to a GitHub repo, run Actions > Build MyTV+ Remote, download MyTVRemote-ipa.

## Install (SideStore / iLoader)
The IPA is unsigned. SideStore and iLoader re-sign IPAs with your own Apple ID on install (free account: 7-day expiry, refresh before it ends).
Bundle ID: com.mytv.remote. No certificate or profile is included in this project.

## Limits
- iOS can't act as a Bluetooth HID remote/keyboard and can't use Bluetooth Classic. A box that is controlled by a Bluetooth HID remote can't be controlled by this app.
- The app only talks to BLE GATT devices. Buttons send bytes you configure in Settings; none are built in.
