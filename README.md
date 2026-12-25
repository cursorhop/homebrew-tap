<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/logo-dark.png">
    <img src=".github/logo.png" width="96" alt="CursorHop">
  </picture>
</p>

<h1 align="center">CursorHop for Homebrew</h1>

<p align="center">
  One keyboard and mouse for all your computers.<br>
  <a href="https://cursorhop.com">cursorhop.com</a>
</p>

<p align="center">
  <a href="https://github.com/cursorhop/homebrew-tap/actions/workflows/test.yml"><img src="https://github.com/cursorhop/homebrew-tap/actions/workflows/test.yml/badge.svg" alt="Test"></a>
</p>

## Install

```sh
brew install --cask cursorhop/tap/cursorhop
```

Homebrew adds this tap, downloads the right build for your Mac (Apple silicon or Intel), checks it, and puts CursorHop in Applications. Requires macOS 13 Ventura or later.

## First open

CursorHop is signed, but not yet notarized by Apple, so macOS blocks it the first time you open it:

1. Open CursorHop from Applications and click **Done** on the message.
2. Open **System Settings > Privacy & Security**, scroll down to **Security**, and click **Open Anyway** next to CursorHop.
3. Confirm with your password or Touch ID, then click **Open Anyway** once more.

macOS remembers your choice. CursorHop then asks for the Accessibility, Input Monitoring and Local Network permissions it needs to share your keyboard and mouse.

## Updates

CursorHop keeps itself up to date. `brew upgrade` leaves it alone while the installed app is current, and `brew upgrade --greedy cursorhop` installs the version listed here.

## Uninstall

```sh
brew uninstall --cask cursorhop          # remove the app
brew uninstall --cask --zap cursorhop    # also remove its settings, logs and caches
```

## Other computers

Get CursorHop for Windows at [cursorhop.com/download](https://cursorhop.com/download).

## Help

[cursorhop.com/support](https://cursorhop.com/support)
