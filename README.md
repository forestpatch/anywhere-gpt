# Anywhere GPT

Anywhere GPT is a self-contained AutoHotkey v1 utility for using OpenAI-compatible language models from any text field on Windows.

## Requirements

- AutoHotkey v1.1
- An OpenAI API key, or another OpenAI-compatible API endpoint

## Setup

1. Download or clone this repository.
2. Run `Anywhere-GPT.ahk`.
3. Enter an API key when prompted. It is stored locally in `settings.ini`, which Git ignores.

For a compatible local or third-party provider, run the script once and update the `ENDPOINT` and `MODEL` values under `[Custom]` in `settings.ini`.

## Usage

- Select text and press `Ctrl+[` to send it to the active model.
- Select text and press `Ctrl+Shift+[` to provide a transformation instruction.
- Right-click the tray icon and use **Model profile** to select Quick Scan, Full Scan, or Custom.
- Press `Ctrl+]` to reload the script.

## Security

Never commit `settings.ini` or share its contents. If an API key is exposed, revoke it and create a replacement immediately.

## Implementation

The application uses Windows `WinHttpRequest` directly and parses API responses through the Windows HTML/JScript engine. It has no bundled code libraries or build-time dependencies.
