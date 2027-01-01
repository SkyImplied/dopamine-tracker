<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="./icons/logo_3d_dark.png">
    <source media="(prefers-color-scheme: light)" srcset="./icons/logo_3d_light.png">
    <img src="./icons/logo_3d_light.png" alt="FlyMe icon" width="112">
  </picture>
  <h1>FlyMe</h1>
  <p>A private and thoughtfully designed self-awareness tracker for iPhone.</p>
  <p>
    <img src="https://img.shields.io/badge/platform-iOS%2026%2B-lightgrey?logo=apple" alt="Platform iOS 26+">
    <img src="https://img.shields.io/badge/built%20with-SwiftUI-F05138?logo=swift&logoColor=white" alt="Built with SwiftUI">
    <img src="https://img.shields.io/badge/interface-Liquid%20Glass-8B5CF6" alt="Liquid Glass interface">
    <img src="https://img.shields.io/badge/data-local%20first-22C55E" alt="Local-first data">
  </p>
  <p>
    English | <a href="README.zh-CN.md">简体中文</a>
  </p>
</div>

FlyMe helps users recognize behavioral patterns, understand personal rhythms, and record each more intentional choice. Built with a calm Liquid Glass interface for iOS 26, it brings together quick check-ins, a transparent self-discipline score, interactive companion characters, trends and a local discipline map, calendar history, Home Screen widgets, local smart notifications, optional AI assistance, and cloud sync with friends.

## Downloads and automatic signature refresh

Visit the [latest GitHub Release](https://github.com/SkyImplied/dopamine-tracker/releases/latest) for:

- the newest **unsigned FlyMe IPA** (including both the iPhone app and `FlyMeWidgets` Home Screen widgets), ready to sign with AltStore, SideStore, Sideloadly, or iPhone编译助手 using your own Apple ID;
- **iPhone编译助手 for macOS** (ZIP & DMG in the [v3.1 Release](https://github.com/SkyImplied/dopamine-tracker/releases/tag/v3.1)) along with the complete source code in this repository.

For the most reliable long-term personal installation, sign in with your own Apple ID in Xcode, pair the iPhone with the Mac, open iPhone编译助手, and select this repository's source folder. Choose iPhone only, enable automatic refresh, and leave the assistant running in the menu bar. When the Mac and iPhone can connect, the assistant periodically rebuilds, refreshes the development signature, and installs FlyMe over Wi-Fi.

A free Apple ID development signature normally expires after about seven days. The assistant does not bypass Apple's signing rules; it keeps the personal development installation usable by renewing it on schedule while your Mac, Xcode account, and iPhone are available. See the [iPhone编译助手 guide](docs/FlyMe编译助手.md) for setup details.

## Interface Preview

### Home and Companion

<p align="center">
  <img src="./photos/home-ai-entry.png" alt="FlyMe home screen with score and companion" width="44%">
  <img src="./photos/companion-shop.png" alt="FlyMe companion shop and feeding interactions" width="44%">
</p>

The home screen keeps your current self-discipline score, daily delta, 7-day rhythm bars, quick check-in and AI assistant buttons, stable-day and redirection-rate tiles, today's records, and an interactive companion right at hand. Steady rhythms and successful redirections earn focus points you can spend in the Companion Shop on treats and interactions.

### Quick Check-ins and Score Insights

<p align="center">
  <img src="./photos/quick-checkin.png" alt="FlyMe quick check-in sheet" width="44%">
  <img src="./photos/score-details.png" alt="Self-discipline score breakdown and rules" width="44%">
</p>

Quick Check-in groups all six record categories cleanly into Awareness and Behavior (with subtype options when recording masturbation). Tap the score card to inspect the full breakdown: 68 base score, continuous stability bonus, urge and redirection adjustments, rhythm and trigger impacts, status bands, and complete scoring logic.

### Trends and History

<p align="center">
  <img src="./photos/trends.png" alt="Score curve, summary metrics, and record trends" width="44%">
  <img src="./photos/history.png" alt="Calendar history and record management" width="44%">
</p>

Trends switches smoothly across 7 days, 30 days, 6 months, and 1 year with average score, total check-ins, redirection rate, a dedicated score curve, multi-metric comparison charts, and a local Apple Maps Discipline Map. History pairs cumulative summaries with month/half-year/year calendar browsing, metric filter chips, backdating, and batch deletion.

### AI Assistant and Model Settings

<p align="center">
  <img src="./photos/ai-assisted-checkin.png" alt="AI assistant conversation and rhythm review" width="44%">
  <img src="./photos/ai-settings.png" alt="Unified AI model configuration" width="44%">
</p>

The AI assistant summarizes trends, offers low-pressure suggestions, and converts natural-language descriptions into proposed check-ins that are always confirmed before saving. Unified AI Model settings configure both the Assistant and Companion endpoints, keep API keys in the device Keychain, and make sharing detailed category counts optional.

### Local Notifications and Settings

<p align="center">
  <img src="./photos/notifications.png" alt="Local notification settings with live preview" width="44%">
  <img src="./photos/settings.png" alt="FlyMe settings screen" width="44%">
</p>

Local Notifications include live copy previews, selectable tones (concise data or companion voice), and privacy wording (follow discreet, discreet, or direct), covering nightly reports, smart peak-hour guards, milestones, weekly recaps, and dynamic urge follow-ups. Settings brings together cloud sync, nickname, AI models, notifications, appearance (System / Light / Dark), Discreet Mode, haptics/sounds, and manual backup.

## Key Features

### Quick Check-ins and Self-Discipline Score

- **Six record types**: Log urges, successful redirections, masturbation (with subtypes), intimacy, explicit content, and nocturnal emissions from Home or backdate them in History, each with full-screen success animations, gentle sound effects, and haptics.
- **Transparent scoring model**: Starts from a 68 base score with a continuous stability bonus (up to +14), 14-day exponentially decaying redirection credit and unresolved urge drag (offset and rewarded once redirected), plus rhythm and trigger assessments across four status bands.
- **Daily visibility**: Follow daily score deltas and 7-day trend bars right on Home, or open Score Details for the complete item-by-item explanation.

### Companion and Shop

- **Gentle companionship**: Interact with your companion character on the home screen through daily greetings, chat, 1-minute breathing cooldowns during urges, and voice/animated check-in reactions.
- **Focus-point economy**: Earn focus points from redirections, steady streaks, and greetings, then visit the Companion Shop to feed treats, build affection, and customize your companion.

### Local Notifications

- **Tailored tone and privacy**: Switch between concise and companion copy styles, control wording sensitivity independently or follow Discreet Mode, preview notifications live, and send test pushes.
- **Scheduled and smart reminders**: Configure nightly discipline reports, peak-hour guards (automatically inferred from the past 30 days or set to a fixed time), 3 / 7 / 14 / 30-day milestones, companion morning greetings, and Sunday weekly summaries.
- **Dynamic follow-ups**: Receive delayed follow-ups (10 / 15 / 20 / 30 minutes) after logging an urge with a one-tap notification action to log a successful redirection, plus gentle post-cluster care and 48-hour recovery reminders that respect quiet hours.

### Trends, Discipline Map, and History

- **Multi-range insights**: Compare average score, total entries, redirection rate, the score curve, and any combination of the six metrics across 7 days, 30 days, 6 months, and 1 year.
- **On-device Discipline Map**: When location recording is enabled, real-time check-ins store coordinates locally so you can filter by metric on Apple Maps across overview, nearby, city, and region views.
- **Calendar browsing**: Inspect any date across month, half-year, and year views, filter by category, backdate records, and batch-delete historical entries.

### Home Screen Widgets

Open FlyMe once after installation, then add the **Self-Discipline Overview** widget to your iPhone Home Screen in small, medium, or large size. Every size displays the current score along with 1, 2, or 3 customizable metrics for this week or this month, including days since the last record. Each widget independently supports following App Discreet Mode, staying discreet, or showing full labels.

When building from source, assign the same development team to both `FlyMe` and `FlyMeWidgets` in Xcode **Signing & Capabilities** and ensure both profiles include the `group.com.skyimplied.FlyMe` App Group.

### Cloud Sync and Friends

- **Cross-device sync**: Optionally sign in with Google to sync check-ins automatically across iPhones and import existing local records, while retaining manual JSON export and restore.
- **Friends and leaderboards**: Add friends by email, customize your profile and avatar, and view the Self-Discipline and monthly Takeoff leaderboards with independent opt-in sharing toggles.
- See the [Firebase setup guide](docs/Firebase.md) if you want to enable cloud features in your own source build.

### AI Assistant

- Ask for trend summaries, rhythm reviews, and low-pressure next-step suggestions
- Describe past events naturally and review every AI-proposed record before saving locally
- Keep separate conversations, browse conversation history, and delete old threads
- Configure SiliconFlow, DeepSeek, or any OpenAI-compatible endpoint for both Assistant and Companion, with API keys stored locally in Keychain

### Privacy and Personalization

- **Local-first**: All check-ins and map locations stay on your device by default
- **System-wide Discreet Mode**: Hides sensitive labels across Home, check-in sheets, trends, history, score details, widgets, notifications, and AI context
- **Appearance and feedback**: Choose System, Light, or Dark appearance, toggle sounds and haptics independently, and enjoy dedicated light and dark app icons

## Design

- Native SwiftUI interface built for iOS 26
- Liquid Glass surfaces, soft aurora gradients, and restrained visual hierarchy
- Fluid transitions, scroll-driven motion, and animated chart switching
- Full Light and Dark Mode support with a portrait-focused iPhone experience
