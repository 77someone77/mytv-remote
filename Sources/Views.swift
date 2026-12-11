import SwiftUI

let blue = Color(red: 0.2, green: 0.55, blue: 1.0)
let card = Color(white: 0.11)

struct RootView: View {
    var body: some View {
        TabView {
            ScanView().tabItem { Label("Devices", systemImage: "dot.radiowaves.left.and.right") }
            RemoteView().tabItem { Label("Remote", systemImage: "tv") }
            DiagView().tabItem { Label("Diagnostics", systemImage: "stethoscope") }
            SettingsView().tabItem { Label("Settings", systemImage: "gearshape") }
        }
        .accentColor(blue)
    }
}

struct StatusDot: View {
    @EnvironmentObject var ble: BLEManager
    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(ble.connected != nil ? Color.green : Color.red).frame(width: 10, height: 10)
            Text(ble.connected != nil ? (ble.connected?.name ?? "Connected") : "Not connected")
                .font(.footnote).foregroundColor(.gray)
        }
    }
}

// MARK: Scan + selection
struct ScanView: View {
    @EnvironmentObject var ble: BLEManager
    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 10) {
                        Text(ble.stateText).font(.footnote).foregroundColor(.gray)
                        let list = ble.devices.sorted { $0.rssi > $1.rssi }
                        ForEach(list) { d in
                            NavigationLink(destination: DeviceView(device: d)) {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(d.name).font(.headline).foregroundColor(.white)
                                        Spacer()
                                        Text("\(d.rssi) dBm").font(.caption).foregroundColor(blue)
                                    }
                                    Text(d.id.uuidString).font(.caption2).foregroundColor(.gray)
                                    if !d.adv.isEmpty { Text(d.adv).font(.caption2).foregroundColor(.gray) }
                                }
                                .padding().frame(maxWidth: .infinity, alignment: .leading)
                                .background(card).cornerRadius(14)
                            }
                        }
                        if ble.devices.isEmpty {
                            Text("No devices yet. Tap Scan. iOS only lists BLE devices that are advertising. A TV box that is not advertising will not appear.")
                                .font(.footnote).foregroundColor(.gray).padding(.top, 30)
                        }
                    }.padding()
                }
            }
            .navigationTitle("Devices")
            .navigationBarItems(trailing: Button(ble.scanning ? "Stop" : "Scan") {
                if ble.scanning { ble.stop() } else { ble.start() }
            })
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }
}

struct DeviceView: View {
    @EnvironmentObject var ble: BLEManager
    let device: BLEManager.Device
    var isConnected: Bool { ble.connected?.identifier == device.id }
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 12) {
                Text(device.name).font(.title2.bold()).foregroundColor(.white)
                Text(device.id.uuidString).font(.caption).foregroundColor(.gray)
                Text("Signal: \(device.rssi) dBm").foregroundColor(.gray)
                if !device.adv.isEmpty { Text(device.adv).font(.caption).foregroundColor(.gray) }
                Button(action: {
                    if isConnected { ble.disconnect() } else { ble.connect(device.peripheral) }
                }) {
                    Text(isConnected ? "Disconnect" : "Connect")
                        .font(.headline).frame(maxWidth: .infinity).padding()
                        .background(isConnected ? Color.red : blue).foregroundColor(.white).cornerRadius(14)
                }
                if isConnected { Text("Connected. Open the Diagnostics tab to see its services.").foregroundColor(.green).font(.footnote) }
                Spacer()
            }.padding()
        }
        .navigationBarTitle("Device", displayMode: .inline)
    }
}

// MARK: Remote
let remoteKeys = ["Power", "Up", "Down", "Left", "Right", "OK", "Back", "Home", "Menu",
                  "Vol+", "Vol-", "Mute", "Play/Pause", "Rewind", "Forward"]

struct RemoteView: View {
    @EnvironmentObject var ble: BLEManager
    @State private var msg = ""

    func key(_ name: String, _ icon: String, size: CGFloat = 64) -> some View {
        Button(action: {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            withAnimation { msg = ble.send(name) }
        }) {
            Image(systemName: icon).font(.system(size: size * 0.38, weight: .semibold))
                .foregroundColor(.white).frame(width: size, height: size)
                .background(card).clipShape(Circle())
                .overlay(Circle().stroke(blue.opacity(0.5), lineWidth: 1))
        }
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 18) {
                StatusDot()
                HStack {
                    key("Power", "power").foregroundColor(.red)
                    Spacer()
                    key("Menu", "line.3.horizontal")
                }.padding(.horizontal, 30)
                VStack(spacing: 8) {
                    key("Up", "chevron.up")
                    HStack(spacing: 8) {
                        key("Left", "chevron.left")
                        Button(action: {
                            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                            withAnimation { msg = ble.send("OK") }
                        }) {
                            Text("OK").font(.title.bold()).foregroundColor(.white)
                                .frame(width: 110, height: 110).background(blue).clipShape(Circle())
                        }
                        key("Right", "chevron.right")
                    }
                    key("Down", "chevron.down")
                }
                HStack(spacing: 40) {
                    key("Back", "arrow.uturn.backward")
                    key("Home", "house")
                    key("Mute", "speaker.slash")
                }
                HStack(spacing: 30) {
                    VStack(spacing: 10) { key("Vol+", "plus"); key("Vol-", "minus") }
                    VStack(spacing: 10) { key("Play/Pause", "playpause"); HStack { key("Rewind", "backward", size: 48); key("Forward", "forward", size: 48) } }
                }
                Text(msg).font(.footnote).foregroundColor(.gray).frame(height: 32).multilineTextAlignment(.center)
                Spacer()
            }.padding(.top, 10)
        }
    }
}

// MARK: Diagnostics
struct DiagView: View {
    @EnvironmentObject var ble: BLEManager
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    StatusDot()
                    Text(ble.stateText).font(.footnote).foregroundColor(.gray)
                    Text("Services and characteristics").font(.headline).foregroundColor(.white)
                    if ble.chars.isEmpty { Text("Nothing yet. Connect to a device first.").font(.footnote).foregroundColor(.gray) }
                    ForEach(ble.chars) { c in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Service \(c.service)").font(.caption2).foregroundColor(.gray)
                            Text("Char \(c.uuid)").font(.caption).foregroundColor(.white)
                            Text(c.props).font(.caption2).foregroundColor(c.writable ? .green : blue)
                        }.padding(10).frame(maxWidth: .infinity, alignment: .leading).background(card).cornerRadius(10)
                    }
                    Text("Log").font(.headline).foregroundColor(.white).padding(.top, 8)
                    ForEach(Array(ble.log.enumerated()), id: \.offset) { _, l in
                        Text(l).font(.system(size: 11, design: .monospaced)).foregroundColor(.gray)
                    }
                }.padding()
            }
        }
    }
}

// MARK: Settings
struct SettingsView: View {
    @EnvironmentObject var ble: BLEManager
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Write characteristic"),
                        footer: Text("Pick one only if you know your device accepts commands there. Nothing is guessed.")) {
                    let w = ble.chars.filter { $0.writable }
                    if w.isEmpty { Text("Connect to a device with writable characteristics first.").foregroundColor(.gray) }
                    Picker("Characteristic", selection: Binding(get: { ble.writeChar }, set: { ble.writeChar = $0; ble.save() })) {
                        Text("None").tag("")
                        ForEach(w) { Text($0.uuid).tag($0.id) }
                    }
                }
                Section(header: Text("Command bytes (hex, e.g. 0A FF)"),
                        footer: Text("A button does nothing until you enter the bytes your device expects.")) {
                    ForEach(remoteKeys, id: \.self) { k in
                        HStack {
                            Text(k).frame(width: 90, alignment: .leading)
                            TextField("hex", text: Binding(get: { ble.codes[k] ?? "" }, set: { ble.codes[k] = $0; ble.save() }))
                                .autocapitalization(.allCharacters).disableAutocorrection(true)
                        }
                    }
                }
            }
            .navigationTitle("Settings")
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }
}
