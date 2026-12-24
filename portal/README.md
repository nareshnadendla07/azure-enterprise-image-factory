# Enterprise App Store UI preview

A React/TypeScript UI-first slice using example data only. It is not an approved catalogue.
Search, category filters and app details are interactive. My apps and Activity are placeholders.
Install, update and uninstall are disabled. No device, account, API or job service is connected.

PWA installability, identity, authorization, catalogue integration, execution and status are deferred.
No notifications, offline behavior or golden-image pipeline is implemented in this slice.

## Local development
Requires a compatible Node.js LTS and npm. When installation is permitted, from portal:
    npm install
    npm run dev
    npm run build
Dev and preview bind to localhost. Top-level versions are pinned, and package-lock.json records resolved dependencies.

## Manual checks to run
- Search and filter examples, including an empty result and clearing filters.
- Open details by keyboard, close with the button and Escape, and check focus returns.
- Check narrow and wide layouts, navigation, preview labels and disabled actions.
- Confirm no network requests or operational actions occur in the preview.