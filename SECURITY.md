# Security and privacy

Please use GitHub's private vulnerability reporting feature for security
issues. If the feature is unavailable, contact the maintainer privately.
Never include unredacted screenshots or private window titles. A minimal,
synthetic example is preferable.

## Trust boundaries

- The app needs Accessibility permission, which lets it read window names and
  focus, restore and close windows in other apps, and quit apps. Grant it only to a build
  you trust.
- While switching is on, an event tap handles the switcher shortcut. The app
  does not log keys, save window titles or take screenshots.
- The app has no server, account, analytics or update check. It stores its
  settings in the local preferences.
- The build uses an ad hoc signature. Build from a checkout you control.
