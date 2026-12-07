import SwiftUI

struct AboutView: View {
    @Bindable var model: AppModel
    @Environment(\.dismiss) private var dismiss

    private func copy(_ zh: String, _ en: String) -> String { AppStrings.text(zh, en) }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 14) {
                        Image("AppIconPreview")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 84, height: 84)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .accessibilityHidden(true)
                        Text(copy("昆虫世界", "Insect World"))
                            .font(.title2.bold())
                        Text(copy("版本 \(version) · 63 种昆虫 · 14 个目", "Version \(version) · 63 insects · 14 orders"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }

                Section(copy("内容说明", "Content note")) {
                    Label {
                        Text(copy("图鉴讲解由 AI 撰写，尚未经昆虫学文献或专业人士逐条核校，不适合作为学术或教学引用来源。", "Catalog explanations are AI-written and have not been checked item by item against entomology literature or by specialists. Do not use them as academic or teaching citations."))
                    } icon: {
                        Image(systemName: "exclamationmark.bubble")
                            .foregroundStyle(.orange)
                    }
                }

                Section(copy("会员与购买", "Membership & Purchases")) {
                    Button {
                        dismiss()
                        DispatchQueue.main.async { model.showPaywall(.catalog) }
                    } label: {
                        Label(copy("解锁完整图鉴", "Unlock full catalog"), systemImage: "cube.transparent")
                    }
                    .accessibilityIdentifier("show-catalog-paywall")

                    if InsectWorldReleaseFeatures.aiSubscriptionsEnabled {
                        Button {
                            dismiss()
                            DispatchQueue.main.async { model.showPaywall(.ai) }
                        } label: {
                            Label(copy("了解 AI Pro", "Explore AI Pro"), systemImage: "sparkles")
                        }
                        .accessibilityIdentifier("show-ai-paywall")
                    }
                }

                Section(copy("隐私", "Privacy")) {
                    NavigationLink {
                        PrivacyPolicyView(model: model)
                    } label: {
                        Label(copy("隐私说明", "Privacy policy"), systemImage: "hand.raised")
                    }
                    .accessibilityIdentifier("privacy-policy")
                }

                Section(copy("语言", "Language")) {
                    Picker(copy("语言", "Language"), selection: $model.language) {
                        ForEach(AppLanguage.allCases) { language in
                            Text(language.displayName).tag(language)
                        }
                    }
                    Text(copy("界面支持简体中文、繁体中文、英语、日语、韩语、西班牙语、阿拉伯语、法语和德语。图鉴资料缺少对应译文时使用英语。", "The interface supports Simplified Chinese, Traditional Chinese, English, Japanese, Korean, Spanish, Arabic, French, and German. Catalog entries use English when no matching translation is available."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section(copy("支持", "Support")) {
                    Link(destination: URL(string: "https://insect-world.xinghebit.com/support/")!) {
                        Label(copy("帮助与支持", "Help & Support"), systemImage: "questionmark.circle")
                    }
                    .accessibilityIdentifier("online-support")
                    Link(destination: URL(string: "https://insect-world.xinghebit.com/")!) {
                        Label(copy("访问官方网站", "Visit official website"), systemImage: "safari")
                    }
                }

                Section(copy("法律信息", "Legal")) {
                    NavigationLink(copy("软件许可", "Software license")) {
                        LicenseView()
                    }
                }

                Section(SisterAppCatalog.sectionTitle()) {
                    ForEach(SisterAppCatalog.featured) { app in
                        Button {
                            StoreProductPresenter.shared.present(app)
                        } label: {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(app.displayName())
                                        .foregroundStyle(Color.primary)
                                    Text(app.tagline())
                                        .font(.footnote)
                                        .foregroundStyle(Color.secondary)
                                }
                            } icon: {
                                Image(systemName: app.symbol)
                            }
                        }
                        .accessibilityIdentifier("more-apps-\(app.id)")
                    }
                }
            }
            .navigationTitle(copy("关于", "About"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(copy("完成", "Done")) { dismiss() }
                }
            }
        }
    }
}

private struct PrivacyPolicyView: View {
    @Bindable var model: AppModel
    private func copy(_ zh: String, _ en: String) -> String { AppStrings.text(zh, en) }

    var body: some View {
        List {
            Section(copy("我们不收集什么", "What we do not collect")) {
                Label(copy("App 不要求账号、不含广告或分析 SDK，也不会跟踪用户。", "The app requires no account, contains no advertising or analytics SDK, and does not track you."), systemImage: "hand.raised.fill")
            }

            // 本版不提供在线 AI：隐私页只讲实际发生的事。审核会拿它对照 App 隐私标签
            // （未收集数据），写着「会发送到 DeepSeek」就是自相矛盾。
            if InsectWorldReleaseFeatures.aiSubscriptionsEnabled {
                Section(copy("在线 AI 讲解", "Online AI explanations")) {
                    Label(copy("仅当你在“问答”中提交以自动匹配或你选择的内置物种为依据的问题时，问题文本、App 语言和该物种的内置图鉴资料会发送到发布者服务器，再由 DeepSeek V4 Flash 生成讲解。", "Only when you submit an Ask question grounded in an automatically matched or user-selected bundled species are the question text, app language, and that species' bundled catalog record sent to the publisher's server and then to DeepSeek V4 Flash."), systemImage: "sparkles")
                    Label(copy("收藏、学习进度、问答历史、田野笔记和观察照片不会随请求发送；在线服务不可用时自动显示本地回答。", "Favorites, learning progress, question history, field notes, and observation photos are not included. A local answer is shown automatically when the online service is unavailable."), systemImage: "lock.shield")
                    Label(copy("为确认 AI Pro 订阅有效，Apple 签名的交易凭证会发送到发布者服务器校验；服务器只保存其哈希值用于用量配额，不用于识别或追踪你。", "To confirm your AI Pro subscription, the Apple-signed transaction is sent to the publisher’s server for verification; the server keeps only a hash of it for usage limits and does not use it to identify or track you."), systemImage: "checkmark.shield")
                    if model.onlineAIConsent.hasConsented {
                        Button(role: .destructive) {
                            model.onlineAIConsent.withdraw()
                        } label: {
                            Label(copy("撤回在线 AI 同意", "Withdraw online AI consent"), systemImage: "xmark.shield")
                        }
                        .accessibilityIdentifier("withdraw-online-ai-consent")
                    }
                }
            } else {
                Section(copy("问答", "Q&A")) {
                    Label(copy("问答在设备上离线完成，问题不会发送到任何服务器。", "Q&A runs offline on this device; your questions are never sent to a server."), systemImage: "wifi.slash")
                }
            }

            Section(copy("保留在设备上的内容", "Content kept on your device")) {
                Label(copy("收藏、学习进度、问答记录和田野笔记仅保存在此设备。", "Favorites, learning progress, question history, and field notes remain on this device only."), systemImage: "internaldrive")
                Label(copy("你从系统照片选择器导入的观察照片会被复制到此设备的 App 存储中；App 不会浏览未被你选中的照片。", "Observation photos you choose through the system picker are copied into this app’s on-device storage. The app does not browse photos you have not selected."), systemImage: "photo.on.rectangle")
            }

            Section(copy("你的控制权", "Your controls")) {
                Label(copy("你可以在“笔记”中删除单张观察照片、清空单个物种笔记，或通过 iOS 删除 App 及其本地数据。", "In Notes, you can delete an observation photo or clear a specimen note. You can also remove the app and its local data through iOS."), systemImage: "trash")
                Label(copy("导出的笔记和学习档案由你通过系统分享面板自行选择发送位置。", "You choose where exported notes and learning profiles go through the system share sheet."), systemImage: "square.and.arrow.up")
            }

            Section(copy("外部网站", "External websites")) {
                Label(copy("仅当你主动点按“在 iNaturalist 上看实物图”时，App 才会在浏览器打开对应的 iNaturalist 物种页。该网站的数据处理受其自身政策约束。", "Only when you choose “See real photos on iNaturalist” does the app open the matching iNaturalist species page in your browser. That website handles data under its own policy."), systemImage: "safari")
            }

            Section {
                Link(destination: URL(string: "https://insect-world.xinghebit.com/privacy/")!) {
                    Label(copy("查看在线隐私政策", "View online privacy policy"), systemImage: "safari")
                }
                .accessibilityIdentifier("online-privacy-policy")
            } footer: {
                Text(copy("在线版本用于 App Store 产品页；应与本页说明保持一致。", "The online version is for the App Store product page and should remain consistent with this summary."))
            }
        }
        .navigationTitle(copy("隐私说明", "Privacy policy"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct LicenseView: View {
    var body: some View {
        ScrollView {
            Text(Self.text)
                .font(.system(.footnote, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .navigationTitle(AppStrings.text("软件许可", "Software license"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private static let text = """
    MIT License

    Copyright (c) 2026 xr843

    Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

    The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

    THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
    """
}
