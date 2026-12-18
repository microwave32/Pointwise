# Pointwise distribution

The local disk image is for testing only. It has an ad hoc signature and a separate app identifier. It has no Apple notarization ticket. Do not publish it. All disk images target macOS 14 or later on both Intel and Apple silicon.

## Community distribution without an Apple membership

Run `./package.sh --community` for an ad hoc signed universal DMG with its own identifier and a disclosure inside the image. If distributing it yourself, include the matching SHA-256 file. Clearly label the download as unnotarized and mention that [macOS may block the app](https://support.apple.com/en-us/102445). Do not ask users to disable Gatekeeper. A source archive lets users review and build locally with `./build.sh`. Decide on licensing before posting source. Test the downloaded artifact on both Intel and Apple silicon hardware before claiming support on a release page.

## Apple Developer ID distribution

### Prepare the publisher account once

1. [Enroll in the Apple Developer Program](https://developer.apple.com/programs/enroll/). The account holder must accept Apple's agreement and complete enrollment.
2. [Create a Developer ID Application certificate](https://developer.apple.com/help/account/certificates/create-developer-id-certificates/) for distribution outside the Mac App Store. Use Xcode or create the certificate signing request in Keychain Access on this Mac. Import the issued certificate on the same Mac so its private key is available. Check the exact signing identity with the command below.
3. Set up a local notarization profile using the interactive prompt. For Apple Account authentication, use your team ID and an [app-specific password](https://account.apple.com/). Enter the password only at the secure prompt. Keep private keys, passwords and exported certificates out of this folder.

```sh
security find-identity -v -p codesigning
xcrun notarytool store-credentials Pointwise
```

## Build

Run from the project directory. For local testing run `./package.sh --local`. For a notarized release replace both sample values below. Use a unique permanent identifier for the product and the full identity shown by Keychain. If a previous release exists, update both version values in build.sh before creating the next release.

```sh
export POINTWISE_BUNDLE_ID='com.example.pointwise'
export DEVELOPER_ID='Developer ID Application: Example Name (TEAMID1234)'
./package.sh --release
```

Release mode tests the code, builds the optimized app with hardened runtime, signs the app and DMG with a secure timestamp, and submits the signed DMG to Apple. It waits for acceptance, staples the ticket to the outer DMG, checks Gatekeeper and verifies the image. A successful run creates the DMG and SHA-256 file in dist. If submission fails, check the terminal output and [Apple's notarization guidance](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow). Never use an older file from dist as evidence that a failed build passed.

## Before publishing

Test a downloaded copy on both Intel and Apple silicon Macs. Drag Pointwise into Applications and open it from there. Verify the sign-in and permission screens, including API mode with a test account. Publish the matching release DMG and checksum only. The script does not upload to a public host. Include a privacy notice explaining full-display capture, OpenAI processing, temporary files, optional Keychain storage, Accessibility permissions, and usage charges.
