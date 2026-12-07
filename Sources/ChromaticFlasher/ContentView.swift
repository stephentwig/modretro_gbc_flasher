import SwiftUI
import UniformTypeIdentifiers

private enum Palette {
    static let ink = Color(red: 0.12, green: 0.15, blue: 0.16)
    static let muted = Color(red: 0.43, green: 0.48, blue: 0.48)
    static let green = Color(red: 0.24, green: 0.49, blue: 0.34)
    static let canvas = Color(red: 0.95, green: 0.96, blue: 0.93)
    static let line = Color(red: 0.87, green: 0.89, blue: 0.85)
}

struct ContentView: View {
    @State private var romURL: URL?
    @State private var cartClinicURL = ContentView.initialCartClinicURL
    @State private var cliPath = UserDefaults.standard.string(forKey: "chromaticCLIPath") ?? "chromatic"
    @State private var deviceState: DeviceState = .unknown
    @State private var detectedUSBPort: String?
    @State private var activity = "Connect your Chromatic and insert a compatible cartridge."
    @State private var phase = "Ready"
    @State private var progress = 0.0
    @State private var elapsed = 0
    @State private var isBusy = false
    @State private var showROMPicker = false
    @State private var showClinicPicker = false
    @State private var showFlashConfirmation = false
    @State private var task: Task<Void, Never>?
    @State private var startedAt: Date?
    @State private var errorText: String?
    @State private var showError = false

    private enum DeviceState { case unknown, checking, usbPresent, connected, disconnected }

    private static var initialCartClinicURL: URL {
        let defaults = UserDefaults.standard
        if let savedPath = defaults.string(forKey: "cartClinicPath"),
           FileManager.default.isReadableFile(atPath: savedPath) {
            return URL(fileURLWithPath: savedPath)
        }
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ChromaticFlasher/Cart Clinic.fs")
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    intro
                    deviceCard
                    romCard
                    flashCard
                    setupCard
                    footer
                }
                .padding(.horizontal, 42)
                .padding(.vertical, 32)
                .frame(maxWidth: 820)
                .frame(maxWidth: .infinity)
            }
            .background(Palette.canvas)
        }
        .background(Palette.canvas)
        .fileImporter(isPresented: $showROMPicker, allowedContentTypes: [.data], allowsMultipleSelection: false) { result in
            if case .success(let urls) = result, let url = urls.first,
               ["gb", "gbc"].contains(url.pathExtension.lowercased()) { romURL = url }
        }
        .fileImporter(isPresented: $showClinicPicker, allowedContentTypes: [.data], allowsMultipleSelection: false) { result in
            if case .success(let urls) = result, let url = urls.first {
                selectCartClinicImage(url)
            }
        }
        .alert("Flashing issue", isPresented: $showError) {
            Button("OK", role: .cancel) { }
        } message: { Text(errorText ?? "The operation could not be completed.") }
        .confirmationDialog("Erase and flash this cartridge?", isPresented: $showFlashConfirmation, titleVisibility: .visible) {
            Button("Erase and Flash", role: .destructive) { performFlash() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This writes \(romURL?.lastPathComponent ?? "the selected ROM") to the Chromatic cartridge. The existing game will be erased. A save backup is attempted first; keep the handheld connected until verification finishes.")
        }
        .onAppear(perform: initializeSetup)
        .task(id: isBusy) {
            guard isBusy else { return }
            while isBusy {
                if let startedAt { elapsed = Int(Date().timeIntervalSince(startedAt)) }
                // Progress is an estimate from observed elapsed time; the CLI's final read-back check determines success.
                let expected = max(25.0, (romSizeMB ?? 1) * 25.0)
                progress = min(0.94, Double(elapsed) / expected)
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10).fill(Palette.green).frame(width: 34, height: 34)
                Image(systemName: "gamecontroller.fill").font(.system(size: 15)).foregroundStyle(.white)
            }
            Text("CHROMATIC")
                .font(.system(size: 12, weight: .bold, design: .rounded)).tracking(2.2).foregroundStyle(Palette.ink)
            Text("/  FLASHER").font(.system(size: 12, weight: .medium, design: .rounded)).tracking(1.8).foregroundStyle(Palette.muted)
            Spacer()
            Text("MAC EDITION").font(.system(size: 10, weight: .semibold, design: .monospaced)).tracking(1).foregroundStyle(Palette.muted)
        }
        .padding(.horizontal, 36).padding(.vertical, 18)
        .background(.white)
        .overlay(alignment: .bottom) { Rectangle().fill(Palette.line).frame(height: 1) }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("A new game,\none cartridge away.")
                .font(.system(size: 34, weight: .semibold, design: .rounded)).tracking(-1.2).foregroundStyle(Palette.ink)
            Text("Choose a Game Boy ROM, connect your Chromatic, and write it to a compatible cart.")
                .font(.system(size: 14)).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var deviceCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("DEVICE", systemImage: "cable.connector")
                    .font(.system(size: 11, weight: .bold, design: .rounded)).tracking(1.3).foregroundStyle(Palette.muted)
                Spacer()
                Button(action: detectDevice) {
                    HStack(spacing: 7) {
                        if deviceState == .checking { ProgressView().controlSize(.small) }
                        else { Image(systemName: "arrow.clockwise") }
                        Text(deviceState == .checking ? "Checking…" : "Detect device")
                    }
                    .font(.system(size: 12, weight: .semibold))
                }
                .buttonStyle(.plain).foregroundStyle(Palette.green).disabled(isBusy || deviceState == .checking || !setupReady)
            }
            HStack(spacing: 13) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12).fill(deviceState == .connected ? Palette.green.opacity(0.12) : Color.black.opacity(0.035)).frame(width: 48, height: 48)
                    Image(systemName: deviceState == .connected ? "checkmark" : "gamecontroller")
                        .font(.system(size: 19, weight: .medium)).foregroundStyle(deviceState == .connected ? Palette.green : Palette.muted)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(deviceTitle).font(.system(size: 15, weight: .semibold)).foregroundStyle(Palette.ink)
                    Text(deviceSubtitle).font(.system(size: 12)).foregroundStyle(Palette.muted)
                }
                Spacer()
                Circle().fill(deviceState == .connected ? Palette.green : (deviceState == .usbPresent ? Color.orange : Color.gray.opacity(0.35))).frame(width: 8, height: 8)
            }
        }
        .padding(18).background(.white, in: RoundedRectangle(cornerRadius: 16)).overlay(RoundedRectangle(cornerRadius: 16).stroke(Palette.line, lineWidth: 1))
    }

    private var deviceTitle: String {
        switch deviceState { case .connected: return "Chromatic connected"; case .usbPresent: return "Chromatic USB interface found"; case .checking: return "Checking device and cartridge link…"; case .disconnected: return "No Chromatic USB interface found"; case .unknown: return "Device not checked" }
    }
    private var deviceSubtitle: String {
        switch deviceState {
        case .connected: return "Cart Clinic communication check passed"
        case .usbPresent: return "USB is visible at \(detectedUSBPort ?? "a serial port"), but Cart Clinic did not respond"
        case .checking: return "Running the Cart Clinic communication check"
        case .disconnected: return "No /dev/cu.usbmodem port found; check the cable and handheld"
        case .unknown: return "Power on the handheld and connect it over USB"
        }
    }

    private var romCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("GAME FILE", systemImage: "doc.zipper")
                .font(.system(size: 11, weight: .bold, design: .rounded)).tracking(1.3).foregroundStyle(Palette.muted)
            Button { showROMPicker = true } label: {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11).fill(romURL == nil ? Color.black.opacity(0.035) : Palette.green.opacity(0.11)).frame(width: 46, height: 46)
                        Image(systemName: romURL == nil ? "plus" : "doc.fill").font(.system(size: 16, weight: .semibold)).foregroundStyle(romURL == nil ? Palette.muted : Palette.green)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(romURL?.lastPathComponent ?? "Choose a .gb or .gbc file")
                            .font(.system(size: 14, weight: .semibold)).foregroundStyle(Palette.ink).lineLimit(1)
                        Text(romURL.map { "\(formattedSize($0))  ·  \($0.pathExtension.uppercased()) ROM" } ?? "Browse files on this Mac")
                            .font(.system(size: 12)).foregroundStyle(Palette.muted)
                    }
                    Spacer()
                    Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Palette.muted)
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(style: StrokeStyle(lineWidth: 1, dash: romURL == nil ? [5, 4] : [])).foregroundStyle(romURL == nil ? Palette.line : Palette.line))
            }.buttonStyle(.plain)
        }
    }

    private var flashCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("FLASH PROCESS", systemImage: "waveform.path")
                    .font(.system(size: 11, weight: .bold, design: .rounded)).tracking(1.3).foregroundStyle(Palette.muted)
                Spacer()
                Text(elapsedString).font(.system(size: 12, weight: .medium, design: .monospaced)).foregroundStyle(Palette.muted)
            }
            VStack(alignment: .leading, spacing: 9) {
                HStack { Text(phase).font(.system(size: 13, weight: .semibold)).foregroundStyle(Palette.ink); Spacer(); Text(isBusy ? "ESTIMATED" : (progress == 1 ? "VERIFIED" : "READY")).font(.system(size: 9, weight: .bold, design: .monospaced)).tracking(1).foregroundStyle(Palette.muted) }
                ProgressView(value: progress).tint(Palette.green).animation(.easeInOut(duration: 0.5), value: progress)
                Text(activity).font(.system(size: 11)).foregroundStyle(Palette.muted).lineLimit(2)
            }
            Button { showFlashConfirmation = true } label: {
                HStack(spacing: 9) {
                    if isBusy { ProgressView().controlSize(.small).tint(.white) } else { Image(systemName: "bolt.fill") }
                    Text(isBusy ? "Flashing cartridge…" : "Flash to cartridge")
                }
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                .frame(maxWidth: .infinity).frame(height: 48)
                .background(canFlash ? Palette.green : Color(red: 0.58, green: 0.65, blue: 0.59), in: RoundedRectangle(cornerRadius: 12))
            }.buttonStyle(.plain).disabled(!canFlash)
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color(red: 0.72, green: 0.48, blue: 0.17))
                Text("Flashing erases the existing game and may erase saved data on the cartridge. Keep the handheld connected until verification finishes.")
                    .foregroundStyle(Palette.muted)
            }.font(.system(size: 11)).fixedSize(horizontal: false, vertical: true)
        }
        .padding(18).background(.white, in: RoundedRectangle(cornerRadius: 16)).overlay(RoundedRectangle(cornerRadius: 16).stroke(Palette.line, lineWidth: 1))
    }

    private var setupCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("SETUP", systemImage: "checklist")
                .font(.system(size: 11, weight: .bold, design: .rounded)).tracking(1.3).foregroundStyle(Palette.muted)
            setupStatusRow("Chromatic utility", ready: cliAvailable, detail: cliAvailable ? cliPath : "Install chromatic-cli, then choose its executable")
            setupStatusRow("openFPGALoader", ready: loaderAvailable, detail: loaderAvailable ? "Ready" : "Install with Homebrew: brew install openfpgaloader")
            HStack(spacing: 12) {
                setupStatusRow("Cart Clinic image", ready: cartClinicAvailable, detail: cartClinicAvailable ? cartClinicURL.lastPathComponent : "Choose the .fs file from ModRetro Updater")
                Spacer(minLength: 4)
                Button("Choose…") { showClinicPicker = true }.font(.system(size: 11, weight: .medium)).buttonStyle(.bordered)
            }
            if !setupReady {
                Text("The app looks for the Cart Clinic image in the updater’s temporary folder and saves a copy here when it finds one.")
                    .font(.system(size: 11)).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
            }
            DisclosureGroup("Advanced settings") {
                VStack(alignment: .leading, spacing: 10) {
                    pathRow(title: "Cart Clinic image", value: cartClinicURL.path.isEmpty ? "Select .fs image" : cartClinicURL.path) { showClinicPicker = true }
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Chromatic command").font(.system(size: 11, weight: .semibold)).foregroundStyle(Palette.muted)
                        TextField("chromatic", text: $cliPath).textFieldStyle(.roundedBorder).font(.system(size: 12, design: .monospaced))
                            .onChange(of: cliPath) { value in UserDefaults.standard.set(value, forKey: "chromaticCLIPath") }
                    }
                }.padding(.top, 10)
            }.font(.system(size: 12, weight: .medium)).tint(Palette.green)
        }
        .padding(18).background(.white, in: RoundedRectangle(cornerRadius: 16)).overlay(RoundedRectangle(cornerRadius: 16).stroke(Palette.line, lineWidth: 1))
    }

    private func setupStatusRow(_ title: String, ready: Bool, detail: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: ready ? "checkmark.circle.fill" : "xmark.circle")
                .foregroundStyle(ready ? Palette.green : Color.orange)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(Palette.ink)
                Text(detail).font(.system(size: 11)).foregroundStyle(Palette.muted).lineLimit(2)
            }
            Spacer(minLength: 0)
        }
    }

    private var cliAvailable: Bool { resolveExecutable(cliPath).0 != "/usr/bin/env" }
    private var loaderAvailable: Bool { executableExists("openFPGALoader") }
    private var cartClinicAvailable: Bool { !cartClinicURL.path.isEmpty && FileManager.default.isReadableFile(atPath: cartClinicURL.path) }
    private var setupReady: Bool { cliAvailable && loaderAvailable && cartClinicAvailable }

    private func initializeSetup() {
        let defaults = UserDefaults.standard
        let savedCLI = defaults.string(forKey: "chromaticCLIPath") ?? "chromatic"
        let resolvedCLI = resolveExecutable(savedCLI)
        if resolvedCLI.0 != "/usr/bin/env" {
            cliPath = resolvedCLI.0
            defaults.set(resolvedCLI.0, forKey: "chromaticCLIPath")
        }

        if cartClinicAvailable { return }
        if let image = locateCartClinicImage() {
            let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("ChromaticFlasher", isDirectory: true)
            do {
                try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
                let savedImage = support.appendingPathComponent("Cart Clinic.fs")
                if image.standardizedFileURL != savedImage.standardizedFileURL {
                    if FileManager.default.fileExists(atPath: savedImage.path) { try FileManager.default.removeItem(at: savedImage) }
                    try FileManager.default.copyItem(at: image, to: savedImage)
                }
                cartClinicURL = savedImage
                defaults.set(savedImage.path, forKey: "cartClinicPath")
            } catch {
                cartClinicURL = image
                defaults.set(image.path, forKey: "cartClinicPath")
            }
        }
    }

    private func selectCartClinicImage(_ image: URL) {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ChromaticFlasher", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
            let savedImage = support.appendingPathComponent("Cart Clinic.fs")
            if image.standardizedFileURL != savedImage.standardizedFileURL {
                if FileManager.default.fileExists(atPath: savedImage.path) { try FileManager.default.removeItem(at: savedImage) }
                try FileManager.default.copyItem(at: image, to: savedImage)
            }
            cartClinicURL = savedImage
            UserDefaults.standard.set(savedImage.path, forKey: "cartClinicPath")
        } catch {
            cartClinicURL = image
            UserDefaults.standard.set(image.path, forKey: "cartClinicPath")
            activity = "Image selected; the app could not save a persistent copy. Keep the source file available."
        }
    }

    private func locateCartClinicImage() -> URL? {
        let fm = FileManager.default
        let tempRoot = ProcessInfo.processInfo.environment["TMPDIR"] ?? NSTemporaryDirectory()
        guard let enumerator = fm.enumerator(at: URL(fileURLWithPath: tempRoot), includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]) else { return nil }
        let candidates = enumerator.compactMap { $0 as? URL }.filter { $0.lastPathComponent.hasPrefix("cart_clinic_") && $0.pathExtension.lowercased() == "fs" }
        return candidates.max { lhs, rhs in
            let leftDate = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let rightDate = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return leftDate < rightDate
        }
    }

    private func executableExists(_ name: String) -> Bool {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return ["/opt/homebrew/bin", "/usr/local/bin", "\(home)/.local/bin", "\(home)/.cargo/bin", "/usr/bin", "/bin"]
            .contains { FileManager.default.isExecutableFile(atPath: "\($0)/\(name)") }
    }

    private func pathRow(title: String, value: String, action: @escaping () -> Void) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) { Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(Palette.muted); Text(value).font(.system(size: 12)).foregroundStyle(Palette.ink).lineLimit(1) }
            Spacer()
            Button("Choose…", action: action).font(.system(size: 11, weight: .medium)).buttonStyle(.bordered)
        }
    }

    private var footer: some View {
        HStack(spacing: 5) {
            Image(systemName: "info.circle")
            Text("Independent community tool · Compatible cartridge hardware required")
            Spacer()
            Text("v1.0").font(.system(size: 10, design: .monospaced))
        }.font(.system(size: 10)).foregroundStyle(Palette.muted).padding(.horizontal, 2)
    }

    private var canFlash: Bool { romURL != nil && deviceState == .connected && !isBusy && !cartClinicURL.path.isEmpty }
    private var elapsedString: String { String(format: "%02d:%02d", elapsed / 60, elapsed % 60) }
    private var romSizeMB: Double? { guard let romURL, let size = try? romURL.resourceValues(forKeys: [.fileSizeKey]).fileSize else { return nil }; return Double(size) / 1_000_000 }

    private func formattedSize(_ url: URL) -> String {
        guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize else { return "ROM file" }
        return ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
    }

    private func detectDevice() {
        guard !isBusy else { return }
        deviceState = .checking
        detectedUSBPort = nil
        activity = "Checking the Chromatic USB link…"
        let ports = chromaticSerialPorts()
        Task {
            do {
                let result = try await runCLI(["loopback"])
                await MainActor.run {
                    detectedUSBPort = ports.first
                    deviceState = result.status == 0 ? .connected : (ports.isEmpty ? .disconnected : .usbPresent)
                    if result.status == 0 {
                        activity = "Chromatic connection confirmed. Ready when you are."
                    } else if !result.output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        activity = String(result.output.trimmingCharacters(in: .whitespacesAndNewlines).suffix(260))
                    } else {
                        activity = "Cart Clinic check failed (exit \(result.status)). Check the CLI, Cart Clinic image, and openFPGALoader setup."
                    }
                }
            } catch {
                await MainActor.run {
                    detectedUSBPort = ports.first
                    deviceState = ports.isEmpty ? .disconnected : .usbPresent
                    activity = error.localizedDescription
                }
            }
        }
    }

    private func chromaticSerialPorts() -> [String] {
        guard let entries = try? FileManager.default.contentsOfDirectory(atPath: "/dev") else { return [] }
        return entries.filter { $0.hasPrefix("cu.usbmodem") }.sorted().map { "/dev/\($0)" }
    }

    private func performFlash() {
        guard let romURL else { return }
        guard romURL.startAccessingSecurityScopedResource() else {
            errorText = "macOS could not grant access to that ROM file. Choose it again from Files."; showError = true; return
        }
        isBusy = true; phase = "Preparing cartridge…"; progress = 0.02; elapsed = 0; startedAt = Date()
        activity = "The CLI will back up save data, erase the flash, write the ROM, and verify it."
        task = Task {
            defer { romURL.stopAccessingSecurityScopedResource() }
            do {
                let result = try await runCLI(["write-rom", romURL.path])
                await MainActor.run {
                    isBusy = false
                    if result.status == 0 {
                        progress = 1; phase = "Flash complete"; activity = "ROM written and read-back verification passed. Save backup is stored in the app’s support folder."
                    } else {
                        phase = "Flash needs attention"; activity = result.output.isEmpty ? "The flasher exited with status \(result.status)." : String(result.output.suffix(300))
                        errorText = activity; showError = true
                    }
                }
            } catch {
                await MainActor.run { isBusy = false; phase = "Flash needs attention"; activity = error.localizedDescription; errorText = error.localizedDescription; showError = true }
            }
        }
    }

    private func runCLI(_ command: [String]) async throws -> (status: Int32, output: String) {
        var args: [String] = []
        if !cartClinicURL.path.isEmpty { args += ["--cart-clinic", cartClinicURL.path] }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("ChromaticFlasher/saves", isDirectory: true)
        try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        args += ["--save-dir", support.path]
        args += command
        let (executable, prefixArguments) = resolveExecutable(cliPath)
        return try await withCheckedThrowingContinuation { continuation in
            let process = Process(); process.executableURL = URL(fileURLWithPath: executable); process.arguments = prefixArguments + args
            var environment = ProcessInfo.processInfo.environment
            let home = FileManager.default.homeDirectoryForCurrentUser.path
            environment["PATH"] = "/opt/homebrew/bin:/usr/local/bin:\(home)/.local/bin:\(home)/.cargo/bin:/usr/bin:/bin:/opt/homebrew/sbin:/usr/sbin:/sbin"
            process.environment = environment
            let output = Pipe(); process.standardOutput = output; process.standardError = output
            process.terminationHandler = { process in
                let data = output.fileHandleForReading.readDataToEndOfFile()
                let text = String(data: data, encoding: .utf8) ?? ""
                continuation.resume(returning: (process.terminationStatus, text))
            }
            do { try process.run() } catch { continuation.resume(throwing: error) }
        }
    }

    private func resolveExecutable(_ value: String) -> (String, [String]) {
        if value.contains("/") { return (value, []) }
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        for base in ["/opt/homebrew/bin", "/usr/local/bin", "\(home)/.local/bin", "\(home)/.cargo/bin", "/usr/bin", "/bin"] {
            let candidate = base + "/" + value
            if FileManager.default.isExecutableFile(atPath: candidate) { return (candidate, []) }
        }
        return ("/usr/bin/env", [value])
    }
}
