# FREQUENCY — build an iPhone IPA from Windows (no Mac required)

This repository is prepared for GitHub Actions. GitHub's hosted macOS runner runs Xcode and creates an **unsigned IPA**. You download that IPA on Windows and use AltStore Classic/AltServer to sign and install it with your Apple ID.

## What this does / does not do

- You do **not** need a Mac on your desk.
- You do need a GitHub account and internet access for the cloud build and first installation/signing.
- The workflow builds the SwiftUI/CoreBluetooth iPhone app from `ios/Frequency`.
- The resulting IPA is unsigned; AltStore/AltServer performs the personal signing during installation.
- This does not mean the app has been tested on your specific iPhone and Bluetooth adapter. After installation, test the real BLE connection.
- The current app is a foreground, text-only BLE prototype. Keep it open. It has no end-to-end encryption yet; do not send private information.

## Part A — Upload this project to GitHub from Windows

1. Extract the ZIP you downloaded.
2. Open `github.com` and sign in (create an account if needed).
3. Click **New repository**. Name it `frequency-ios`. Choose **Public** for the simplest free GitHub Actions build. Do not initialize it with a README, license, or .gitignore.
4. Open the new empty repository and choose **Add file → Upload files**.
5. Open the extracted `frequency-ipa-ready` folder in File Explorer. Select **all items inside it**, including the hidden `.github` folder, and drag them into GitHub's upload page. If `.github` is hidden, enable **View → Show → Hidden items** in File Explorer.
6. Commit the files to the `main` branch.

Important: the `.github/workflows/build-ipa.yml` file must end up at exactly that path in the repository. If it is missing, GitHub will not show the build workflow.

## Part B — Build the IPA in GitHub

1. In your repository, open the **Actions** tab.
2. Select **Build FREQUENCY iOS IPA** on the left.
3. Click **Run workflow**, keep branch `main`, and click the green **Run workflow** button.
4. Wait for the run to finish with a green check. The first build may take several minutes.
5. Open that successful run. At the bottom, find **Artifacts** and download `FREQUENCY-unsigned-IPA`.
6. Extract that artifact ZIP. Inside it you should find `FREQUENCY-unsigned.ipa` and its checksum file.

If the workflow fails, open the failed job, expand the red step, and copy the error text. Do not guess at fixes; send the error log so the build can be corrected.

## Part C — Install the IPA using the AltStore you installed

1. Keep AltServer running on Windows and connect your iPhone by USB. Unlock it and tap **Trust This Computer** if asked.
2. Make sure AltStore is installed on the iPhone and that you have added your Apple ID in AltStore's Settings if requested.
3. In AltStore on iPhone, open **My Apps** and use the **+** button to choose `FREQUENCY-unsigned.ipa` from Files. If the file is on your PC, transfer it to the iPhone first (for example via iCloud Drive, USB file sharing where available, or another trusted file transfer method).
4. Keep AltServer running while AltStore signs and installs the app. Follow any on-screen prompts.
5. If iOS asks, enable **Settings → Privacy & Security → Developer Mode**, then restart and confirm.
6. Launch FREQUENCY and allow Bluetooth access.

AltStore Classic apps signed with a free Apple ID normally need refreshing every 7 days. Keep AltServer available and refresh the app before expiry. Apple/AltStore limits also apply to the number of simultaneously active sideloaded apps.

## Part D — Connect the iPhone to the Windows BLE companion

1. On iPhone, open FREQUENCY and leave it in the foreground. It advertises the `7B6E0001-7A4B-4D31-9A2C-5E7F4B110001` BLE service.
2. On Windows, make sure Bluetooth is enabled.
3. In the extracted project, open `windows` and run `INSTALL-WINDOWS.bat` once (if not already done).
4. Run `RUN-FREQUENCY.bat`.
5. The terminal should report that it found `FREQUENCY-iPhone` and connected. Type a short message and press Enter. Replies typed in the iPhone app should appear in the terminal.
6. For airplane-mode testing, turn Airplane Mode on, then manually turn Bluetooth back on. Keep the iPhone app open in the foreground.

## Troubleshooting

- **No workflow in Actions:** verify `.github/workflows/build-ipa.yml` exists in the repo and Actions are enabled.
- **Build fails:** open the failed workflow and share the full first error, not just the red X.
- **AltStore says invalid IPA:** make sure you extracted the GitHub artifact ZIP and selected the `.ipa` file inside it, not the artifact ZIP itself.
- **AltStore cannot find AltServer:** connect the phone by USB, unlock it, trust the PC, and keep AltServer running. AltServer is needed for signing/installing/refreshing; it is not needed for the actual Bluetooth chat.
- **Windows cannot find the iPhone:** ensure the app is open and says Bluetooth is ready; retry scanning. Some Windows BLE adapters/drivers have compatibility issues.

## Protocol / current limits

- iPhone is a CoreBluetooth BLE peripheral; Windows is a Bleak BLE central.
- Both use the same custom GATT service and characteristic UUIDs in the Swift and Python files.
- Text only, short messages, one connected Windows client, foreground operation.
- No encryption, no group chat, no voice, no background discovery, no message fragmentation/reliability layer yet.
