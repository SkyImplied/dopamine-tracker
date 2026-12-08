<div align="center">
  <img src="./icons/logo_dark.png" alt="FlyMe icon" width="112">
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

FlyMe helps users recognize behavioral patterns, understand personal rhythms, and record each more intentional choice. It combines a calm Liquid Glass interface with focused tracking, history, trend views, and an optional AI assistant.

## Downloads and automatic signature refresh

The latest [GitHub Release](https://github.com/SkyImplied/dopamine-tracker/releases/latest) includes:

- **iPhone编译助手 for macOS** as both ZIP and DMG;
- the newest **unsigned FlyMe IPA**, ready to be signed with your own Apple ID;
- the complete source code for the iPhone app and its widget.

For the most reliable long-term personal installation, sign in with your own Apple ID in Xcode, pair the iPhone with the Mac, open iPhone编译助手, and select this repository's source folder. Choose iPhone only, enable automatic refresh, and leave the assistant running in the menu bar. When the Mac and iPhone can connect, the assistant periodically rebuilds, refreshes the development signature, and installs FlyMe over Wi-Fi.

A free Apple ID development signature normally expires after about seven days. The assistant does not bypass Apple's signing rules; it keeps the personal development installation usable by renewing it on schedule while your Mac, Xcode account, and iPhone are available. See the [iPhone编译助手 guide](docs/FlyMe编译助手.md) for setup details.

## Interface Preview

### Home and AI Assistant

<p align="center">
  <img src="./photos/home-ai-entry.png" alt="FlyMe home screen with AI assistant entry" width="45%">
  <img src="./photos/ai-assisted-checkin.png" alt="AI-assisted check-in confirmation" width="45%">
</p>

The home screen keeps the current score, recent records, quick check-in, and AI assistant close at hand. The AI assistant can summarize trends, suggest next actions, and turn natural-language descriptions into records that are always confirmed before saving.

### Quick Check-ins and AI Configuration

<p align="center">
  <img src="./photos/quick-checkin.png" alt="FlyMe quick check-in screen" width="45%">
  <img src="./photos/ai-settings.png" alt="FlyMe AI service settings" width="45%">
</p>

Quick Check-in presents all six record types in one focused sheet. AI connections are user-configured, API keys stay in the device Keychain, and detailed category statistics are optional.

### Trends and Score Insights

<p align="center">
  <img src="./photos/trends.png" alt="Metric trends and range controls" width="45%">
  <img src="./photos/score-details.png" alt="Self-discipline score details" width="45%">
</p>

Compare selected behavior metrics, follow the separate score trend, and open the score explanation to understand exactly how the current result is calculated.

### History and Settings

<p align="center">
  <img src="./photos/history.png" alt="35-day history matrix and date browser" width="45%">
  <img src="./photos/settings.png" alt="FlyMe settings" width="45%">
</p>

History combines a switchable 35-day metric matrix with calendar-based browsing and record management. Settings keeps privacy controls, feedback preferences, manual backup, and Discreet Mode together.

## AI Assistant

- Ask for trend summaries and low-pressure next-step suggestions
- Describe past events naturally and review AI-proposed records before saving
- Keep separate conversations, revisit conversation history, and delete old conversations
- Configure SiliconFlow, DeepSeek, or another OpenAI-compatible endpoint
- Store API keys locally in Keychain and choose whether detailed category counts are shared

## Quick Check-ins

- Record six types of moments: urges, successful redirections, masturbation, intimacy, explicit content, and nocturnal emissions
- Add a record immediately from the home screen or backdate it from History
- Receive a distinct full-screen success animation, gentle sound effect, and haptic response after every check-in
- Confirm AI-assisted records before they are written locally

## Self-Discipline Score

- View a continuously updated self-discipline score on the home screen
- See how the past 14 days shape the score. Regularly spaced takeoffs add points. Closely spaced takeoffs have a larger impact than an isolated explicit-content check-in.
- The impact of older records gradually fades. Repeated explicit-content check-ins on the same day have diminishing impact.
- Successful redirections support recovery. Urges, intimacy, and nocturnal emissions are available for tracking. Stable days are shown alongside the score.
- Open the score card to see the complete scoring explanation
- Follow a separate score trend chart to understand changes over time

## Trends and Insights

- Compare the occurrence counts of all six metrics in a single trend chart
- Select exactly which metrics should appear together
- Switch smoothly between one week, one month, six months, and one year
- Review category distribution and overall recording patterns

## History

- Browse past records using a Chinese-localized calendar
- Inspect any selected day's complete activity
- Switch the 35-day matrix between all six metrics to see daily frequency
- Add past records with the same animated success feedback
- Select, manage, and delete multiple historical records at once

## Privacy and Personalization

- Keep records on the device by default
- Hide sensitive category names throughout the app with Discreet Mode
- Apply Discreet Mode across records, trends, history, score details, AI context, and success feedback
- Enable or disable success sounds and haptic feedback independently
- Manually back up and restore records through a user-selected location, including iCloud Drive

## Design

- Native SwiftUI interface built for iOS 26
- Liquid Glass surfaces, soft aurora colors, and restrained visual depth
- Fluid transitions, scroll-driven motion, and animated chart switching
- Dedicated light and dark mode app icons
- Portrait-focused iPhone experience
