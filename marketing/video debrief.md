# 光桌（LightTable）推广视频分镜脚本 & Blender Python 实现规范

## 1. 项目基础参数 (Project Specs)
- **应用名称**：光桌 / LightTable（iPhone & macOS 本地相册管理应用）
- **视频总时长**：48 秒（精准 24 小节 / 96 拍 @ 120 BPM）
- **帧率 (FPS)**：60 fps（总计 2880 帧；预览阶段支持 `frame_step=3` 的 720p 20fps 快速样片）
- **分辨率**：1920×1080（终版）/ 1280×720（预览）
- **节奏参考**：120 BPM（每拍 0.5 秒 = 30 帧，所有镜头切点、文案入场与风格硬切均对齐 30/60 帧拍点；各功能展示间留有 1–2 拍自然呼吸间隔，每段文案停留 2.5–5.3 秒确保从容阅读；当前阶段先不配乐）
- **渲染引擎**：Blender 4.2+ / 5.x EEVEE（当前环境为 Blender 5.3.1，Metal GPU 加速，开启光线追踪阴影、AO、景深 DOF 与 AgX 色彩管理）
- **核心视觉与空间规范（全片统一）**：
  - **一镜到底 3D 连续运镜**：从开头灰暗局促的 2D 网格，通过大半径圆弧绕行平滑切入温暖通透的 3D 物理光桌走廊。
  - **纵向 +Y 时间轴走廊**：时间轴从镜头脚下笔直向远方（`+Y`）延伸，与镜头推进方向平行。
  - **贴合 App UI 的时间轴设计**：桌面按时间单位铺设**深浅双色相间条带**（`#1A1612` 与 `#241F1A` + 细分割线），琥珀金主刻度（`#E09A45`）、暖米白日期标签（`#F3EFE4`）以及灰褐小时子刻度（`06 / 12 / 18`）**全部统一排在时间轴右侧**。
  - **直立拍立得与直立文案**：所有落地后的拍立得卡片均保持**直立（`rot_x = 90°`）面朝镜头**，按自然不规则节奏错落排布在时间轴两侧（允许留白空日、允许单日多组照片堆、不同横向车道错开）；所有 3D 场景文案同样直立面朝镜头，固定在上方/主体旁安全区，并在入场瞬间点亮周围**柔和径向暖色/冷色背光光晕** + iOS 微弹入，第一时间引导视线。
  - **iOS 风格动效曲线**：全片镜头与物体位移统一采用快启慢收的 iOS 三阶贝塞尔曲线（默认 `cubic-bezier(0.16, 1.0, 0.30, 1.0)`），拍立得白框与贴纸弹入采用 `BACK` 轻弹性曲线，杜绝拖沓的默认缓动。
- **多语言支持**：支持通过 `config.py` 中的 `LANG = "zh" | "en"` 或命令行 `--lang zh|en` 一键切换中/英文版本。

---

## 2. 节奏总览表 (Timeline Overview)

| 镜号 | 时间轴 | 帧区间 (60fps) | 核心内容 | 3D 主文案 (ZH / EN) | 状态 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Shot 01** | 00:00 – 00:07 | 0 – 420 | 2D 痛点：满屏照片缩入并排的 iPhone 相册与 macOS 访达网格，降饱和冷灰（文案停留 3.0s） | 几万张照片，不该被困在冰冷的网格里 / Tens of thousands of photos don't belong trapped in a cold grid. | 已实现 |
| **Shot 02** | 00:07 – 00:16 | 420 – 960 | 大半径圆弧向右下绕行自然移出窗口 + 破框套拍立得白框 + 落入纵向双色时间轴两侧直立堆叠 | 把回忆，铺回桌面 · 光桌 LightTable / Spread your memories across the table · LightTable | 已实现 |
| **Shot 03** | 00:16 – 00:24 | 960 – 1440 | 纵向走廊无级缩放（双色条带与直立堆叠纵向聚合/舒展）+ 独立 2.25s 节日贴纸弹出拍段 | 无级缩放时间轴 · 从这一刻，一滑穿梭数年 / Fluid, zoomable timeline · Glide from hours to years in a single gesture. | 已实现 |
| **Shot 04** | 00:24 – 00:34 | 1440 – 2040 | 直立 Batch 切封面 + 35° 微弧形展开（浅景深虚化）+ 绕竖直轴优雅翻面展示 EXIF（停留 2.5s+） | 翻开背面 · 铭记每一次快门与坐标 / Flip it over · Every shutter, lens, and place—preserved. | 已实现 |
| **Shot 05** | 00:34 – 00:42 | 2040 – 2520 | 紧凑三图拼贴入半透明手机框 + 锚点固定、4 种精选质感画布（每 60 帧 = 2 拍）踩点硬切 | 多种质感画布，随心切换 / Tactile styles, switched at will | 已实现 |
| **Shot 06** | 00:42 – 00:48 | 2520 – 2880 | 两张直立拍立得精准对齐 `app_icon.png` 逆时针倾角并无缝叠化为官方 Icon + iPhone & macOS 与 App Store 图标 | 光桌 LightTable · 流光于桌，岁影成帧 / LightTable · Where your moments gather again. | 已实现 |

---

## 3. 分镜详细拆解 (Shot-by-Shot Breakdown)

### Shot 01：痛点引入 (00:00 – 00:05.25 | Frames 0 – 315)
- **画面描述**：
  - `0 – 52 帧`：一张色彩饱满的窗景风景照片满屏开场，带极微弱呼吸感。
  - `52 – 160 帧`：照片以 iOS 快启慢收曲线迅速缩小，精准落入左右并排的 **iPhone 相册网格（18 张）** 与 **macOS 访达文件夹（24 张）** 缩略图界面中（共 42 张独立卡片）。
  - `130 – 315 帧`：镜头继续缓慢拉远，整体饱和度抽离为沉闷冷灰（`Saturation: 1.0 → 0.15`），凸显被困在密集网格里的压迫感；纯白微发光文案浮现在冷灰网格正中后利落淡出。
- **3D 运镜**：纯垂直顶视/正视（长焦 `85mm` 消除透视畸变，100% 纯 2D 观感），沿 Z 轴拉远（`Z: 3.35m → 21.8m`）。
- **3D 场景文案**：
  - **ZH**：Title `几万张照片` / Subtitle `不该被困在冰冷的网格里`
  - **EN**：Title `Tens of thousands of photos` / Subtitle `Don't belong trapped in a cold grid.`
- **Blender Python (`bpy`) 实现要点**：
  - iPhone 与 macOS Finder 底图由 `prepare_assets.py` 程序化生成纯净、中英分离的高清 PNG，平铺在 `Z = 0`，**不做人工透明度淡出**，留待 Shot 02 通过镜头圆弧绕行自然移出画面。
  - 42 张缩略图均为独立双层拍立得对象，开场时白框缩放隐藏在照片背后（`scale = 0.001`）。

---

### Shot 02：大半径圆弧转场与纵向光桌走廊展开 (00:05.25 – 00:13 | Frames 315 – 780)
- **画面描述**：
  - `315 – 425 帧`：镜头沿**大半径圆弧（距 Finder 约 19m）向右下绕行**并平滑变焦（`85mm → 52mm → 35mm`），保持与窗口的舒适距离避免照片贴脸过大；iPhone 与 Finder 自然从左下方移出画外。与此同时，42 张照片复色跃起并在空中以 `BACK` 弹性弹开暖米白拍立得相纸边框。
  - `355 – 455 帧`：下方无缝深胡桃木光桌与**贴合 App UI 的纵向 +Y 双色相间时间轴**从镜头脚下笔直向远方延伸（日期与 `06 / 12 / 18` 子刻度统一排在右侧）；飞出的拍立得划出优雅弧线，以**直立姿态（`rot_x = 90°`）面朝镜头**落回时间轴两侧，形成不规则的自然堆叠（含留白空日与单日多组错落照片堆）。
  - `425 – 780 帧`：镜头平行于纵向时间轴沿 `+Y` 缓慢平稳前推，直立主副文案悬浮在走廊上方安全区随镜轻微视差前行。
- **3D 运镜**：`85mm / 0°` 顶视 → 大半径圆弧向右下绕行（`52mm / 40°`）→ 落位纵向走廊轴线（`35mm / 84°`）→ 沿 `+Y` 平行缓慢推进。
- **3D 场景文案**（直立面朝镜头，位于走廊上方安全区）：
  - **ZH**：Title `把回忆，铺回桌面` / Subtitle `光桌 · LightTable`
  - **EN**：Title `Spread your memories across the table` / Subtitle `LightTable`
- **Blender Python (`bpy`) 实现要点**：
  - `create_polaroid_card()` 生成 `0.002m` 厚度 + 圆角 Bevel 的暖米白相纸框（`#F3EFE4`）与内嵌照片面；落地后 `rot_x = 90°`，同堆卡片沿 `+Y` 前后错层（`+0.028m`）并带随机微倾角（`lean ∈ [-0.08, 0.08]`）与轻度向中轴内扣（`±6°`）。
  - 光桌桌面使用程序化无缝胡桃木纹节点材质，叠加交替深浅日条带与右侧统一刻度。

---

### Shot 03：纵向无级缩放时间轴与节日贴纸 (00:13 – 00:20 | Frames 780 – 1200)
- **画面描述**：
  - 承接 Shot 02 末尾镜头沿 `+Y` 纵向走廊推进的姿态，画面继续沿时间轴流畅穿行并演示**纵向无级缩放**：
    - 右侧时间尺度标签流畅切换（ZH：`小时 → 日 → 周 → 月 → 年`；EN：`Hours → Days → Weeks → Months → Years`）后再平滑缩回日视图。
    - 尺度拉大（向年视图压缩）时，双色时间条带沿 `+Y` 方向收拢，相邻的直立照片堆如磁铁般沿走廊纵向自动聚合为更厚的一摞；放回日视图时再平滑舒展散开。
  - 镜头掠过节日节点时，一枚精致的透明 PNG 节日贴纸（ZH：`中秋` / `秋分`；EN：`Christmas` / `Autumn Equinox`，取自 `assets/holidays/`）以 `BACK` Q 弹动画贴到对应直立拍立得堆的右上角。
- **3D 运镜**：沿 `+Y` 纵向走廊继续流畅推进，配合轻微的波浪式高低起伏（`Z` 微微拉升俯瞰走廊聚散，再轻降回平视），开启浅景深让远端走廊自然虚化。
- **3D 场景文案**（均直立面朝镜头，位于上方安全区 / 贴纸旁）：
  - **主文案**：
    - **ZH**：Title `无级缩放时间轴` / Subtitle `从这一刻，一滑穿梭数年`
    - **EN**：Title `Fluid, zoomable timeline` / Subtitle `Glide from hours to years in a single gesture.`
  - **贴纸轻量标注**（贴纸弹出瞬间在其旁浮现）：
    - **ZH**：`自动点亮节日与节气`
    - **EN**：`Holidays & seasons, automatically marked`
- **Blender Python (`bpy`) 实现要点**：
  - **纵向驱动器聚合**：通过空物体自定义属性 `timeline_zoom`（套用 iOS 曲线关键帧）动态缩放纵向时间轴刻度与各直立 Batch 的 `Y` 坐标；当相邻 Batch 的 `Y` 间距小于阈值时，次级 Batch 平滑滑入主 Batch 后方叠合。
  - **节日贴纸**：加载 `assets/holidays/` 下的透明 PNG 贴在直立 Plane 上，紧贴主角堆叠封面右上角，`scale` 使用 `BACK` 缓动弹出。

---

### Shot 04：直立照片堆切封面、微弧形展开与翻面 EXIF (00:20 – 00:29 | Frames 1200 – 1740)
- **画面描述**：
  - `1200 – 1380 帧（切封面）`：镜头沿 `+Y` 走廊平滑推近并略微偏转，锁定前方一摞主角直立 Batch。堆叠内部的 3–4 张直立拍立得如洗牌般前后顺滑抽换封面。
  - `1380 – 1560 帧（克制展开）`：触发展开，该堆叠中的 6–8 张直立拍立得向左右微弧形舒展排开（均保持直立面向镜头弧心）。镜头保持约 **35° 侧角环绕 + 强浅景深**，四周照片光学虚化，避免单张内容抢戏。
  - `1560 – 1740 帧（直立翻面）`：正中主角拍立得向镜头轻盈飘近，**绕竖直中轴（世界 Z 轴）优雅翻转 180°**，露出带纸张质感的背面——展示与 App 内一致的拍摄时间、城市坐标（如 `Kyoto · 京都` / `Kyoto, Japan`）、机身型号、镜头焦段与曝光参数。
- **3D 运镜**：沿走廊推近特写（Dolly In）→ 围绕直立弧形阵做 30° 侧向环绕（Orbit）→ 紧贴主角卡片翻面的微距跟拍（全段套用 iOS 曲线）。
- **3D 场景文案**（直立面朝镜头）：
  - **封面滑动阶段**（卡片右侧悬浮）：
    - **ZH**：`轻滑，翻阅每一叠时光`
    - **EN**：`Swipe gently through every stack`
  - **翻面定格阶段**（卡片左侧悬浮）：
    - **ZH**：Title `翻开背面` / Subtitle `铭记每一次快门与坐标`
    - **EN**：Title `Flip it over` / Subtitle `Every shutter, lens, and place—preserved.`
- **Blender Python (`bpy`) 实现要点**：
  - **景深控制**：开启 `cam.data.dof.use_dof = True`，设置 `aperture_fstop = 1.8`，`focus_object` 锁定主角卡片；主角卡片向前（`-Y`）轻抬 `0.35m` 即可令其余展开卡片自然虚化。
  - **正反双面材质**：利用 `ShaderNodeNewGeometry` 的 `Backfacing` 输出口连接 `ShaderNodeMixShader`，正面为照片，背面加载 `prepare_assets.py` 参照 `lib/ui/preview/polaroid_card.dart` 生成的中/英文高分辨率纸质 EXIF 背面 PNG。

---

### Shot 05：三图拼贴分享与七种质感画布快切 (00:29 – 00:37 | Frames 1740 – 2220)
- **画面描述**：
  - `1740 – 1920 帧（选图与社交示意）`：镜头轻退回到纵向走廊中景。同一 Batch 中连续飞出 3 张直立拍立得，在走廊正中空中自动对齐排布成三图拼贴，落入一块直立悬浮的极简半透明 iPhone 社交框内（抽象化动态流，仅保留点赞/评论图标与极简色块）。
  - `1920 – 2220 帧（锚点固定、背景踩点快切）`：镜头以 iOS 曲线迅速推近至正对直立分享画布，手机框平滑退出画面。**3 张照片位置纹丝不动**，每 39 帧（约 0.65 秒）硬切一次底板画布，依次展示 7 种风格。
- **3D 运镜**：轻退构图 → 快速推近至正对直立分享画布 → 7 次硬切期间相机保持极缓慢匀速前推（`1.0x → 1.06x`）维持视觉张力。
- **3D 场景文案**（直立面朝镜头）：
  - **选图落入手机时**：
    - **ZH**：`精选三张，一键拼贴分享`
    - **EN**：`Pick three. Collage and share in a tap.`
  - **快切 7 种风格时（固定主标，位于画布上方安全区）**：
    - **ZH**：`7 种质感画布，随心切换`
    - **EN**：`7 tactile styles, switched at will`
  - **同步跳出的风格小标签（7 选 1 随切屏阶跃切换）**：
    - **ZH**：`["木桌", "公告板", "画廊", "相簿", "相框", "胶片", "拍立得"]`
    - **EN**：`["Wood Desk", "Pinboard", "Gallery", "Album", "Frame", "Film", "Polaroid"]`
- **Blender Python (`bpy`) 实现要点**：
  - 7 种底板：前 6 种直接复用 `assets/share_desk.jpg`、`share_board.jpg`、`share_gallery.jpg`、`share_album.jpg`、`share_frames.jpg`、`share_polaroid.jpg`，第 7 种 `film` 由 `prepare_assets.py` 参照 `lib/share/share_film.dart` 程序化生成高清 PNG。
  - 使用 `CONSTANT`（阶跃）插值每 39 帧同步切换底板材质与风格标签的显隐关键帧。

---

### Shot 06：回归光桌走廊与 App Icon 品牌定版 (00:37 – 00:42 | Frames 2220 – 2520)
- **画面描述**：
  - `2220 – 2310 帧`：第 7 种风格「拍立得 / Polaroid」收尾瞬间，3 张拍立得轻柔回落到纵向光桌走廊正中的主角直立堆叠上。
  - `2310 – 2400 帧`：镜头以柔和 iOS 曲线微微后退并回正至严格正视视角（`rot_x = 90°`），周围的双色时间轴条带、右侧刻度与其余照片堆渐隐入纯净品牌深咖底色（`#1A1612`），只保留画面正中最后那摞堆叠最前方的**两张直立叠放拍立得**。
  - `2400 – 2520 帧`：两张拍立得内芯照片影像柔和淡去为深咖纯色，同时几何错位与倾角平滑对齐 `assets/icon/app_icon.png` 的标志性双拍立得构图，定格为「光桌」App Icon；正下方优雅浮现品牌标题、Slogan、**`iPhone & macOS`** 平台说明与 **Download on the App Store** 官方图标。
- **3D 运镜**：轻退回正（严格正视直立 Icon，`Ease Out` 柔和定格收尾，与全片直立视角一脉相承）。
- **3D 场景文案**（直立面朝镜头，位于 App Icon 正下方）：
  - **ZH**：
    - Title: `光桌 LightTable`
    - Subtitle: `流光于桌，岁影成帧`
    - Platforms: `iPhone & macOS` + 官方 `Download on the App Store` 图标
  - **EN**：
    - Title: `LightTable`
    - Subtitle: `Where your moments gather again.`
    - Platforms: `iPhone & macOS` + 官方 `Download on the App Store` 图标
- **Blender Python (`bpy`) 实现要点**：
  - 参照 `assets/icon/app_icon.png` 精确对齐前景两张直立拍立得的错位偏移与倾斜角，并通过 `Mix Shader` 将内芯照片贴图平滑淡出为深咖纯色底。
  - 将 `/marketing/download on the app store.png` 作为透明 PNG 平面加载在平台文字下方，配合 `OpacityMix` 优雅淡入。

---

## 4. 工程约束与当前实现约定 (Engineering Guidelines)

1. **脚本目录与模块化结构**（统一位于 `marketing/blender_promo/`）：
   - `config.py`：集中管理帧率、分辨率、`LANG` 开关、双语文案字典、字体路径、`DeskColors` 配色与素材路径。
   - `prepare_assets.py`：优先使用 `/opt/homebrew/bin/python3.15` + Pillow 自动生成干净、中英分离的 UI/贴图素材（Finder/iPhone 底图、Shot 04 EXIF 背面图、Shot 05 胶片底板图）至 `generated/`。
   - `builders.py`：封装 `apply_ios_curve` 动效曲线、双层拍立得生成器、双语 3D 发光文字生成器、无缝深胡桃木桌面与纵向双色时间轴走廊生成器。
   - `scene_01.py` ~ `scene_06.py`：按分镜独立编写动画逻辑，便于逐镜调试。
   - `main.py`：总控入口，支持 `--lang zh|en` 与 `--mode keyframes|preview|full|blend_only`。
2. **中英文字体与排版适配**：
   - 中文使用 macOS 系统 `Hiragino Sans GB.ttc`，英文使用 `SFNS.ttf`（回退 `Avenir Next.ttc`），通过 `bpy.data.fonts.load()` 显式加载。
   - 英文文本自动应用 `scale_factor = 0.85 if LANG == "en" else 1.0` 防止出框。
   - 文字材质采用柔和自发光（`Emission Strength ≈ 1.2`）并关闭投影，确保在深色光桌环境下清晰锐利。
3. **版本控制与素材清单**：
   - 根目录 `.gitignore` 已屏蔽 `marketing/blender_promo/output/` 以及所有 `**/__pycache__/`、`*.py[cod]`。
   - `marketing/photos/`：当前使用 7 张高质感实拍图跑通全流程（后续可随时补充更多照片，脚本会自动均匀分配）。
   - `marketing/download on the app store.png`：Shot 06 结尾使用的官方 App Store 徽章。
   - `assets/holidays/`、`assets/share_*.jpg`、`assets/icon/app_icon.png`：直接复用 App 内置素材。
