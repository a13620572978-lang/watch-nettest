import SwiftUI

struct SettingsView: View {
    @AppStorage("pingToken") private var pingToken: String = ""

    var body: some View {
        Form {
            Section("测试凭证") {
                TextField("ping token", text: $pingToken)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Text("仅用于 /ping 测试，不写入代码、不随请求外传。")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }
            Section("说明") {
                Text("连续测试默认每轮 60 秒，仅前台运行；保留最近 100 轮。")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("设置")
    }
}
