import SwiftUI

struct ContentView: View {
    @StateObject private var band = BandManager()
    @State private var copied = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 16) {
                VStack(spacing: 8) {
                    Image(systemName: band.isAuth ? "checkmark.circle.fill" : (band.isConnected ? "arrow.triangle.2.circlepath.circle.fill" : "antenna.radiowaves.left.and.right.slash"))
                        .font(.system(size: 42))
                        .foregroundColor(band.isAuth ? .green : (band.isConnected ? .orange : .gray))
                    Text(band.statusText).font(.headline).multilineTextAlignment(.center)
                    if !band.isConnected {
                        Button("Pindai Ulang") { band.startScan() }.font(.caption).buttonStyle(.bordered)
                    }
                }
                .padding().frame(maxWidth: .infinity).background(Color(.secondarySystemBackground)).cornerRadius(12)
                
                HStack(spacing: 12) {
                    VStack {
                        Text(band.lastBPM > 0 ? "\(band.lastBPM) BPM" : "--").font(.headline.bold()).foregroundColor(.red)
                        Text("Heart Rate").font(.caption2).foregroundColor(.secondary)
                    }.frame(maxWidth: .infinity).padding(.vertical, 10).background(Color(.secondarySystemBackground)).cornerRadius(10)
                    
                    VStack {
                        Text(band.lastSteps > 0 ? "\(band.lastSteps)" : "--").font(.headline.bold()).foregroundColor(.orange)
                        Text("Langkah").font(.caption2).foregroundColor(.secondary)
                    }.frame(maxWidth: .infinity).padding(.vertical, 10).background(Color(.secondarySystemBackground)).cornerRadius(10)
                    
                    VStack {
                        Text("\(band.savedCount)").font(.headline.bold()).foregroundColor(.blue)
                        Text("Tersimpan").font(.caption2).foregroundColor(.secondary)
                    }.frame(maxWidth: .infinity).padding(.vertical, 10).background(Color(.secondarySystemBackground)).cornerRadius(10)
                }
                
                VStack(spacing: 10) {
                    Button(action: { band.syncAll() }) {
                        Label("Sinkronkan Waktu & Health", systemImage: "arrow.triangle.2.circlepath").frame(maxWidth: .infinity)
                    }.buttonStyle(.borderedProminent).disabled(!band.isAuth)
                    
                    HStack(spacing: 10) {
                        Button("Atur Jam") { band.syncTime() }.buttonStyle(.bordered).disabled(!band.isAuth)
                        Button("Getar Band") { band.findBand() }.buttonStyle(.bordered).disabled(!band.isAuth)
                    }
                }
                
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Log BLE (TX / RX)").font(.caption.bold()).foregroundColor(.secondary)
                        Spacer()
                        Button(copied ? "Tersalin!" : "Salin") {
                            UIPasteboard.general.string = band.logText
                            copied = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
                        }.font(.caption2)
                        Button("Hapus") { band.logText = "" }.font(.caption2).foregroundColor(.red)
                    }
                    ScrollView {
                        Text(band.logText.isEmpty ? "Menunggu koneksi..." : band.logText)
                            .font(.system(size: 11, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(8).background(Color.black.opacity(0.06)).cornerRadius(8)
                }
            }
            .padding().navigationTitle("Realink").navigationBarTitleDisplayMode(.inline)
        }
    }
}
