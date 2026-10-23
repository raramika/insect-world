# 昆虫世界 · App Store Connect 文案

> 适用于 iOS/iPadOS 1.1.0 (4)。包含免费内容、“完整图鉴·终身版”非消耗型内购，以及 AI Pro 月/年自动续订订阅（DeepSeek 在线讲解）。
> 提交前：两档订阅商品须与本版本一同提交审核；服务器按 `ops/insect-world-ai/DEPLOYMENT.md` 配好并部署（含 `catalog.mjs`）；用 Sandbox 账户在真机走通订阅、恢复与在线讲解。

## 简体中文（zh-Hans）

**名称（30 字符内）**

昆虫世界：3D 图鉴

**副标题（30 字符内）**

63 种可交互昆虫标本

**推广文本（170 字符内）**

新版：回答几个问题就能认出眼前的虫；为每次野外观察记下时间、地点、天气和照片，点亮你的收集册。

**描述**

昆虫世界是一部为 iPhone 与 iPad 打造的互动三维昆虫图鉴。

- 观察 63 种可旋转、可缩放的 Metal 三维标本；点按结构标记认识角、翅、触角与复眼。
- 用中文名、学名或拼音检索，了解形态、食性、栖境、分布与保护状态。
- 跟随分步讲解和小测验学习，保存田野笔记与主动选择的观察照片，并导出学习档案。
- “这是什么虫？”：回答翅膀、大小、触角等看得见的问题，从 63 种里找出它，全程离线。
- 为每次野外观察记下时间、地点、天气和照片；收集册和观察时间线记录你见过的每一种。
- 无网络时继续使用内置图鉴与离线问答；订阅 AI Pro 后可获得基于内置图鉴的在线讲解。
- 在 iPad 上可并排对照两个标本。
- 在浅色纸感图鉴与深色博物馆夜景之间切换。

会员与购买

- 完整图鉴·终身版：一次购买，永久解锁全部标本、讲解与测验。
- AI Pro（月度/年度自动续订）：基于内置图鉴资料的 DeepSeek 在线讲解。订阅会在当前周期结束前 24 小时内自动续订，可随时在 Apple 账户设置中取消。
- 费用由 Apple 处理，可使用“恢复购买”在同一 Apple 账户的设备上恢复。

昆虫世界不要求登录、不含广告或分析 SDK。使用 AI Pro 在线讲解时，仅发送当前问题、App 语言和对应物种的内置图鉴资料，并在首次使用前征得你的同意。说明内容用于兴趣学习，不能替代专业鉴定、医学或农林防治建议。部分物种可在你主动点按后于浏览器打开 iNaturalist 实物图页面。

**关键词（100 字符内，逗号分隔）**

昆虫,昆虫图鉴,3D,三维,Metal,蝴蝶,甲虫,蜜蜂,自然教育,科普,生物,学习,观察

**本版本更新**

- 新增“这是什么虫？”离线检索：回答几个看得见的问题，从 63 种里找出它。
- 新增观察记录：每个物种可记录多次观察，含时间、地点、天气和照片。
- 新增收集册与观察时间线、季节日历。
- 新增 AI Pro 订阅：基于内置图鉴的在线讲解。
- 修复与改进：笔记输入、阿拉伯语排版、照片性能、VoiceOver 与多语言文案等。

## English (U.S.)

**Name**

Insect World: 3D Catalog

**Subtitle**

63 interactive insect specimens

**Promotional Text**

New: identify the insect in front of you with a few simple questions, and log every sighting with time, place, weather and photos.

**Description**

Insect World is an interactive 3D field guide for iPhone and iPad.

- Rotate, zoom, and inspect 63 native Metal specimens. Tap structure markers to study horns, wings, antennae, and compound eyes.
- Search by common name, scientific name, or pinyin, then explore morphology, diet, habitat, range, and conservation status.
- Learn through guided observation and short quizzes; keep field notes and photos you explicitly choose, then export a learning profile.
- “What insect is this?”: answer a few questions about wings, size and antennae to narrow down the 63 species, fully offline.
- Log each field sighting with time, place, weather and photos; a collection book and timeline track every species you have seen.
- Keep using the bundled catalog and local Q&A without a network connection; AI Pro adds online explanations grounded in the bundled catalog.
- On iPad, compare two specimens side by side.
- Switch between a light paper catalog and a dark museum-night theme.

Membership and purchase

- Full Catalog · Lifetime: a one-time purchase that permanently unlocks every specimen, lesson, and quiz.
- AI Pro (monthly or yearly auto-renewable subscription): DeepSeek explanations grounded in the bundled catalog. Subscriptions renew within 24 hours before the end of the current period unless cancelled in Apple Account settings.
- Payment is handled by Apple. Restore purchases on devices using the same Apple Account.

Insect World requires no account and contains no advertising or analytics SDK. AI Pro sends only your current question, app language and the matching species’ bundled catalog record, after asking for your consent the first time. Educational content is for informal learning only and is not a substitute for professional identification, medical, or pest-control advice. Selected real-photo references open in the browser only after an explicit tap.

**Keywords**

insects,3D catalog,natural history,biology,education,beetles,butterflies,field notes,learning

**What’s New**

- New “What insect is this?” offline identification key.
- New sighting log: record each observation with time, place, weather and photos.
- New collection book, sightings timeline and seasonal calendar.
- New AI Pro subscription for online explanations grounded in the bundled catalog.
- Fixes and improvements for note editing, Arabic layout, photo performance, VoiceOver and translations.

## 欧美日商店页（en-US、en-GB、ja、de-DE、fr-FR、es-ES）

逐字段文案与内购本地化见 `localizations.json`，以它为准（上面的 English (U.S.) 是旧版，保留作对照）。改完运行 `node scripts/check-appstore-metadata.mjs` 校验长度与关键词。

- 德语、法语商店页对应的 App 界面是英语，描述里已写明，避免差评“不是德语/法语”。
- 截图：英、日、西各用本语言界面截图（`LocalizedStoreScreenshotsUITests`，`TEST_RUNNER_SCREENSHOT_LANGUAGE=en|ja|es`）；en-GB、de-DE、fr-FR 用英语截图。
- 内购与订阅的显示名称、描述也要按语言补齐，否则付费墙在这些语言里回退成主语言。
- 欧盟上架需在 App Store Connect 完成数字服务法（DSA）交易者身份声明，否则欧盟商店不展示。
- 价格：订阅建议按地区定价（日本按日元整数价位，欧元区含增值税），不要只用美元自动换算。

## Review notes

- No login or account creation is required.
- Purchases in this build: non-consumable `com.xinghebit.insectworld.catalog.lifetime`, and auto-renewable `com.xinghebit.insectworld.ai.monthly` / `com.xinghebit.insectworld.ai.yearly` (AI Pro).
- Full Catalog path: Catalog tab → a locked specimen such as Ant → “Full Catalog · Lifetime”.
- AI Pro path: Ask tab → tap a suggested question → under the offline answer, “Explore AI Pro” → choose a plan. After subscribing, ask again and accept the one-time online AI consent to see an online explanation. The paywall shows term, price, auto-renewal terms, Privacy Policy and Terms of Use (Apple standard EULA).
- Use a Sandbox Apple Account to test purchases and Restore Purchases. Online explanations need a network connection; everything else works offline, and if the AI service is unavailable the app shows its local answer.
- New in 1.1: Catalog → “What insect is this?” identification key; Notes → “Log a sighting”; Catalog → Collection card → My sightings.
- The Photos picker appears only after choosing “Add observation photo” in Notes. Selected photos remain on device.
- An iNaturalist link opens only after an explicit reviewer tap and hands off to Safari; the app does not host third-party photos.
- The app supports iPhone and iPad in portrait and landscape.

## Store fields that must be owner-supplied

- **Privacy Policy URL:** `https://insect-world.xinghebit.com/privacy/`
- **Support URL:** `https://insect-world.xinghebit.com/support/`
- Age rating questionnaire, copyright holder, App Review contact, availability, and final screenshots.
- **In-App Purchases:** submit `com.xinghebit.insectworld.catalog.lifetime`, plus the two AI Pro subscriptions in one subscription group, each with display name, description, price and a review screenshot (`AppStore/Screenshots/iphone-65-ai-answer.png` shows the paywall entry).
- **Screenshots:** the AI answer screenshots may be used for this version since AI Pro is offered.

## App Privacy guidance for this release

Matches `InsectWorld/Resources/PrivacyInfo.xcprivacy`:

- **User Content → Other User Content:** collected (the AI Pro question, app language and the bundled catalog record are sent to the publisher’s server and DeepSeek). Not linked to identity, not used for tracking, purpose App Functionality.
- **Purchases → Purchase History:** collected (the App Store transaction is sent to the server to verify the AI Pro subscription; only a hashed key is kept for quotas). Not linked, not used for tracking, purpose App Functionality.
- Favorites, progress, local Q&A history, field notes, sightings and observation photos remain on device and are not collected.
