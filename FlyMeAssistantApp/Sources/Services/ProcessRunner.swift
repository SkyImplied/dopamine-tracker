import Foundation

struct ProcessResult {
    let output: String
    let exitCode: Int32
}

struct ProcessFailure: LocalizedError {
    let command: String
    let exitCode: Int32
    let output: String

    var errorDescription: String? {
        let usefulOutput = output.trimmingCharacters(in: .whitespacesAndNewlines)
        if usefulOutput.isEmpty {
            return "命令执行失败（退出码 \(exitCode)）：\(command)"
        }
        return usefulOutput
    }
}

enum ProcessRunner {
    @discardableResult
    static func run(
        _ executable: String,
        arguments: [String],
        currentDirectory: URL? = nil,
        environment: [String: String] = [:],
        stream: ((String) -> Void)? = nil
    ) throws -> ProcessResult {
        let process = Process()
        let pipe = Pipe()
        let lock = NSLock()
        var collected = Data()

        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.currentDirectoryURL = currentDirectory
        process.standardOutput = pipe
        process.standardError = pipe
        if !environment.isEmpty {
            process.environment = ProcessInfo.processInfo.environment.merging(environment) { _, new in new }
        }

        pipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            lock.lock()
            collected.append(data)
            lock.unlock()
            stream?(String(decoding: data, as: UTF8.self))
        }

        do {
            try process.run()
        } catch {
            pipe.fileHandleForReading.readabilityHandler = nil
            throw error
        }
        process.waitUntilExit()
        pipe.fileHandleForReading.readabilityHandler = nil

        let remaining = pipe.fileHandleForReading.readDataToEndOfFile()
        if !remaining.isEmpty {
            lock.lock()
            collected.append(remaining)
            lock.unlock()
            stream?(String(decoding: remaining, as: UTF8.self))
        }

        let output = String(decoding: collected, as: UTF8.self)
        let result = ProcessResult(output: output, exitCode: process.terminationStatus)
        guard process.terminationStatus == 0 else {
            let renderedCommand = ([executable] + arguments).joined(separator: " ")
            throw ProcessFailure(command: renderedCommand, exitCode: process.terminationStatus, output: output)
        }
        return result
    }
}
