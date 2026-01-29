# Claude Widget for macOS

A native macOS desktop widget to monitor your Claude Code API usage in real-time.

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-blue)
![Swift 5.9](https://img.shields.io/badge/Swift-5.9-orange)
![License MIT](https://img.shields.io/badge/License-MIT-green)

## Features

- **Desktop Widget** - Native WidgetKit widget for macOS desktop
- **Three Sizes** - Small, Medium, and Large widget variants
- **Real-time Tracking** - Monitor session (5h), weekly, and Opus usage
- **Visual Gauges** - Color-coded usage indicators
- **Reset Countdown** - Know when your limits reset
- **Claude Code Integration** - Auto-detect credentials from Claude Code CLI
- **Secure Storage** - Credentials stored in macOS Keychain

## Screenshots

| Small | Medium | Large |
|-------|--------|-------|
| Session gauge | Session + Weekly | Full dashboard |

## Requirements

- macOS 14.0 (Sonoma) or later
- Xcode 15.0 or later
- Apple Developer account (for code signing)

## Installation

### From Source

1. Clone the repository:
   ```bash
   git clone https://github.com/croustibat/ClaudeWidget.git
   cd ClaudeWidget
   ```

2. Open in Xcode:
   ```bash
   open ClaudeWidget.xcodeproj
   ```

3. Configure signing:
   - Select the project in Xcode
   - Choose your development team for both targets
   - Update the App Group identifier if needed

4. Build and run (⌘R)

## Configuration

### Option 1: Auto-detect from Claude Code CLI

If you have Claude Code CLI installed, the app can automatically detect your credentials:

1. Launch Claude Widget app
2. Click "Get Started"
3. If credentials are detected, they'll be pre-filled
4. Click "Save"

### Option 2: Manual Configuration

1. Get your credentials from [Anthropic Console](https://console.anthropic.com/)
2. Launch Claude Widget app
3. Choose authentication method:
   - **OAuth Token**: For API access
   - **Session Key**: From browser cookies (sk-ant-sid01-...)
4. Enter your Organization ID
5. Click "Save"

## Adding the Widget

1. Right-click on your desktop
2. Select "Edit Widgets..."
3. Search for "Claude"
4. Drag the widget to your desktop
5. Choose your preferred size

## Project Structure

```
ClaudeWidget/
├── ClaudeWidgetApp/          # Main macOS app
│   ├── Views/                # SwiftUI views
│   ├── ViewModels/           # View models
│   └── ...
├── ClaudeWidgetExtension/    # WidgetKit extension
│   ├── Views/                # Widget views
│   └── ...
├── SharedKit/                # Shared code
│   ├── Models/               # Data models
│   └── Services/             # API & storage services
└── ClaudeWidget.xcodeproj    # Xcode project
```

## Architecture

- **SwiftUI** - Modern declarative UI
- **WidgetKit** - Native macOS widgets
- **App Groups** - Shared data between app and widget
- **Keychain** - Secure credential storage
- **Async/Await** - Modern concurrency

## API Usage

The widget fetches usage data from the Anthropic API:
- Session usage (5-hour rolling window)
- Weekly usage (7-day limit)
- Opus-specific limits (if applicable)

Refresh frequency: ~15-20 times per day (optimized for battery)

## Privacy

- All data stored locally on your Mac
- No telemetry or analytics
- Credentials secured in macOS Keychain
- No cloud sync

## Troubleshooting

### Widget shows "Setup Required"
Open the Claude Widget app and configure your credentials.

### Widget shows stale data
- Check your internet connection
- Verify credentials are still valid
- Try refreshing from the app (⌘R)

### Can't add widget to desktop
- Ensure macOS 14.0 or later
- Try restarting the app
- Check System Settings > Privacy & Security

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## License

MIT License - see [LICENSE](LICENSE) file for details.

## Credits

Inspired by [Claude Usage Tracker](https://github.com/hamed-elfayome/Claude-Usage-Tracker)

---

Made with ❤️ for the Claude community
