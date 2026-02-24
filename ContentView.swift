import SwiftUI
import AppKit

// MARK: - RsyncRunner

@MainActor
class RsyncRunner: ObservableObject {
    @Published var output: String = ""
    @Published var isRunning: Bool = false
    @Published var exitCode: Int32? = nil

    private var process: Process?

    func run(source: String, destination: String, options: RsyncOptions) {
        guard !isRunning else { return }

        output = ""
        exitCode = nil
        isRunning = true

        let args = buildArgs(source: source, destination: destination, options: options)

        Task.detached(priority: .userInitiated) { [weak self] in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/rsync")
            process.arguments = args

            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe

            await MainActor.run { self?.process = process }

            let handle = pipe.fileHandleForReading
            handle.readabilityHandler = { fileHandle in
                let data = fileHandle.availableData
                if let str = String(data: data, encoding: .utf8), !str.isEmpty {
                    Task { @MainActor in
                        self?.output += str
                    }
                }
            }

            do {
                try process.run()
                process.waitUntilExit()
                handle.readabilityHandler = nil

                let remaining = try handle.readToEnd()
                if let data = remaining, let str = String(data: data, encoding: .utf8), !str.isEmpty {
                    await MainActor.run { self?.output += str }
                }

                let code = process.terminationStatus
                await MainActor.run {
                    self?.exitCode = code
                    self?.isRunning = false
                    self?.process = nil
                }
            } catch {
                await MainActor.run {
                    self?.output += "\n[Error launching rsync: \(error.localizedDescription)]\n"
                    self?.isRunning = false
                    self?.process = nil
                }
            }
        }
    }

    func cancel() {
        process?.terminate()
    }

    private func buildArgs(source: String, destination: String, options: RsyncOptions) -> [String] {
        var args: [String] = []

        args.append("--progress")
        args.append("--human-readable")

        if options.archiveMode  { args.append("--archive") }
        if options.verbose      { args.append("--verbose") }
        if options.deleteExtra  { args.append("--delete") }
        if options.dryRun       { args.append("--dry-run") }
        if options.compress     { args.append("--compress") }
        if options.checksum     { args.append("--checksum") }
        if options.excludeHidden { args.append("--exclude=.*") }

        if !options.customFlags.trimmingCharacters(in: .whitespaces).isEmpty {
            let extras = options.customFlags
                .split(separator: " ", omittingEmptySubsequences: true)
                .map(String.init)
            args.append(contentsOf: extras)
        }

        var src = source
        if !src.hasSuffix("/") { src += "/" }

        args.append(src)
        args.append(destination)

        return args
    }
}

// MARK: - Options Model

struct RsyncOptions {
    var archiveMode: Bool = true
    var verbose: Bool = true
    var deleteExtra: Bool = false
    var dryRun: Bool = false
    var compress: Bool = false
    var checksum: Bool = false
    var excludeHidden: Bool = false
    var customFlags: String = ""
}

// MARK: - ContentView

struct ContentView: View {
    @StateObject private var runner = RsyncRunner()

    @State private var sourcePath: String = ""
    @State private var destinationPath: String = ""
    @State private var options = RsyncOptions()

    private var canRun: Bool {
        !sourcePath.isEmpty && !destinationPath.isEmpty && !runner.isRunning
    }

    var body: some View {
        VStack(spacing: 0) {
            headerView
            Divider()
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 20) {
                    folderSection
                    optionsSection
                    Spacer()
                    actionButtons
                }
                .padding(20)
                .frame(width: 280)
                Divider()
                outputPanel
            }
        }
        .background(Color(NSColor.windowBackgroundColor))
    }

    private var headerView: some View {
        HStack {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.system(size: 22, weight: .medium))
                .foregroundColor(.accentColor)
            VStack(alignment: .leading, spacing: 1) {
                Text("RsyncGUI")
                    .font(.headline)
                Text("File Synchronization")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
            if runner.isRunning {
                HStack(spacing: 6) {
                    ProgressView().scaleEffect(0.7).frame(width: 16, height: 16)
                    Text("Syncing…").font(.caption).foregroundColor(.secondary)
                }
            } else if let code = runner.exitCode {
                HStack(spacing: 4) {
                    Image(systemName: code == 0 ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundColor(code == 0 ? .green : .red)
                    Text(code == 0 ? "Completed" : "Failed (exit \(code))")
                        .font(.caption)
                        .foregroundColor(code == 0 ? .green : .red)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    private var folderSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Folders", systemImage: "folder.fill")
                .font(.subheadline.bold())
                .foregroundColor(.secondary)
            FolderPickerRow(label: "Source", placeholder: "Select source folder…", path: $sourcePath)
            FolderPickerRow(label: "Destination", placeholder: "Select destination folder…", path: $destinationPath)
        }
    }

    private var optionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Options", systemImage: "slider.horizontal.3")
                .font(.subheadline.bold())
                .foregroundColor(.secondary)
            OptionToggle(label: "Archive mode (-a)", description: "Preserves permissions, timestamps, symlinks", value: $options.archiveMode)
            OptionToggle(label: "Verbose (-v)", description: "Show detailed file list", value: $options.verbose)
            OptionToggle(label: "Delete extra files", description: "Remove files not in source", value: $options.deleteExtra, isDestructive: true)
            OptionToggle(label: "Dry run (-n)", description: "Simulate without copying", value: $options.dryRun, isWarning: true)
            OptionToggle(label: "Compress (-z)", description: "Compress data during transfer", value: $options.compress)
            OptionToggle(label: "Checksum (-c)", description: "Use checksum instead of timestamp", value: $options.checksum)
            OptionToggle(label: "Exclude hidden files", description: "Skip files starting with '.'", value: $options.excludeHidden)
            VStack(alignment: .leading, spacing: 4) {
                Text("Extra flags").font(.caption).foregroundColor(.secondary)
                TextField("e.g. --exclude=*.log", text: $options.customFlags)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.caption, design: .monospaced))
                    .disabled(runner.isRunning)
            }
        }
    }

    private var actionButtons: some View {
        VStack(spacing: 8) {
            if options.dryRun {
                Label("Dry run — no files will be modified", systemImage: "info.circle")
                    .font(.caption).foregroundColor(.orange)
            }
            if options.deleteExtra {
                Label("Delete is ON — extra destination files will be removed", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundColor(.red).multilineTextAlignment(.center)
            }
            HStack(spacing: 8) {
                Button(action: { runner.cancel() }) {
                    Label("Cancel", systemImage: "stop.circle").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(!runner.isRunning)

                Button(action: { runner.run(source: sourcePath, destination: destinationPath, options: options) }) {
                    Label(options.dryRun ? "Simulate" : "Sync",
                          systemImage: options.dryRun ? "play.circle.fill" : "arrow.triangle.2.circlepath.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!canRun)
                .keyboardShortcut(.return, modifiers: .command)
            }
        }
    }

    private var outputPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Label("Output", systemImage: "terminal")
                    .font(.subheadline.bold()).foregroundColor(.secondary)
                Spacer()
                Button(action: { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(runner.output, forType: .string) }) {
                    Label("Copy", systemImage: "doc.on.doc").font(.caption)
                }
                .buttonStyle(.borderless).disabled(runner.output.isEmpty)
                Button(action: { runner.output = ""; runner.exitCode = nil }) {
                    Label("Clear", systemImage: "trash").font(.caption)
                }
                .buttonStyle(.borderless).disabled(runner.output.isEmpty)
            }
            .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 8)

            if runner.output.isEmpty {
                VStack {
                    Spacer()
                    Image(systemName: "terminal").font(.system(size: 36)).foregroundColor(.secondary.opacity(0.4))
                    Text("Output will appear here").font(.callout).foregroundColor(.secondary.opacity(0.6)).padding(.top, 8)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        Text(runner.output)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundColor(.primary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .id("bottom")
                    }
                    .background(Color(NSColor.textBackgroundColor).opacity(0.5))
                    .onChange(of: runner.output) { _ in
                        withAnimation { proxy.scrollTo("bottom", anchor: .bottom) }
                    }
                }
            }
        }
    }
}

// MARK: - FolderPickerRow

struct FolderPickerRow: View {
    let label: String
    let placeholder: String
    @Binding var path: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption).foregroundColor(.secondary)
            HStack(spacing: 6) {
                TextField(placeholder, text: $path)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.caption, design: .monospaced))
                    .truncationMode(.middle)
                Button(action: pick) {
                    Image(systemName: "folder.badge.plus").foregroundColor(.accentColor)
                }
                .buttonStyle(.borderless)
                .help("Choose \(label.lowercased()) folder")
            }
        }
    }

    private func pick() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.title = "Choose \(label) Folder"
        panel.prompt = "Select"
        if panel.runModal() == .OK {
            path = panel.url?.path ?? path
        }
    }
}

// MARK: - OptionToggle

struct OptionToggle: View {
    let label: String
    let description: String
    @Binding var value: Bool
    var isDestructive: Bool = false
    var isWarning: Bool = false

    var body: some View {
        Toggle(isOn: $value) {
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.callout)
                    .foregroundColor(isDestructive && value ? .red : isWarning && value ? .orange : .primary)
                Text(description).font(.caption2).foregroundColor(.secondary)
            }
        }
        .toggleStyle(.checkbox)
    }
}
