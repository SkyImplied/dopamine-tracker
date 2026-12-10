import SwiftUI

enum CompanionPetFrame: String {
    case idle = "PetIdle"
    case blink = "PetBlink"
    case yawn = "PetYawn"
    case alert = "PetAlert"
    case walk1 = "PetWalk1"
    case walk2 = "PetWalk2"
    case walk3 = "PetWalk3"
    case walk4 = "PetWalk4"
    case walk5 = "PetWalk5"
    case walk6 = "PetWalk6"
    case wave1 = "PetWave1"
    case wave2 = "PetWave2"
    case eat1 = "PetEat1"
    case eat2 = "PetEat2"

    static let gait: [Self] = [.walk1, .walk2, .walk3, .walk4, .walk5, .walk6]

    static func resting(at time: TimeInterval, sleepy: Bool = false) -> Self {
        let phase = time.truncatingRemainder(dividingBy: 37)
        if sleepy && (28.2..<29.05).contains(phase) { return .yawn }
        let blinks = [1.6, 5.9, 12.1, 12.44, 17.8, 23.6, 29.05, 33.4]
        return blinks.contains { ($0..<($0 + 0.13)).contains(phase) } ? .blink : .idle
    }

    static func reacting(_ kind: CompanionReaction.Kind, at elapsed: TimeInterval) -> Self {
        switch kind {
        case .wave:
            switch elapsed {
            case ..<0.20, 0.49..<0.64: return .wave1
            case ..<0.94: return .wave2
            case ..<1.32: return .alert
            default: return .idle
            }
        case .eat:
            return elapsed < 0.58 ? .eat1 : .eat2
        case .cheer:
            return elapsed < 0.15 ? .alert : .wave2
        }
    }
}

struct CompanionPetSprite: View {
    let frame: CompanionPetFrame
    var facingLeft = false
    var mouthOpening = 0.0

    var body: some View {
        artwork(frame)
            .overlay {
                if mouthOpening > 0 {
                    GeometryReader { geometry in
                        let width = geometry.size.width
                        let height = geometry.size.height
                        artwork(.alert)
                            .frame(width: width, height: height)
                            .mask(alignment: .topLeading) {
                                Ellipse()
                                    .frame(width: width * 0.17, height: height * 0.075)
                                    .blur(radius: width * 0.008)
                                    .offset(x: width * 0.47, y: height * 0.27)
                            }
                            .opacity(mouthOpening)
                    }
                }
            }
            .scaleEffect(x: facingLeft ? -1 : 1, y: 1)
            .accessibilityHidden(true)
    }

    private func artwork(_ frame: CompanionPetFrame) -> some View {
        Image(frame.rawValue)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
    }
}

enum CompanionPetSize {
    static let key = "companion.petHeight"
    static let standard = 180.0
    static let range = 104.0...300.0
}

struct CompanionPetOverlay: View {
    private static let space = "CompanionPetOverlay"
    @Environment(CompanionStore.self) private var companion
    @Environment(CheckInStore.self) private var checkIns
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(CompanionPetSize.key) private var petHeight = CompanionPetSize.standard
    @AppStorage("companion.petPosition.x") private var anchorX = 0.91
    @AppStorage("companion.petPosition.y") private var anchorY = 0.98
    @State private var displacement: CGSize?
    @State private var traveled: CGFloat = 0
    @State private var facingLeft = false
    @State private var bagOpen = false
    @GestureState private var foodDrag: FoodDrag?
    let isActive: Bool
    let isComposing: Bool
    let onStartChat: () -> Void
    let onCooldown: () -> Void

    private struct FoodDrag {
        let food: CompanionFood
        let location: CGPoint
    }

    private var isVisible: Bool { isActive && scenePhase == .active }

    var body: some View {
        GeometryReader { geometry in
            if isVisible {
                let bottomMargin: CGFloat = isComposing ? 6 : 2
                let height = min(petHeight, max(0, geometry.size.height - bottomMargin - 16), geometry.size.width * 0.80)
                let footprint = CGSize(width: height * 0.75, height: height)
                let maxX = max(0, geometry.size.width - footprint.width - 12)
                let maxY = max(0, geometry.size.height - footprint.height - 8 - bottomMargin)
                let start = CGPoint(x: 6 + maxX * anchorX, y: 8 + maxY * anchorY)
                let shift = displacement ?? .zero
                let topLeft = CGPoint(x: 6 + min(maxX, max(0, start.x + shift.width - 6)),
                                      y: 8 + min(maxY, max(0, start.y + shift.height - 8)))
                let center = CGPoint(x: topLeft.x + footprint.width / 2, y: topLeft.y + footprint.height / 2)
                let target = CGRect(origin: topLeft, size: footprint).insetBy(dx: footprint.width * 0.08, dy: 0)

                ZStack(alignment: .topLeading) {
                    TimelineView(.animation(minimumInterval: reduceMotion ? 0.12 : 1.0 / 24)) { time in
                        let age = time.date.timeIntervalSinceReferenceDate
                        let speaking = companion.voice.phase == .playing
                        let reaction = companion.reaction.flatMap { $0.frame(at: time.date) }
                        let frame = displacement != nil && !reduceMotion
                            ? CompanionPetFrame.gait[Int(traveled / max(8, height * 0.061)) % CompanionPetFrame.gait.count]
                            : speaking ? .idle : reaction ?? (reduceMotion ? .idle : .resting(at: age, sleepy: !isComposing))
                        let mouth = companion.activeCharacter == .maid && !reduceMotion && speaking && displacement == nil
                            ? companion.voice.mouthOpening() : 0
                        ZStack(alignment: .topLeading) {
                            if height > 0 {
                                sprite(frame, mouth: mouth, at: time.date, footprint: footprint, center: center,
                                       origin: start, maxX: maxX, maxY: maxY)
                            }
                            if displacement == nil, foodDrag == nil, let bubble = companion.bubble {
                                bubbleView(bubble, at: time.date, pet: center, footprint: footprint, size: geometry.size)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    }
                    if !isComposing {
                        bag(target: target, panelWidth: min(236, max(0, geometry.size.width - 86)))
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    }
                    if let drag = foodDrag {
                        RoundedRectangle(cornerRadius: 34)
                            .strokeBorder(.pink.opacity(0.85), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                            .background(.pink.opacity(0.12), in: .rect(cornerRadius: 34))
                            .frame(width: target.width, height: target.height)
                            .position(x: target.midX, y: target.midY)
                            .opacity(target.contains(drag.location) ? 1 : 0)
                            .allowsHitTesting(false)
                        CompanionFoodArt(food: drag.food)
                            .frame(width: 76, height: 76)
                            .shadow(color: .black.opacity(0.45), radius: 6, y: 4)
                            .position(drag.location)
                            .allowsHitTesting(false)
                    }
                }
            }
        }
        .coordinateSpace(name: Self.space)
        .task(id: isVisible) {
            guard isVisible else { return }
            while !Task.isCancelled {
                companion.offerGreeting(at: .now)
                do { try await Task.sleep(for: .seconds(30)) } catch { return }
            }
        }
        .onChange(of: isVisible, initial: true) { _, visible in
            companion.setVoiceVisible(visible)
            if !visible {
                resetDrag()
                closeBag()
            }
        }
        .onDisappear { companion.setVoiceVisible(false) }
        .onChange(of: isComposing) { _, composing in
            if composing { closeBag() }
        }
    }

    private func sprite(
        _ frame: CompanionPetFrame, mouth: Double, at date: Date,
        footprint: CGSize, center: CGPoint, origin: CGPoint, maxX: CGFloat, maxY: CGFloat
    ) -> some View {
        let walking = displacement != nil
        let time = date.timeIntervalSinceReferenceDate
        let animateMaid = !reduceMotion && companion.activeCharacter == .maid
        let breath = animateMaid && !walking ? (1 - cos(time * 2 * .pi / 4.7)) * 0.5 : 0
        let sway = animateMaid && !walking ? sin(time * 2 * .pi / 7.1) : 0
        let stepLift = animateMaid && walking ? abs(sin(traveled / max(10, footprint.height * 0.091))) : 0

        return artwork(frame, mouth: mouth, at: date, height: footprint.height, walking: walking)
            .accessibilityHidden(false)
            .frame(width: footprint.width, height: footprint.height)
            .scaleEffect(x: 1 + 0.005 * breath, y: 1 + 0.010 * breath, anchor: .bottom)
            .rotationEffect(.degrees(0.52 * sway), anchor: .bottom)
            .offset(y: -stepLift * footprint.height * 0.012)
            .shadow(color: .black.opacity(0.48), radius: 4, x: 0, y: 4)
            .contentShape(.rect)
            .gesture(SpatialTapGesture().onEnded { value in
                if value.location.y <= footprint.height * 0.48 {
                    companion.poke()
                } else if !isComposing {
                    closeBag()
                    companion.askToChat()
                }
            })
            .simultaneousGesture(
                DragGesture(minimumDistance: 9, coordinateSpace: .named(Self.space))
                    .onChanged { value in
                        let previous = displacement ?? .zero
                        let deltaX = value.translation.width - previous.width
                        let deltaY = value.translation.height - previous.height
                        traveled += hypot(deltaX, deltaY)
                        if abs(deltaX) > 0.8 { facingLeft = deltaX < 0 }
                        displacement = value.translation
                    }
                    .onEnded { value in
                        if maxX > 0 { anchorX = min(1, max(0, (origin.x + value.translation.width - 6) / maxX)) }
                        if maxY > 0 { anchorY = min(1, max(0, (origin.y + value.translation.height - 8) / maxY)) }
                        resetDrag()
                    }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("todayDesktopPet")
            .accessibilityLabel(companion.name)
            .accessibilityHint("轻触头部戳一戳，轻触身体邀请聊天")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction {
                if !isComposing {
                    closeBag()
                    companion.askToChat()
                }
            }
            .accessibilityAction(named: "戳一戳") { companion.poke() }
            .position(center)
    }

    @ViewBuilder
    private func artwork(
        _ frame: CompanionPetFrame, mouth: Double, at date: Date, height: CGFloat, walking: Bool
    ) -> some View {
        if companion.activeCharacter == .momo {
            if walking && !reduceMotion {
                let elapsed = traveled / max(8, height * 0.061) * 0.12
                CompanionMomoSprite(motion: facingLeft ? .runningLeft : .runningRight, elapsed: elapsed)
            } else {
                let motion: CompanionMomoSprite.Motion = if companion.voice.phase == .playing {
                    .waiting
                } else if companion.pendingMessage != nil {
                    .working
                } else if companion.bubble?.action == .chatInvitation {
                    .waiting
                } else {
                    .idle
                }
                CompanionMomoSprite(at: date, reduceMotion: reduceMotion, reaction: companion.reaction,
                                    restingMotion: motion)
            }
        } else {
            CompanionPetSprite(frame: frame, facingLeft: walking && facingLeft, mouthOpening: mouth)
        }
    }

    private func bag(target: CGRect, panelWidth: CGFloat) -> some View {
        let inventory = companion.wallet.inventory
        let total = inventory.values.reduce(0, +)
        return HStack(alignment: .bottom, spacing: 8) {
            if bagOpen {
                VStack(alignment: .leading, spacing: 8) {
                    Text("物品袋").font(.headline)
                    if inventory.isEmpty {
                        Text("暂无食物")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("拖到\(companion.name)身上投喂")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                            ForEach(CompanionFood.allCases.filter { inventory[$0] != nil }) { food in
                                bagItem(food, quantity: inventory[food, default: 0], target: target)
                            }
                        }
                    }
                }
                .padding(12)
                .frame(width: panelWidth, alignment: .leading)
                .background(.regularMaterial, in: .rect(cornerRadius: 20))
                .shadow(color: .black.opacity(0.26), radius: 12, y: 5)
                .opacity(foodDrag == nil ? 1 : 0.18)
            }
            Spacer(minLength: 0)
            Button {
                bagOpen.toggle()
                if bagOpen && companion.bubble?.action == .chatInvitation { companion.clearBubble() }
            } label: {
                Image(systemName: bagOpen ? "bag.fill" : "bag")
                    .font(.title3.weight(.semibold))
                    .frame(width: 29, height: 29)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .tint(.pink)
            .overlay(alignment: .topTrailing) {
                if total > 0 {
                    Text(total > 99 ? "99+" : total.formatted())
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 4).padding(.vertical, 2)
                        .background(.pink, in: .capsule)
                        .offset(x: 4, y: -3)
                        .accessibilityHidden(true)
                        .allowsHitTesting(false)
                }
            }
            .accessibilityLabel(bagOpen ? "关闭物品袋" : "打开物品袋")
            .accessibilityValue("\(total) 件食物")
            .accessibilityIdentifier("companionFoodBag")
        }
        .padding(.leading, 12)
        .padding(.trailing, 14)
        .padding(.bottom, 10)
    }

    private func bagItem(_ food: CompanionFood, quantity: Int, target: CGRect) -> some View {
        VStack(spacing: 3) {
            CompanionFoodArt(food: food)
                .frame(width: 52, height: 45)
                .overlay(alignment: .bottomTrailing) {
                    Text("×\(quantity)")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .padding(.horizontal, 4)
                        .background(.regularMaterial, in: .capsule)
                }
            Text(food.rawValue)
                .font(.caption2)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 5)
        .background(.quaternary, in: .rect(cornerRadius: 12))
        .contentShape(.rect)
        .gesture(DragGesture(minimumDistance: 4, coordinateSpace: .named(Self.space))
            .updating($foodDrag) { value, state, _ in
                state = FoodDrag(food: food, location: value.location)
            }
            .onEnded {
                if target.contains($0.location) { feed(food) }
            })
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(food.rawValue)
        .accessibilityValue("\(quantity) 份")
        .accessibilityAction(named: "投喂") { feed(food) }
    }

    private func feed(_ food: CompanionFood) {
        let rhythm = checkIns.companionRhythm(since: companion.wallet.firstDay)
        companion.feed(food, rhythm: rhythm)
        closeBag()
    }

    private func closeBag() {
        bagOpen = false
    }

    @ViewBuilder
    private func bubbleView(
        _ bubble: CompanionBubble, at date: Date, pet: CGPoint, footprint: CGSize, size: CGSize
    ) -> some View {
        let elapsed = max(0, date.timeIntervalSince(bubble.startedAt))
        let replyID: UUID? = if case .chatReply(let id) = bubble.action { id } else { nil }
        let isCurrentClip = replyID != nil && companion.voice.clipID == replyID
        let phase = isCurrentClip ? companion.voice.phase : .idle
        let finishingTime = isCurrentClip ? companion.voice.finishedAt : nil
        let timeAfterPlayback = finishingTime.map { 7 - date.timeIntervalSince($0) } ?? 0
        let remaining = max(bubble.duration - elapsed, timeAfterPlayback)
        let isBusy = phase == .loading || phase == .playing
        if (isBusy || remaining > 0) && size.width > 20 {
            let width = min(248, size.width - 20)
            let isMomo = companion.activeCharacter == .momo
            let mouth = CGPoint(x: pet.x + footprint.width * (isMomo ? 0.015 : 0.05),
                                y: pet.y - footprint.height * (isMomo ? 0.15 : 0.19))
            let head = CGRect(x: pet.x - footprint.width * 0.32, y: pet.y - footprint.height * 0.43,
                              width: footprint.width * 0.64, height: footprint.height * (isMomo ? 0.37 : 0.32))
            let count = reduceMotion || bubble.action == .chatInvitation
                ? bubble.text.count : min(bubble.text.count, max(1, Int(elapsed * 45) + 1))

            CompanionBubblePlacement(size: size, head: head, mouth: mouth) {
                bubbleContents(bubble, width: width, count: count, phase: phase)
                ForEach(CompanionBubbleTail.Direction.allCases, id: \.self) { direction in
                    CompanionBubbleTail(direction: direction)
                        .fill(bubbleColor)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .shadow(color: .black.opacity(0.22), radius: 8, y: 4)
            .opacity(reduceMotion || isBusy ? 1 : min(1, remaining / 0.40))
        }
    }

    private func bubbleContents(
        _ bubble: CompanionBubble, width: CGFloat, count: Int, phase: CompanionVoicePlayback.Phase
    ) -> some View {
        Group {
            if bubble.action == .chatInvitation {
                VStack(alignment: .leading, spacing: 7) {
                    bubbleText(bubble.text)
                    HStack(spacing: 8) {
                        invitationButton("Yes") {
                            companion.clearBubble()
                            onStartChat()
                        }
                        invitationButton("No", action: companion.clearBubble)
                    }
                }
            } else if case .chatReply = bubble.action, companion.voiceSettings.enabled {
                replyContents(bubble, count: count, phase: phase)
            } else {
                Button {
                    handleBubbleTap(bubble)
                } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        typedText(bubble.text, count: count)
                        if let action = bubble.action, let label = actionLabel(action) {
                            Text(label)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(bubbleAccent)
                        } else if bubble.reward > 0 {
                            Text("+\(bubble.reward) 专注点")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color(red: 0.58, green: 0.36, blue: 0.11))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(bubble.text)
                .accessibilityHint(bubble.action.flatMap { actionLabel($0) } ?? "关闭或显示下一句")
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .frame(width: width, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .background(bubbleColor, in: .rect(cornerRadius: 17))
    }

    private func replyContents(
        _ bubble: CompanionBubble, count: Int, phase: CompanionVoicePlayback.Phase
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                typedText(bubble.text, count: count)
                    .accessibilityLabel(bubble.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    companion.playReply(bubble)
                } label: {
                    Group {
                        switch phase {
                        case .loading: ProgressView().controlSize(.small)
                        case .playing: Image(systemName: "stop.fill")
                        case .failed: Image(systemName: "arrow.clockwise")
                        case .idle: Image(systemName: "speaker.wave.2.fill")
                        }
                    }
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(bubbleAccent)
                    .tint(bubbleAccent)
                    .frame(width: 44, height: 44)
                    .background(bubbleAccent.opacity(0.10), in: .rect(cornerRadius: 11))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(voiceButtonLabel(phase))
            }
            if case .failed(let message) = phase {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(bubbleAccent)
            }
        }
    }

    private func voiceButtonLabel(_ phase: CompanionVoicePlayback.Phase) -> String {
        switch phase {
        case .loading: "正在生成语音，点按取消"
        case .playing: "停止播放"
        case .failed: "重试语音"
        case .idle: "播放这句回复"
        }
    }

    private func typedText(_ text: String, count: Int) -> some View {
        ZStack(alignment: .topLeading) {
            bubbleText(text).hidden()
            bubbleText(String(text.prefix(count)))
        }
    }

    private var bubbleColor: Color { Color(red: 1, green: 0.96, blue: 0.91).opacity(0.96) }
    private var bubbleAccent: Color { Color(red: 0.44, green: 0.24, blue: 0.42) }

    private func bubbleText(_ text: String) -> some View {
        Text(text)
            .font(.body.weight(.medium))
            .foregroundStyle(Color(red: 0.24, green: 0.16, blue: 0.24))
            .fixedSize(horizontal: false, vertical: true)
    }

    private func invitationButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(bubbleAccent)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(bubbleAccent.opacity(0.10), in: .rect(cornerRadius: 10))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func handleBubbleTap(_ bubble: CompanionBubble) {
        switch bubble.action {
        case .greeting(let greeting):
            if !companion.claimGreeting(greeting) { companion.clearBubble() }
        case .cooldown:
            companion.clearBubble()
            onCooldown()
        case .chatInvitation:
            break
        case .chatReply, nil:
            companion.dismissOrAdvanceBubble()
        }
    }

    private func actionLabel(_ action: CompanionBubble.Action) -> String? {
        switch action {
        case .greeting: "领取 +10 点"
        case .cooldown: "呼吸一分钟 · +20 点"
        case .chatInvitation, .chatReply: nil
        }
    }

    private func resetDrag() {
        displacement = nil
        traveled = 0
    }
}

private struct CompanionBubblePlacement: Layout {
    let size: CGSize
    let head: CGRect
    let mouth: CGPoint

    private let margin: CGFloat = 8
    private let gap: CGFloat = 17

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let bubble = subviews.first else { return }
        let bubbleSize = bubble.sizeThatFits(.unspecified)
        let (frame, direction) = placement(for: bubbleSize)
        let tail = tailFrame(against: frame, direction: direction)
        bubble.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                     anchor: .topLeading, proposal: ProposedViewSize(bubbleSize))
        for (slot, facing) in zip(subviews.dropFirst(), CompanionBubbleTail.Direction.allCases) {
            let rect = facing == direction ? tail : .zero
            slot.place(at: CGPoint(x: bounds.minX + rect.minX, y: bounds.minY + rect.minY),
                       anchor: .topLeading, proposal: ProposedViewSize(rect.size))
        }
    }

    private func placement(for bubble: CGSize) -> (CGRect, CompanionBubbleTail.Direction) {
        let left = head.minX - gap - margin
        let right = size.width - margin - head.maxX - gap
        let top = head.minY - gap - margin
        let bottom = size.height - margin - head.maxY - gap
        let sideY = max(margin, min(size.height - margin - bubble.height, mouth.y - bubble.height / 2 - 8))
        let centerX = max(margin, min(size.width - margin - bubble.width, mouth.x - bubble.width / 2))

        if left >= bubble.width, left >= right {
            return (CGRect(origin: CGPoint(x: head.minX - gap - bubble.width, y: sideY), size: bubble), .right)
        }
        if right >= bubble.width {
            return (CGRect(origin: CGPoint(x: head.maxX + gap, y: sideY), size: bubble), .left)
        }
        if top >= bubble.height || (bottom < bubble.height && top >= bottom) {
            return (CGRect(origin: CGPoint(x: centerX, y: head.minY - gap - bubble.height), size: bubble), .down)
        }
        return (CGRect(origin: CGPoint(x: centerX, y: head.maxY + gap), size: bubble), .up)
    }

    private func tailFrame(against frame: CGRect, direction: CompanionBubbleTail.Direction) -> CGRect {
        let x = min(frame.maxX - 23, max(frame.minX + 23, mouth.x))
        let y = min(frame.maxY - 18, max(frame.minY + 18, mouth.y))
        switch direction {
        case .up: return CGRect(x: x - 8, y: frame.minY - 11, width: 16, height: 12)
        case .down: return CGRect(x: x - 8, y: frame.maxY - 1, width: 16, height: 12)
        case .left: return CGRect(x: frame.minX - 11, y: y - 8, width: 12, height: 16)
        case .right: return CGRect(x: frame.maxX - 1, y: y - 8, width: 12, height: 16)
        }
    }
}

private struct CompanionBubbleTail: Shape {
    enum Direction: CaseIterable { case up, down, left, right }
    let direction: Direction

    func path(in rect: CGRect) -> Path {
        guard !rect.isEmpty else { return Path() }
        let tip: CGPoint
        let base: (CGPoint, CGPoint)
        switch direction {
        case .up:
            tip = CGPoint(x: rect.midX, y: rect.minY)
            base = (CGPoint(x: rect.minX, y: rect.maxY), CGPoint(x: rect.maxX, y: rect.maxY))
        case .down:
            tip = CGPoint(x: rect.midX, y: rect.maxY)
            base = (CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY))
        case .left:
            tip = CGPoint(x: rect.minX, y: rect.midY)
            base = (CGPoint(x: rect.maxX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.maxY))
        case .right:
            tip = CGPoint(x: rect.maxX, y: rect.midY)
            base = (CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.minX, y: rect.maxY))
        }
        return Path { path in
            path.move(to: base.0)
            path.addLine(to: tip)
            path.addLine(to: base.1)
            path.closeSubpath()
        }
    }
}

struct CompanionFoodArt: View {
    let food: CompanionFood

    var body: some View {
        Image(food.artwork)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .accessibilityHidden(true)
    }
}

struct CompanionAnimatedPortrait: View {
    @Environment(CompanionStore.self) private var companion
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 15, paused: reduceMotion || scenePhase != .active)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            let reaction = companion.reaction.flatMap { $0.frame(at: context.date) }
            if companion.activeCharacter == .momo {
                CompanionMomoSprite(at: context.date, reduceMotion: reduceMotion, reaction: companion.reaction)
            } else {
                CompanionPetSprite(frame: reaction ?? (reduceMotion ? .idle : .resting(at: time)))
            }
        }
    }
}

extension CompanionReaction {
    func frame(at date: Date) -> CompanionPetFrame? {
        let elapsed = date.timeIntervalSince(startedAt)
        guard (0..<2.1).contains(elapsed) else { return nil }
        return .reacting(kind, at: elapsed)
    }
}
