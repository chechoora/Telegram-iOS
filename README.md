# Telegram iOS Source Code Setup and Build Guide

## Overview

This guide provides comprehensive instructions for setting up, building, and distributing a custom Telegram iOS client. The project uses Bazel as its build system and requires several configuration steps.

## Step 1: Create Telegram Application

1. Visit https://core.telegram.org/api/obtaining_api_id
2. Create a Telegram application
3. Obtain your `api_id` and `api_hash`
4. Generate a random identifier for your bundle ID:
   ```bash
   openssl rand -hex 8
   ```

## Step 2: Set Up Apple Developer Account

1. Create a free or paid Apple Developer Account at https://developer.apple.com
2. Locate your:
   - Developer email address
   - Team ID (in Membership Details section)

## Step 3: Clone the Repository

Clone the Telegram iOS repository with all submodules:
```bash
git clone --recursive -j8 https://github.com/TelegramMessenger/Telegram-iOS.git
```

## Step 4: Configure Development Environment

Copy the template to a personal configuration, which git ignores so that your API keys are never committed:
```bash
cp build-system/template_minimal_development_configuration.json build-system/my-development-configuration.json
```

Edit `build-system/my-development-configuration.json`:
- Add `api_id` and `api_hash`
- Include your Apple Developer email
- Add your Team ID
- Set bundle identifier as `org.{random identifier}`

## Step 5: Generate Xcode Project

Run the project generation command:
```bash
python3 build-system/Make/Make.py \
    --overrideXcodeVersion \
    --cacheDir="$HOME/telegram-bazel-cache" \
    generateProject \
    --configurationPath=build-system/my-development-configuration.json \
    --disableProvisioningProfiles \
    --xcodeManagedCodesigning
```

## Step 6: Build and Run

1. Open the generated Xcode project
2. Select an iOS simulator
3. Build and run the project (⌘R)

## APNS (Apple Push Notification Service) Certificates

### Generating APNS Certificate

1. Go to https://developer.apple.com/account/resources/certificates/list

2. Create Apple Push Notifications service SSL Certificate:
   - Choose "Apple Push Notifications service SSL (Sandbox & Production)"
   - This single certificate works for both development and production environments

3. Certificate Generation Process:
   - Click the "+" button in the Certificates section
   - Select the Apple Push Notifications service SSL certificate
   - Follow the certificate generation wizard
   - You'll need to:
     * Generate a Certificate Signing Request (CSR) using Keychain Access
     * Upload the CSR to Apple's developer portal
     * Download the generated certificate

### Exporting Certificate to .p12 and .pem Format

1. Open Keychain Access
2. Find the downloaded APNS certificate under **My Certificates**
3. Export to .p12:
   - Expand the certificate so its private key is included, right-click and select "Export"
   - Choose .p12 format
   - Set a strong password for the exported file

4. Convert .p12 to .pem (Telegram rejects .p12 with "Invalid cert file. PEM format is expected"):
   ```bash
   # Convert the certificate and its private key to PEM format
   openssl pkcs12 -legacy -in apns-cert.p12 -out apns-cert.pem -nodes -clcerts
   ```
   - `-legacy` is required with OpenSSL 3: Keychain exports .p12 with RC2-40 encryption, which otherwise fails with
     `error:0308010C:digital envelope routines:inner_evp_generic_fetch:unsupported ... RC2-40-CBC`.
     Alternatively run the macOS-bundled `/usr/bin/openssl` without `-legacy`.
   - `-nodes` leaves the private key unencrypted, which the upload expects.

5. Check the result with `cat apns-cert.pem`: it must contain both a `-----BEGIN CERTIFICATE-----` block and a
   `-----BEGIN PRIVATE KEY-----` (or `BEGIN RSA PRIVATE KEY`) block. If the key is missing, re-export the .p12 with
   the private key included.

6. If the upload still rejects the file, build a clean PEM without the "Bag Attributes" headers:
   ```bash
   openssl pkcs12 -legacy -in apns-cert.p12 -clcerts -nokeys | openssl x509 -out cert.pem
   openssl pkcs12 -legacy -in apns-cert.p12 -nocerts -nodes | openssl rsa -out key.pem
   cat cert.pem key.pem > apns-cert.pem
   ```

7. Upload `apns-cert.pem` in the Telegram console where the `api_id` is registered (Telegram's servers send the
   pushes, so they need this certificate), then delete the local .pem files: they hold the private key unencrypted.

### Renewing the APNS Certificate

The certificate is valid for one year; Apple emails a reminder 30 days before it expires. When it expires only
incoming push notifications stop: building, signing, provisioning profiles and TestFlight are not affected, and no
rebuild is needed.

1. Create a new certificate as in "Generating APNS Certificate" (new CSR, same App ID `org.{random identifier}.Telegram`).
2. Export and convert it as above, and upload the new .pem to Telegram.
3. Keep the old certificate valid until pushes are confirmed working with the new one (both can be valid at once,
   so there is no gap), then revoke the old one.

## Preparing for App Store Distribution

### Create App Store Connect Record

1. Go to https://appstoreconnect.apple.com
2. Click "My Apps" and "+"
3. Select "New App"
4. Fill in details:
   - Platform: iOS
   - Name: [Your App Name]
   - Bundle ID: org.[random identifier].Telegram
   - SKU: [random identifier]

### Generate Certificates

#### Development Certificate
1. Go to https://developer.apple.com/account/resources/certificates/list
2. Create iOS App Development certificate
3. Generate Certificate Signing Request (CSR) using Keychain Access

#### Distribution Certificate
1. Return to certificates page
2. Create "App Store and Ad Hoc" certificate
3. Upload CSR
4. Download and install certificate

### Codesigning Folder Structure

Prepare a `my-codesigning` folder with the following exact structure:

```
my-codesigning/
├── certs/
│   ├── Public.cer
│   └── SelfSigned.p12
└── profiles/
    ├── BroadcastUpload.mobileprovision
    ├── Intents.mobileprovision
    ├── NotificationContent.mobileprovision
    ├── NotificationService.mobileprovision
    ├── Share.mobileprovision
    ├── Telegram.mobileprovision
    ├── WatchApp.mobileprovision
    ├── WatchExtension.mobileprovision
    └── Widget.mobileprovision
```

### Create App Identifiers

1. Go to Identifiers section
2. Create identifiers for:
   - Main App
   - Notification Service Extension
   - Share Extension
   - Widget
   - Watch App and Extension

### Create Provisioning Profiles

1. Go to Profiles section
2. Create profiles for each app identifier
3. Select "App Store" type
4. Download all profiles
5. Ensure exact naming as shown in the codesigning folder structure

### Build for Distribution

```bash
python3 build-system/Make/Make.py \
    --overrideXcodeVersion \
    --cacheDir="$HOME/telegram-bazel-cache" \
    build \
    --configurationPath=build-system/my-appstore-configuration.json \
    --codesigningInformationPath=build-system/my-codesigning \
    --buildNumber=100008 \
    --configuration=release_arm64
```

### Upload to TestFlight

1. Use Apple's Transporter app
2. Sign in with Apple Developer account
3. Upload generated IPA
4. Configure beta testing in App Store Connect
