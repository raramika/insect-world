import SwiftUI

struct OnlineAIConsentView: View {
    let consent: OnlineAIConsentStore
    let onContinue: () -> Void
    @Environment(\.dismiss) private var dismiss

    private func copy(_ zh: String, _ en: String) -> String { AppStrings.text(zh, en) }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 38, weight: .semibold))
                    .foregroundStyle(AppTheme.bronze)
                    .accessibilityHidden(true)
                Text(copy("先征得你的同意", "Your consent comes first"))
                    .font(AppTheme.display(.title2, weight: .bold))
                    .foregroundStyle(AppTheme.ink)
                Text(copy("为了生成 AI Pro 在线讲解，本次问题、你选择的 App 语言，以及对应的内置图鉴资料会先发送到发布者服务器，再发送给 DeepSeek V4 Flash。", "To generate an AI Pro explanation, this question, your selected app language, and the matching bundled catalog record are sent to the publisher's server and then to DeepSeek V4 Flash."))
                    .foregroundStyle(.secondary)
                Label(copy("不会发送你的照片、笔记、收藏、学习进度或问答历史。", "Your photos, notes, favorites, learning progress, and question history are not sent."), systemImage: "lock.shield")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Link(destination: URL(string: "https://insect-world.xinghebit.com/privacy/")!) {
                    Label(copy("查看隐私政策", "View privacy policy"), systemImage: "safari")
                }
                Spacer(minLength: 0)
                Button {
                    consent.grant()
                    dismiss()
                    onContinue()
                } label: {
                    Text(copy("同意并继续", "Agree and continue"))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("online-ai-consent-continue")
            }
            .padding(24)
            .navigationTitle(copy("在线 AI 同意", "Online AI consent"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(copy("取消", "Cancel")) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
