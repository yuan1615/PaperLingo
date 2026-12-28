<p align="center">
  <img src="packaging/AppIcon.iconset/icon_128x128@2x.png" width="112" alt="PaperLingo 图标">
</p>

# PaperLingo

**在 Mac 上读英文论文、精听播客、积累生词和练习口语。**

Read papers, listen to podcasts with transcripts, and practise English with a voice coach on your Mac.

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black)
![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-M%20series-blue)
![Version](https://img.shields.io/badge/version-0.4.0-blue)
[![MIT](https://img.shields.io/badge/source%20license-MIT-green)](LICENSE)

PaperLingo 将 PDF 与网页阅读、选词翻译、英文发音和间隔复习放在同一阅读空间。研究库可根据完整 PDF（OpenAI）或前三页文字（本地）整理研究动机、核心方法和实验结果，每篇用一份中文摘要建立本地检索索引。

首次安装默认使用本地服务。在「设置 → 模型服务」可分别设置翻译、摘要与生词讲解、朗读。每台 Mac 会记住自己的选择，重启后仍然生效。

[播客精听](#播客精听) · [每日练习与加练](#每日练习与加练) · [2,000 个雅思词的来源](#ielts-words) · [键盘提问与语音回答](#keyboard-practice) · [Mac 口语练习](#v040-mac-口语练习) · [模型更新](#v031-模型更新) · [PDF 摘要对照](#pdf-摘要范围) · [快速开始](#快速开始) · [使用方式](#使用方式) · [项目架构](#项目架构) · [开发指南](docs/DEVELOPMENT.md) · [离线打包](docs/DISTRIBUTION.md) · [变更记录](CHANGELOG.md)

## v0.4.0 Mac 口语练习

本版为 **v0.4.0 构建 26**。三种口语主题都支持你打字或用麦克风发言，由 OpenAI Realtime 用语音回答。只用在线口语练习时，构建并打开 App 即可，本地模型为可选安装项。

<a id="keyboard-practice"></a>

### 我打字，OpenAI 用语音回答

1. 首次使用，在「设置 → 模型服务」保存自己的 OpenAI 项目密钥。App 将密钥保存在这台 Mac 的登录钥匙串。
2. 点侧栏「口语练习」或按 `⇧⌘P`。第一次可以选 **自由对话 → 用键盘 → 开始对话**。键盘模式只打开扬声器或耳机，麦克风保持关闭。App 会记住上次选择的输入方式。

![口语练习准备页，已选择自由对话和用键盘，右下方是开始对话按钮](docs/images/speaking-keyboard-setup.png)

3. 在底部「写给教练…」输入一句英语，例如 *Could you ask me a question about my day?* 点 **发送** 或按 **`⌘↩`**。也可以点界面给出的英文开场白，改好后再发送。
4. 你的消息显示在右侧，教练的字幕随语音逐步出现在左侧。听回答时可以先写下一句，播完后发送。想马上追问时，点「打断回答」，等状态回到「轮到你打字」再发送。

![键盘对话中，右侧是学习者输入的问题，左侧显示教练的字幕，底部可打断语音回答](docs/images/speaking-keyboard-conversation.png)

两图均来自 Mac 原生界面的合成示例。往上滚动查看之前的发言时，新回复会保留当前阅读位置。点「回到最新」可继续跟随，输入框始终在底部。

### 选择练习主题

| 主题 | 怎样开始 | 一句示例 |
| --- | --- | --- |
| **论文讨论** | 从材料栏选择论文，或在研究库点「聊这篇」。「查看或更换」可预览摘要和覆盖范围。只有标题时，可以在阅读空间选中具体段落，点「… → 用这段原文练口语」。 | *Could you explain the main finding?* |
| **生词练习** | 从材料栏选一个词，或在生词本点「… → 练习用这个词说英语」。教练可以结合词义、已保存的原句和你造的句子进行练习。 | *Can I use “baseline” in this sentence?* |
| **自由对话** | 直接开始，自己定话题，或请教练先提问。 | *I have a presentation tomorrow. Can we practise the opening?* |

想练开口时，在准备页选「用麦克风」并点「开始对话」，首次使用时允许麦克风访问。看到「轮到你说」即可开口，底部可以静音，教练说话时也可以直接插话。

开始论文讨论时，教练收到的是准备页预览的材料，例如摘要或选中的原文段落。对话中，点顶部主题菜单可以换题。要添加另一篇论文或词条，在材料入口预览后点「将这份材料带入当前对话」。要切换键盘和麦克风，点「结束对话 → 新对话」重新选择。

### 复盘与保存表达

点「结束对话」后，在「本次对话」里找到自己想留的一句话，点「保存这句」。也可以点「生成表达建议」，将最近最多 12 段自己的发言交给 OpenAI，获得最多 3 条修改建议，再「编辑并保存」。收藏可在「已保存表达」查看，关联论文的句子也能从论文详情回看。练过的生词可在复盘时自评并更新复习进度。

实时练习使用 `gpt-realtime-2.1-mini`，需要联网，按 OpenAI API 用量计费。键盘模式发送已提交的文字和选中的材料，麦克风模式还会发送通话音频。离开练习页会断开连接。App 在内存中处理本场音频与完整对话记录，主动保存的表达写入本地研究库。可选的文字复盘另按 API 用量计费。

## v0.3.1 模型更新

| 在线功能 | v0.3.0 | v0.3.1 |
| --- | --- | --- |
| 选区翻译、生词语境讲解 | `gpt-4.1-mini` | `gpt-6-luna` |
| 研究库论文摘要 | `gpt-4.1-mini` | `gpt-6.2-sol` |
| 英文朗读 | `gpt-4o-mini-tts`（Speech API） | `gpt-realtime-2.1-mini`（Realtime API），按段发送文字并接收音频 |

本地模式继续使用 TranslateGemma 4B 翻译、Qwen3.6 27B 整理摘要和讲解生词，朗读可选 OmniVoice 或 macOS 系统语音。

### PDF 摘要范围

| 对照项 | OpenAI 全文摘要 | 本地前三页摘要 |
| --- | --- | --- |
| 模型读到什么 | 完整的原始 PDF，包括正文、图表和附录。文件中已有的批注和元数据也会随文件发送 | PDF 前三个物理页面中可提取的文字。封面和空白页也算一页，少于三页时读取现有页面 |
| 实验结果从哪里来 | 优先从实验章节和表格提取数据集、指标、比较对象和数值 | 只整理开头明确报告的结果。如果数值只出现在第 4 页或之后，摘要会注明开头未提供具体评测数值 |
| 使用条件 | 联网，PDF 须可打开且小于 50 MB。页面图像和文字计入 API 输入用量 | 安装本地研究模型，前三页须有可提取的正文。可离线生成 |

两种模式都生成一句话概括、研究动机、核心方法和实验结果，并建议分类与标签。研究库标明摘要的阅读范围。本地检索模型就绪后，每篇论文只用这份中文摘要建立一个向量索引。导入的是网页正文时，两种模式都取已保存正文的前 15,000 个字符。

切换到 OpenAI 后，原有的前三页摘要仍可查看和检索。要升级某一篇，在「研究库」打开论文并点击发送完整 PDF 生成摘要。要批量升级，使用顶部「＋」菜单，菜单会列出本次要发送的文件数量。只有主动开始生成才会上传。单独点击「更新摘要检索索引」只读取已保存的摘要。

## 功能

| 功能 | 行为 |
| --- | --- |
| 论文阅读 | 导入本地 PDF 或 HTTP(S) 链接，保留 PDF 图表、公式与双栏版式；保存阅读位置 |
| [播客精听](#播客精听) | 导入 Apple 播客单集，使用本机字幕或 OpenAI 转录。在 Mac 上逐句对齐英文原声，播放时自动高亮，点时间戳回听、选词查译或导出 Markdown |
| 选词与选句翻译 | 选区旁弹出翻译、朗读和更多操作，译文就地显示；保留所在句、论文来源与页码 |
| 朗读 | OmniVoice 私人参考音色、macOS 系统语音或 OpenAI 内置音色。支持分段、慢速、固定音色并清理数字引用与重复缩写 |
| 渐进朗读 | 长文本分段推理，首段完成即返回并播放，后续片段按序进入队列 |
| 专注阅读 | 左右面板独立隐藏，浮动工具栏自动收起，播放器不推移正文 |
| 个人词库 | 查询频率、原句高亮和来源跳转。Qwen3.6 或 OpenAI 生成简短语境讲解并保存在 Mac，可一键批量补全未处理词条 |
| 每日复习 | 在认词或听力模式下混合练习雅思词汇和个人论文词汇。常规一组 20 张（8 张雅思、12 张个人），完成后还可继续加练 |
| 口语练习 | 围绕论文、生词或自由话题打字或说话，听教练回答、看实时字幕，结束后保存表达 |
| 本地提醒 | 默认北京时间 20:30，可在设置调整；通知提供认词 / 听力入口 |
| 研究库 | 默认展示摘要；筛选与排序收进弹出面板，文献资料、分类、收藏及阅读状态按需编辑 |
| 个人笔记 | 想法、疑问、待办、复现记录；选区摘录与页码；Markdown 源码编辑与导出 |
| 中文摘要 | 在线读取完整 PDF 文件，本地读取前三页文字。固定整理研究动机、核心方法和实验结果 |
| 文献检索 | 每篇一个中文摘要向量，中英跨语言检索与本地重排；标题、资料、个人笔记另支持关键词检索 |

## 环境要求

- **Apple Silicon（M 系列）Mac，macOS 14 或更高版本**；当前完整模型安装与打包脚本面向 arm64。
- v0.2 全部模型建议 **32 GB 或以上统一内存**；目标设备为 M2 Pro / 32 GB。只使用 v0.1 翻译与语音功能可采用 16 GB 或以上配置。
- 首次从源码安装全部模型建议预留 **40 GB 或以上磁盘空间**；研究与重排模型共约 19.3 GB。同时保留运行环境、离线副本和 DMG 时需要更多空间，打包脚本会预检。
- 从源码构建需要 Xcode Command Line Tools（Swift 5.9+）和 `python3`；模型安装脚本会另外下载独立 Python 3.11.17。
- 首次下载模型和导入网页需要联网；本地 PDF、翻译、发音与复习可离线使用。

## 快速开始

<a id="openai-setup"></a>

### 配置 OpenAI（可选）

1. 在希望计费用量的 OpenAI 项目创建 API Key。已获赠额度的用户可先在对应 API 组织核对余额。[项目密钥](https://platform.openai.com/api-keys) · [用量](https://platform.openai.com/usage)
2. 在 PaperLingo 的「设置 → 模型服务」粘贴密钥，点击「保存密钥」。保存时只写入这台 Mac 的登录钥匙串。
3. 分别选择服务，也可以混合使用。首次使用可选中一个英文词点击「翻译」，或点击「试听一句英文」。这两个操作在对应服务选择 OpenAI 时会产生 API 用量。

在线翻译发送选中的词、短语或句子。生词讲解发送词条和附近的原句，批量补全时逐条处理。朗读分段发送清理后的文字，使用 OpenAI 内置音色，默认 Marin。论文摘要的发送范围见上方对照表。[OpenAI 模型目录](https://developers.openai.com/api/docs/models) · [文件输入与用量](https://developers.openai.com/api/docs/guides/file-inputs)

本地向量检索与重排可独立安装。只使用上述在线功能时，源码构建完即可打开 App。密钥可在设置中替换或从本机移除，服务端撤销需在 OpenAI 项目操作。

### 从源码运行

先安装 [Xcode Command Line Tools](https://developer.apple.com/xcode/resources/)，并确认 `swift --version` 与 `python3 --version` 可用。**只用播客精听**时，运行到 `bash scripts/build-app.sh` 即可，接着按[安装本地对齐模型](#podcast-alignment)准备播客专用环境。

```bash
git clone https://github.com/yuan1615/PaperLingo.git
cd PaperLingo

# 构建原生 macOS app，不下载模型
bash scripts/build-app.sh

# 可选，安装本地翻译、朗读模型及项目内运行环境
bash scripts/setup-local.sh

# 可选，安装播客英文逐句对齐模型，约 360 MiB
python3 engine/install_alignment.py

# 可选，安装研究与重排模型，共约 19.3 GB，支持中断后重新运行
python3 engine/install_research.py
python3 engine/install_reranker.py

# 打开 app，在设置中检查基础引擎与研究模型是否就绪
open dist/PaperLingo.app
```

下载中断后可以重新执行安装脚本，已有缓存和下载片段会复用。运行环境位于项目 `.runtime/`，不替换系统 Python。模型未安装时也能导入、阅读论文，并选择系统语音体验朗读。

亦可双击项目根目录的 `启动 PaperLingo.command`、`安装本地模型.command` 和 `安装研究模型.command`。开发版 app 依赖当前项目的 `.runtime/`；移动项目后请重新构建。

### 安装完整离线包

当前单独分发的完整离线包仍为 **v0.2.3**，不含 后续版本的阅读、复习、参考声音与在线服务更新，文件名为 `PaperLingo-0.2.3-macOS-arm64-offline.dmg`，约 **25.01 GB**。它包含 Python、Ollama，以及翻译、语音、论文摘要、向量检索和重排模型，无需开发工具或再次下载模型。双击 DMG，把 app 拖到「应用程序」，复制完成后推出镜像，再从「应用程序」启动。完整研究功能建议 32 GB 或以上内存，安装时预留至少 60 GB 磁盘空间。自行构建请参阅 [离线打包指南](docs/DISTRIBUTION.md)。

镜像超过 4 GB，传输用的移动硬盘或 U 盘请使用 APFS / exFAT，或通过 AirDrop、局域网传输。此前的 v0.1 离线包不含研究模型。GitHub Release 仍提供源码与说明，不托管这个完整模型镜像。

当前离线包采用 ad-hoc 签名，未做 Apple Developer ID 公证。首次若被 macOS 拦截，请按 [安装与迁移说明](packaging/INSTALL-zh.txt) 在「隐私与安全性」中允许打开。仓库的源码 ZIP 不是可直接安装的 app。

## 使用方式

1. 导入 PDF 或论文链接。arXiv 摘要链接会自动获取对应 PDF。
2. 在正文选中单词、短语或句子，松开鼠标后在选区旁点击「翻译」或「朗读」，译文直接显示在弹层中。更多菜单提供慢速、翻译所在句和保存笔记；成功翻译的单词与短语自动进入词库，句子通过「加入复习」保存。原文和译文可独立滚动到末尾；滚动正文、拖动滚动条或调整窗口会保留结果。点击别处或按 Esc 收起弹层，专注模式也可使用。
3. 阅读时收起侧栏或进入专注模式，浮动播放器支持暂停、继续、收起和停止。
4. 打开「生词本」，尚无讲解的词条显示查阅时的译文。补全后，词条列表和搜索会使用结合论文原句生成的「本句词义」。本地模式会为当前展开的单词或短语生成「本句词义 / 结合原句 / 用法提示」。已有讲解直接显示，可取消或重新生成。点击「一键补全」可串行处理整个生词本中尚无有效讲解的单词和短语，不受搜索或筛选影响，自动跳过已有讲解和整句。界面显示成功、失败与总进度；本地模式下单项失败继续下一项，在线批量遇错即停，再次点击只补未完成项。取消或离开生词本会停止任务并保留已完成结果。新原句或提示词版本变化会使旧讲解失效。
5. 打开「今日练习」，选「认词」回想词义，或选「听力」先听发音，再点「揭晓答案」。个人词汇显示论文原句，雅思词汇显示中文释义、用法与搭配、英文例句和句译。点「朗读原句」或「朗读例句」可听完整上下文，目标词在句中高亮，长句可滚动查看。用「忘记 / 模糊 / 记住 / 轻松」评分后进入下一张卡片。
6. 在设置中授权 macOS 通知，调整每日复习时间、音色和语速。
7. 打开「研究库」默认查看论文摘要，顶部提供搜索、筛选与导入。详情的「资料」与更多菜单可编辑研究方向、保留理由和阅读状态；「笔记」独立保存个人记录。读原文时用 `⇧⌘N` 把当前选区与页码附入笔记。
8. 点击详情中的摘要生成按钮。在线 PDF 按全文整理，本地 PDF 使用前三页，网页使用开头文字。摘要固定包含研究动机、核心方法和实验结果；可采用建议分类与标签，个人笔记独立保留。
9. 本地检索模型就绪时，摘要生成后会建立一个中文摘要向量。输入关键词立即搜索，或点击「按意思查找」，例如“多语言零样本语音合成”。未生成摘要的论文暂只参与关键词检索。

本地模型一次生成固定结构的摘要，完成后卸载，再加载小型向量模型。整理期间仍可阅读、写笔记、按关键词检索和使用系统语音。[摘要提示词](Sources/PaperCore/PaperSummary.swift)

本地词语讲解复用已有 Qwen3.6 27B，不新增模型下载。关闭思考模式，约 100–180 字，长原句只取选词附近最多约 1,200 字符。讲解让位于翻译、朗读、论文整理和语义检索，单次模型请求最多 45 秒。连续批量处理复用已加载模型，完成、取消或被前台任务打断时卸载；仍在生词本时，被打断的批量任务在前台空闲后继续。进入今日练习不触发新讲解。首次升级到数据库 schema 5 会先保存一致备份，再增加独立讲解缓存，不重写词条翻译、查阅次数或评分。

### 播客精听

**只想听原声或看已有字幕，无需 API Key。** 首次导入需联网。导入后可离线播放，并阅读已经保存在 Mac 上的文字。

1. **导入单集。** 在 Apple 播客中分享具体的一集，复制带有 `i=` 单集编号的链接。打开侧栏「播客精听」（`⇧⌘B`），粘贴链接并点「导入单集」。也可用「导入链接」（`⇧⌘O`）。节目主页缺少单集编号，请从单集的分享菜单复制链接。
2. **收听和回放。** 在「我的播客」切换单集。可拖动进度条、前后跳 15 秒或以 0.75–2 倍速播放，进度自动保存。用「章节」跳到指定话题，点每句左侧的时间从该句回听。
3. **边听边读。** 如果 Mac 上有这集可读取的 Apple 播客字幕，可直接选择「本机字幕」。需要生成文章时，按下方步骤转录。两份文字都可用时，可随时在「本机字幕」与「OpenAI」之间切换。
4. **积累生词。** 选中单词、短语或句子即可翻译或朗读。成功查译的单词和短语自动进入生词本，整句可点「加入复习」。在生词本点「回到播客 →」可定位到原声片段。
5. **导出文章。** 点右上角「… → 导出文章…」，把当前选中的文字版本保存为 Markdown，包含单集标题、原链接、文字来源和带时间的分段。转录过程中也能导出已完成的部分，完整文章请等转录结束后再导出。

#### 逐句对齐、自动高亮与回听

打开已有转录的单集，按播放即可。如果有两种文字来源，选择「OpenAI」。正文按句分行，每句左侧都有时间戳。**旧转录无需重新生成**，逐句对齐在 Mac 上完成，不会再次上传音频或产生转录费用。

| 想做什么 | 怎么操作 |
| --- | --- |
| 边听边读 | 当前句以浅绿色高亮。暂停时保留当前句，继续播放或拖动进度条时，高亮随播放位置变化。 |
| 回听一句 | 点该句左侧的时间戳，从这句话开始向后播放。想再听一次就再点同一个时间戳。 |
| 翻看上下文 | 「跟随」默认开启，当前句快离开视野时自动滚动。手动滚动可暂时停止跟随，点定位按钮回到当前句并恢复跟随。关掉「跟随」仍会高亮。 |
| 暂停或继续校准 | 「对齐中」显示已完成的段数。点击可暂停，之后点「校准时间」继续。已完成的段会保存在本机。 |

安装模型后，打开旧单集或完成一段新转录时，PaperLingo 会用原声校准每句的起止时间，保留原文和 Markdown 导出的段落结构。**逐句同步**表示已有转录已校准。未装模型或校准尚未完成时，未处理的段会按词数估算时间，仍可播放和回听。选择「本机字幕」时沿用字幕时间，一条字幕里有多句时在该条内估算句界。

<a id="podcast-alignment"></a>

#### 安装本地对齐模型

适用于 **v0.4.0 构建 26 及以上**。首次联网下载 [Wav2Vec2 Base 960h 英文模型](https://huggingface.co/facebook/wav2vec2-base-960h)（权重约 360 MiB），安装脚本自动校验 SHA-256。下载中断可重跑同一条命令。完成后可离线对齐已有的英文转录，无需 API Key。

**从源码构建的 App**　先按[从源码运行](#从源码运行)构建 App。在仓库根目录执行以下命令。已运行过 `bash scripts/setup-local.sh` 的用户只需执行最后一行。

```bash
# 仅首次搭建播客专用环境时运行，需要已安装 Python 3.11
python3.11 -m venv .runtime/venv
.runtime/venv/bin/python -m pip install torch==2.8.0 torchaudio==2.8.0 safetensors numpy

# 下载到 .runtime/models/wav2vec2-base-960h/model.safetensors
python3 engine/install_alignment.py
```

**自带 Python 运行环境的新版离线 App**　如果尚未安装对齐权重，请在对应版本的源码根目录执行以下命令。模型写入当前用户的应用数据目录，无需修改已签名的 App。旧版 v0.2.3 离线包需先升级应用。

```bash
python3 engine/install_alignment.py "$HOME/Library/Application Support/PaperLingo/Engine"
```

**确认生效**　完全退出再打开 PaperLingo，进入「播客精听」并打开已有英文转录的单集。选择「OpenAI」后，工具栏会显示「对齐中」或「逐句同步」。若一直显示「估算时间」，请检查运行环境和模型是否装在当前 App 对应的目录。

#### 用 OpenAI 转录为文章

在「设置 → 模型服务」中[保存 OpenAI API Key](#openai-setup)，回到单集点「转录为文章」。PaperLingo 根据节目章节划分音频，长章节再按约 5 分钟一段拆分，尽量在停顿处切开。每段识别后立即保存，正文按自然句分段排版。中断后点「继续转录」，跳过已保存的片段。

**发送范围与费用**　单独导入不会启动转录。点击转录后，App 将分段音频及可用的节目名、单集标题和章节标题发给 OpenAI 的 `gpt-transcribe`，按 API 用量计费。选区翻译和朗读沿用各自在「模型服务」中的设置。[OpenAI 文件转录说明](https://developers.openai.com/api/docs/guides/speech-to-text/)

**音频来源与清理**　App 优先读取 Apple 播客已下载到这台 Mac 的单集音频。若本机没有可用副本，需有发布方提供的公开 HTTPS 音频地址，单集下载上限为 512 MB。点「… → 移除本机副本…」会将 PaperLingo 保存的该集音频和文字移到废纸篓，保留 Apple 播客中的原件和已另存的 Markdown。

**导入时仍显示上一集？** 等待播放器标题切换到新单集后再点播放。如果导入失败，输入框会保留原链接，方便重试。旧版本遇到 Apple 将分享链接跳转到单集正式页面时可能提示连接失败，升级到构建 25 后可直接重试原链接。

### 每日练习与加练

「今日练习」的认词和听力共用同一组卡片。两边词量充足时，**40% 来自内置雅思词库，60% 来自你的个人论文词汇**。每组按 5 张一段排列，每段的 2 张雅思卡和 3 张个人卡随机穿插。页面顶部显示本组实际抽到的两类词数。

| 练习方式 | 两类词都充足时 | 抽词与评分 |
| --- | --- | --- |
| 今日计划 | 每组 20 张，8 张雅思、12 张个人 | 每类优先复习到期词。遗忘多、常查或逾期的个人词更容易抽到。每天最多将 8 个首次正式评分的雅思词加入间隔复习 |
| 计划完成后加练 | 每组 10 张，4 张雅思、6 张个人 | 点「开始加练」或「再练一组」，优先抽上一组未出现的词。评分计入今日练习量，保留已安排的复习时间 |

某一类词不足时，由另一类补足。例如，生词本里只有 5 个不同的词，一组 20 张就会抽到 5 张个人卡和 15 张雅思卡。尚未收藏论文词汇也可以直接练雅思。同一个词每组只出现一次，两库重合时优先保留个人卡，沿用你的论文原句和学习记录。提前练习未到期词，或遇到超出当日新词名额的雅思词时，评分只计入练习量。正式复习中选「忘记」会安排 10 分钟后再复习。

每组结束后，若还有到期词或今日雅思新词名额，点「继续复习」。当天切换页面再回来会保留当前词条、顺序和揭晓状态。切换认词或听力会隐藏答案并保留当前词条。点击「换一组」重新抽取，跨日或重启 App 后按当天的计划组题。

<a id="ielts-words"></a>

### 2,000 个雅思词的来源

**词条和教学内容**来自「词光 · Word Atlas」的 7,298 词雅思备考库。PaperLingo 为每个入选词保留中文释义、常用搭配、用法提示及一组英汉例句，随 App 离线提供。上游用 AI 编写教学文本并进行自动校验，尚未逐条人工审校。Word Atlas contributors 按 CC BY 4.0 授权。[固定版本词库](https://github.com/designfuchen/word-atlas/blob/a0116273219cd826303d0c2e5f485b3b342fb878/data/word-atlas.json) · [教学内容授权](https://github.com/designfuchen/word-atlas/blob/a0116273219cd826303d0c2e5f485b3b342fb878/CONTENT_LICENSE.md)

**选词依据**是 NGSL 1.2 扩展表中的通用英语词频。候选词按 CEFR 等级分别依标准频率指数（SFI）排序，选取 B1 级 650 词、B2 级 950 词和 C1 级 400 词，共 2,000 词。“常见”指通用英语语料中的使用频率。PaperLingo 的选编词库采用 CC BY-SA 4.0。[NGSL 词频来源](https://www.newgeneralservicelist.com/new-general-service-list) · [筛选方法与许可](Resources/IELTS/SOURCES.md) · [查看全部词条](Resources/IELTS/words.json)

自定义声音素材与逐字文本放在忽略的 `.runtime/voice-prompts/` 中，构建时随本机 app 携带，不上传 GitHub。可在 **设置 → 模型服务 → 发音人** 选择素材并试听；切换会停止当前播放与待合成片段，下一次朗读使用新声音，无需重启引擎。选择会在退出 App、重启和模型调度后保留；升级时沿用上次使用的编号，没有有效编号时固定选择清单第一项。单词与长文所有片段都使用选中的参考声音。未配置素材的源码构建继续使用模型的美式/英式声音设计模式；系统语音独立使用 macOS 音色。口音与性别需素材标签确认。

朗读只处理一份播放副本：省略 `[2]`、`[2, 4–6]` 等数字引用，以及紧接英文全称的重复括号缩写，如 `large language models (LLMs)`；独立选中的缩写、实验条件、普通说明、特殊 token 和可识别的数组/公式语境保留。排版换行合并为空格，修复断词、软连字符和常见 PDF 连字，保留常见复合词中的连字符。生词与原句显示也使用排版修复；旧词条按需从保存的来源页或网页恢复完整原句，过程不重写历史学习记录。

### 快捷键

| 快捷键 | 操作 |
| --- | --- |
| `⌘O` | 导入 PDF |
| `⇧⌘O` | 导入论文、网页或 Apple 播客单集链接 |
| `⇧⌘B` | 打开播客精听 |
| `⇧⌘F` | 进入 / 退出专注阅读 |
| `Esc` | 先收起选区弹层；无弹层时退出专注阅读 |
| `⌥⌘S` | 显示 / 收起论文库 |
| `⌥⌘I` | 显示 / 收起学习助手 |
| `⌘L` | 朗读选区 |
| `⌘.` | 停止播放 |
| `⇧⌘K` | 打开研究库 |
| `⇧⌘P` | 打开口语练习 |
| `⌘↩` | 在键盘对话中发送当前输入 |
| `⇧⌘N` | 为当前论文新建笔记并附入选区 |
| `⌘S` | 在笔记编辑器中保存 |

## 项目架构

```mermaid
flowchart TD
    Reader[SwiftUI / AppKit 阅读空间] --> PDF[PDFKit / 网页正文]
    Reader --> Store[PaperCore / SQLite 词库与复习]
    Podcast[播客精听 / 本机音频与字幕] --> Store
    Podcast --> Transcription[可选 OpenAI / 分段转录]
    Transcription --> Alignment[本地 Wav2Vec2 / 英文逐句对齐]
    Alignment --> Playback[逐句高亮与时间戳回听]
    Reader --> Cloud[可选 OpenAI / 翻译、词语讲解、朗读]
    Store --> Practice[口语练习 / 键盘或麦克风输入]
    Practice <--> Realtime[OpenAI Realtime / 语音回复与字幕]
    Library --> CloudSummary[可选 OpenAI / PDF 全文或网页开头]
    CloudSummary --> Retrieval
    Reader --> Translator[Ollama / TranslateGemma 4B]
    Reader --> Speech[Python HTTP Bridge / OmniVoice]
    Speech --> Audio[分段 WAV / 有序播放队列]
    Store --> Review[认词 / 听力 / macOS 本地提醒]
    Reader --> Library[研究库 / 个人笔记 / SQLite FTS5]
    Library --> Opening[只读取 PDF 前三页 / 网页开头]
    Opening --> Digest[Qwen3.6 27B Q4 / 一次生成三部分中文摘要]
    Digest --> Retrieval[每篇一个中文摘要向量 / Qwen3 Embedding 0.6B]
    Retrieval --> Reranker[Qwen3 Reranker 0.6B / 论文相关性复核]
```

- **界面**：SwiftUI + AppKit；PDFKit 展示论文，NSTextView 展示提取后的网页正文。
- **学习数据**：SQLite 保存论文元信息、词条、查询与复习事件；透明的规则式间隔算法，尚未使用 FSRS。
- **翻译**：URLSession → `127.0.0.1:11434` → Ollama `translategemma:4b`（Q4_K_M）。
- **语音**：URLSession → `127.0.0.1:8765` → OmniVoice 0.2.1 / PyTorch MPS。推理串行执行，客户端播放与下一段推理并行。
- **分段协议**：`POST /speak/stream` 输出 NDJSON，依次返回 `start → audio → … → done`；支持取消与片段缓存。
- **研究模型**：Ollama `qwen3.6:27b-q4_K_M`，16K 上下文、关闭思考、一次请求返回固定 JSON；包含一句话回顾、研究动机、核心方法、实验结果及建议分类标签。异常长的前三页会明确报错，不默默截断输入。
- **论文索引**：`qwen3-embedding:0.6b`，每篇一个向量，输入严格为中文摘要的一句话回顾与三部分正文。原文、标题、分类、标签和个人笔记均不加入向量。笔记或文献资料修改不使向量失效；摘要变动才重建。旧版摘要需重新生成。
- **相关性复核**：摘要向量与摘要关键词召回融合后，以本机 `Qwen3-Reranker-0.6B` 重排并过滤弱相关论文；摘要未涵盖的细节可能检索不到，可直接打开论文核对。

本地 OmniVoice 首段上限 120 字符，后续每段上限 160 字符，单次最长 12,000 字符。分段缩短开始聆听的等待；模型首次加载、机器负载和文本长度仍会影响延迟，片段之间可能出现等待。

```text
Sources/
  PaperLingo/             原生界面、阅读器、音频与模型进程管理
  PaperCore/              数据库、文本规则、复习算法、运行时路径
  CSQLite/                SQLite 系统模块
engine/                   OmniVoice HTTP 服务、下载与诊断工具
engine/tests/             无需模型的 Python 回归检查
Tests/PaperCoreTests/     可独立运行的 Swift 核心检查
scripts/                  构建、环境安装与离线打包
packaging/                图标、Info.plist、安装说明及第三方许可
docs/                     产品设计、开发、分发与验收记录
.github/                  未启用的 CI 示例、Issue 表单与 PR 模板
```

## 数据与隐私

| 内容 | 位置 |
| --- | --- |
| 论文、词库、查询与复习记录 | `~/Library/Application Support/PaperLingo/` |
| 播客音频、字幕、转录文章与逐句时间戳 | `~/Library/Application Support/PaperLingo/Podcasts/`，导出的 Markdown 另存到你选择的位置 |
| OpenAI API Key | 这台 Mac 的登录钥匙串，禁止同步 |
| 开发版模型、Python、日志和音频缓存 | 项目 `.runtime/` |
| 离线安装版模型与运行环境 | `PaperLingo.app/Contents/Resources/Runtime/` |
| 离线安装版可写日志、缓存与另装的播客对齐模型 | `~/Library/Application Support/PaperLingo/Engine/` |

从源码开发时，请将私人导出文件保存在仓库外或已忽略的 `Podcasts/` 目录。其他目录中的 Markdown 仍可被 Git 跟踪。

本地模式在 Mac 上推理。启用某项在线服务后，App 通过 HTTPS 或加密 WebSocket 直接请求 `api.openai.com`，拒绝重定向。在线生词讲解需要点击生成或批量补全。在线请求失败时显示原因，由用户决定是否重试或切换服务。

密钥只用于请求鉴权，存放在禁止同步的钥匙串项目中。学习数据库、导出文件、引擎日志和分发包均不写入密钥。在线 PDF 摘要会随一次请求内联发送原文件，统一使用 `paper.pdf` 作为传输文件名。文件自带的内容和元数据也会发送。单独保存在研究库的个人笔记、档案以及私人参考音频留在 Mac。打开研究库或切换服务不会触发上传，旧的开头摘要保留至主动重新生成。文本请求设置 `store: false`。服务端的滥用监测日志仍受 OpenAI 的数据保留规则约束。[OpenAI 数据控制说明](https://developers.openai.com/api/docs/guides/your-data)

首次升级 v0.2.2 会先用 SQLite 在线备份 API 保存一致数据库到 `Backups/library-before-v0.2.2-*.sqlite`，再以事务清理旧实验台账、核对记录、全文缓存和旧向量。原论文、词库、复习记录、阅读位置与个人笔记保留；历史摘要可查看，需重新生成才能进入新向量索引。升级备份供恢复旧数据使用，不参与新功能。旧版 app 不应打开新版数据库。

数据库从 schema 6 升级到 7 时，先备份到 `Backups/library-before-ielts-*.sqlite`，再单独保存雅思词的掌握度、遗忘次数及复习时间。2,000 张雅思卡片的文本随 App 分发，个人生词本仍保留你从阅读中积累的词条。

迁移前先在两台电脑退出 App，再复制完整用户数据目录。可以跳过 `Engine/` 缓存，存在的 SQLite `-wal` / `-shm` 辅助文件须一并保留。新机已有资料时先备份。JSON 导出版本为 7，包含个人词库和已生成的词语讲解、文献档案、个人笔记、已保存口语表达、最新摘要及雅思学习进度。完整迁移（包括 PDF、历史日志与向量）请复制数据目录，当前仅支持导出 JSON。

## 开发与验证

以下检查无需下载模型：

```bash
swift run --disable-sandbox PaperCoreChecks
python3 -m unittest discover -s engine/tests -v
bash scripts/build-app.sh
```

仓库附带 [macOS CI 模板](.github/ci.example.yml)，启用方法见开发指南。检查不下载权重，也不把模型质量测试当作已通过。本地三页摘要与索引的验收见 [v0.2.2 验收记录](docs/VERIFICATION_V0.2.2.md)；历史结果见 [v0.2.1](docs/VERIFICATION_V0.2.1.md)、[v0.2](docs/VERIFICATION_V0.2.md) 和 [v0.1](docs/VERIFICATION.md)。

环境变量、真实模型诊断和代码约定见 [开发指南](docs/DEVELOPMENT.md)。完整 app / DMG 的构建、签名和分发方式见 [离线打包指南](docs/DISTRIBUTION.md)。

## 当前边界

- 播客转录中的人名、术语和多人重叠发言可能有误。逐句对齐针对英文，遇到抢话、长音乐段或转录漏字时可能偏早或偏晚。
- 本地划选与本地摘要需要 PDF 文字层。OpenAI 全文摘要可以读页面图像与表格，效果受清晰度和模型上下文上限影响。关键数值请对照 PDF 核实。
- 网页提取适用于静态正文；登录墙、反爬或动态网页可先由浏览器打印为 PDF。
- 三页摘要刻意省略后文细节；AI 可能误解作者主张，重要结论、数值与限定条件应回到原文核对。
- 翻译与发音可能有误，孤立学术术语需结合原论文核对。
- 通知受 macOS 授权、休眠与专注模式影响；未来 30 天的提醒会在打开或学习后重新安排。
- 尚无跨设备同步、口语评分、全篇自动翻译、OCR 或个人模型训练。

## 参与贡献

欢迎通过 [Issues](https://github.com/yuan1615/PaperLingo/issues) 报告问题或提出建议，提交代码前请阅读 [CONTRIBUTING.md](CONTRIBUTING.md)。安全问题请按 [SECURITY.md](SECURITY.md) 私下报告。

[产品与交互设计](docs/PRODUCT.md) · [变更记录](CHANGELOG.md) · [源码 MIT 许可证](LICENSE)

## 许可与致谢

**PaperLingo 自有源码采用 [MIT License](LICENSE)**。这不改变第三方代码、模型权重、音频 tokenizer 或依赖的许可证，也不授予模型的额外商用权利。

| 组件 | 上游与许可 |
| --- | --- |
| OmniVoice 代码 | [k2-fsa/OmniVoice](https://github.com/k2-fsa/OmniVoice)，Apache-2.0 |
| OmniVoice 权重 | [模型卡](https://huggingface.co/k2-fsa/OmniVoice)，CC-BY-NC；当前完整模型包面向个人非商业学习 |
| TranslateGemma 4B | [Google / Ollama](https://ollama.com/library/translategemma)，Gemma Terms of Use 与 Prohibited Use Policy |
| Higgs Audio V2 tokenizer | Boson AI 社区许可，随 OmniVoice 快照分发 |
| Ollama | [ollama/ollama](https://github.com/ollama/ollama)，MIT |
| Qwen3.6 27B | [Qwen 官方模型卡](https://huggingface.co/Qwen/Qwen3.6-27B)，Apache-2.0；Ollama Q4_K_M |
| Qwen3 Embedding 0.6B | [Qwen 官方模型卡](https://huggingface.co/Qwen/Qwen3-Embedding-0.6B)，Apache-2.0 |
| Qwen3 Reranker 0.6B | [Qwen 官方模型卡](https://huggingface.co/Qwen/Qwen3-Reranker-0.6B)，Apache-2.0；本机相关性复核 |
| 雅思练习词库 | Word Atlas contributors 的教学内容使用 CC BY 4.0。NGSL 词频表和 PaperLingo 选编的词库使用 CC BY-SA 4.0。[来源与许可](Resources/IELTS/SOURCES.md) |

详细归属、固定模型版本和随包许可见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 与 [packaging/third-party/](packaging/third-party/)。感谢上述项目的作者和维护者。
