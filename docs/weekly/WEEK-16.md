# WEEK-16 开发周报

> 教学周第 16 周。覆盖 `WEEK-15`（截至 `341a0c34`，2026-12-22）之后至本次复盘（`origin/main` `9e37ba94`，2026-12-29）的全部增量开发。

## 一、基本信息

| 项目 | 内容 |
| --- | --- |
| 教学周 | 第 16 周（`WEEK-16`） |
| 文档类型 | 单周增量 |
| 统计区间 | 2026-12-24 — 2026-12-29（`341a0c34..origin/main`，共 21 次提交） |
| 提交数 | 21 次（普通提交 21 次，合并提交 0 次） |
| 起止提交 | `31372f97`（2026-12-24，`341a0c34` 之后首个提交）→ `9e37ba94`（2026-12-29，`origin/main` 当前顶端） |
| 改动规模 | 274 个文件，+20,934 / −2,576 行（`git diff --shortstat 341a0c34..origin/main`） |
| 引擎 | Godot 4.7.2（Forward+，Jolt 物理） |
| 分支 | `origin/main`（`9e37ba94`） |
| 小组编号 | 1 |
| 文档负责人 | 张琰翔 |
| 运行日期 | 2026-12-30 |

## 二、本周目标

1. **新手引导、多存档与打包收口**：上线 3 个预设存档槽、无痛水晶操作引导与独立 5 步 3D 教学靶场；完成游戏更名 `Mind Freak`、图标更新与 Windows 打包脚本。
2. **表现层与终局演出完善**：主菜单换用四境裂晶字标与金冠白晶徽记；补齐悲伤/愤怒 Boss 特效、金缮裂纹同步、无声打字机字幕与重组前黑白居中独白。
3. **性能优化与路演演示工具**：落地渲染 P0 优化与多敌战斗 CPU/GPU 全链路优化；新增游戏内水晶展示控制台 `ShowcaseConsole` 和 F9 双阶段路演演示模式。

## 三、开发与改进

### 3.1 Boss 表现、终局重组与音声字幕（12-24 — 12-25，张琰翔）

- `31372f97`（#517）：为悲伤 Boss 新增折射泪滴特效，为愤怒 Boss 新增 GPU 粒子火焰。
- `3bc26847`（#518）：层间皇冠语音改为按上一个被击败的 Boss ID 触发。
- `26878e23`（#519）：终局 Boss 重组模型同步为正式水晶主角，金缮复活后保持分离的傲慢皇冠隐藏。
- `020b13e2`（#520）：金缮共享 Voronoi 断裂裂纹并使用克制金色描边。
- `350aa045`（#524）：主角与开场 VoxCPM2 访谈者上线无声打字机字幕，稳定字幕框宽度并对齐语音文档。
- `21d33576`（#526）：金缮重组前加入全屏黑白居中独白，图层置于 `PauseMenu` 之下（layer 25 < 30）。
- `84223094`、`e522727c`、`8c79f25c`（#522 / #525 / #528）：应用更名为 `Mind Freak`，迭代透明底图标 `icon.png` / `icon.ico`（最终采用 `D_badge_rgba`），新增 Windows 导出与 zip 打包脚本并加固路径防护。

### 3.2 主菜单四境裂晶字标与徽记（12-25，何承泽）

- `317fb3ad`（#523）：主菜单换用四境裂晶海报字标与金冠白晶徽记（斜切肖像），右侧 3D 主角继续随进度显示悬冠、裂痕与金缮。（[证明](../proof/title-four-crystals/README.md)）

### 3.3 多存档、新手引导、教学靶场与数值调整（12-26，张琰翔）

- `93da7d58`（#529）：新增 3 个预设存档槽与标题界面水晶存档槽菜单，清理跨槽瞬态状态并保留隔离激活槽。
- `8864d67d`（#530）：上线无痛水晶操作清单、可选入口、直白门/球字幕、皇冠提示与 Tab 速查面板。
- `e9d16565`（#531）：波次曲线改为单调 `1-2-3-3`，深度 1 Boss 护盾减半；收紧黑晶手枪散射并调整水晶步枪伤害/弱点/弹匣/后坐力；为 `SlothShieldPylon` 添加常显水晶血条（标签「护盾塔」）。
- `1ef6d3ee`（#532）：开场保持空手进入 `StasisHub`，升级场景材质与水晶 UI。
- `f63ea9d3`、`2318baee`（#533 / #535）：新增独立 5 步 3D 教学靶场并清理战斗内教学 HUD；移除废弃的 G 键护盾，为 Q 键共鸣加门控，挂载真实 3D 基座模型；去重 `BuildInspector` 页脚刷新。
- `c71c3cf5`（#534）：清理未引用的旧版 Buff、Shader 与 `BoonReplacePrompt`。

### 3.4 性能全链路优化与路演展示工具（12-25、12-28 — 12-29，张琰翔）

- `1a1f3874`（#527）：落地渲染 P0 优化，涵盖显存、SSR、阴影、水体与进房卡顿。
- `574dd11e`（#537）：完成多敌战斗全链路优化：降低敌人转向/导航/视线与波次生成 CPU 开销；限制碎裂刚体预算并关闭碎裂阴影、批处理各域敌人视觉；移除投射物点光源并限制 VFX 灯光数量、缓存材质与网格；去除每帧小地图 CSG、60Hz 射线和战斗 `BackBufferCopy`；收敛全局光学与石材 POM，批处理怠惰/悲伤场景静态件并缓存云噪声。
- `41b1cf28`（#536）：新增默认关闭的运行时展示钩子与游戏内水晶控制台 `ShowcaseConsole`（6 个页签，支持实时构筑调参与预设），加固存档沙盒回滚、JSON 解析和热切换保护。
- `9e37ba94`（#538）：新增两阶段串联路演演示模式，内置预设与 F9 启动器；修复路演遮罩层级、`--skip-opening` 标题退出、模态暂停与软锁防护。

## 四、验证结果

### 4.1 `docs/proof/` 已有验证记录

- **2026-12-25**，[title-four-crystals](../proof/title-four-crystals/README.md)（对应 `317fb3ad`，日志见 [checks.txt](../proof/title-four-crystals/checks.txt)）：
  - 原生 Forward+（RTX 4060 Laptop GPU）在 `1600×900` 与 `1024×768` 下运行 `title_screen_test.tscn`，两个分辨率各通过 **25 项检查、0 失败**（含首次启动、设置、续关和和解后截图）。
  - `--headless` 运行三项测试共通过 **137 项检查**：`title_and_modal_ornaments_test`（43/43）、`title_screen_test`（21/21）、`title_hub_resume_test`（73/73）。
  - 已知警告：进入战区时仍存在导航网格 `border_size` / `agent_radius` 体素取整警告。

### 4.2 新增测试场景与本次检查说明

- 区间内新增 `tests/*_test.tscn` 共 6 个：`body_reassembly_model_sync_test.tscn`、`meta_save_slots_test.tscn`、`onboarding_hud_test.tscn`、`roadshow_demo_mode_test.tscn`、`showcase_console_test.tscn`、`tutorial_arena_test.tscn`。
- **本地工作区状态**：当前本地工作区停留在旧提交 `020b13e2`（落后 `origin/main` 的 `9e37ba94` 共 17 个提交），因此未在本地工作区直接运行 `origin/main` 上新增的 6 个测试场景；这 6 个测试在本次汇总中的实机/无界面运行结果标为：**未验证**。
- **相对链接校验**：`docs/weekly/WEEK-16.md` 内链接 `../proof/title-four-crystals/README.md` 与 `../proof/title-four-crystals/checks.txt` 均基于 `origin/main` 校验存在（`git cat-file -e origin/main:<path>`）。

## 五、问题与决策

- 本周 `docs/adr/` 无新增或修改（`git diff --name-status 341a0c34..origin/main -- docs/adr` 为空）。关键工程取舍记录在提交说明与 `docs/proof/` 中：
  1. 教学靶场从战斗 HUD 中剥离为独立 5 步 3D 场景，并移除废弃 G 键护盾，减少新手期界面干扰与按键负担（`f63ea9d3`、`2318baee`）。
  2. 多敌战斗优化保留 `fracture rest_from_world` 同步与准星重绘，同时限制碎裂刚体数量与 VFX 灯光上限，避免压测掉帧（`574dd11e`）。
  3. 展示控制台 `ShowcaseConsole` 默认关闭并隔离存档沙盒回滚，路演模式通过 F9 入口触发，避免影响正常游玩存档（`41b1cf28`、`9e37ba94`）。
- **已知限制**：
  1. 本周除 `title-four-crystals` 外，其余 20 次提交（多存档、教学靶场、P0 渲染与多敌优化、路演模式等）尚无对应的 `docs/proof/` 图文日志目录。
  2. 标题界面证明日志仍记录导航网格体素取整警告（`border_size` / `agent_radius`）。
  3. `ShowcaseConsole`、F9 两阶段路演模式与多敌战斗优化尚未附人工试玩帧率前后对比与完整通关记录。

## 六、下周计划

| 计划项 | 负责人 |
| --- | --- |
| 将本地工作区同步至 `origin/main` 并实跑本周新增的 6 个 `tests/*_test.tscn`，补充多敌优化前后的帧率对比数据到 `docs/proof/` | 张琰翔 |
| 开展路演演示模式（F9）与独立 5 步教学靶场的人工完整试玩，记录各分辨率界面与操作反馈 | 何承泽 |
| 复核 `Mind Freak` Windows 导出包在目标机器上的启动、3 存档槽切换与路演预设流程，同步清理 `TODO.md` 中已过期条目 | 章家齐 |

## 七、个人贡献

| 成员 | 本周具体任务 | 完成产出 | 核验依据 | 下周任务 |
| --- | --- | --- | --- | --- |
| 张琰翔 | 落地 Boss 折射泪滴/GPU 火焰特效、终局重组与黑白独白；完成 `Mind Freak` 更名、图标与 Windows 打包；上线 3 预设存档槽、无痛操作引导、独立 5 步 3D 教学靶场与 `1-2-3-3` 波次平衡；完成渲染 P0 与多敌战斗全链路优化；新增 `ShowcaseConsole` 与 F9 双阶段路演演示模式 | `Mind Freak` 打包脚本与图标、3 存档槽菜单、独立 5 步教学靶场、`ShowcaseConsole`、F9 路演模式及 6 个新增 `tests/*_test.tscn` | `Yanxiang Zhang`；20 次提交（`9e37ba94` `574dd11e` `41b1cf28` `2318baee` `c71c3cf5` `f63ea9d3` `1ef6d3ee` `e9d16565` `8864d67d` `93da7d58` `8c79f25c` `1a1f3874` `21d33576` `e522727c` `350aa045` `84223094` `020b13e2` `26878e23` `3bc26847` `31372f97`） | 同步分支复核 6 个新增测试，补齐多敌优化帧率对比证明 |
| 何承泽 | 主菜单换用四境裂晶海报字标与金冠白晶斜切徽记，保持右侧 3D 主角随进度显示悬冠、裂痕与金缮，并修复有画面模式下设置测试等待窗口关闭的时机 | 四境裂晶主菜单正式资源、双分辨率截图与原生/无界面验证日志 | `KADG`；1 次提交（`317fb3ad`）；[title-four-crystals](../proof/title-four-crystals/README.md)、[checks.txt](../proof/title-four-crystals/checks.txt) | 试玩 F9 路演演示模式与独立教学靶场，记录操作反馈 |
| 章家齐 | 本周在 `origin/main` 无直接代码提交（具体线下工作待填） | 待填 | `MRTODAYY`；0 次提交 | 复核 Windows 导出包、3 存档槽与路演预设，整理 `TODO.md` 过期项 |

## 附录 A：提交清单（21 次，按时间倒序）

| 提交 | 日期 | 作者 | 说明 |
| --- | --- | --- | --- |
| `9e37ba94` | 2026-12-29 | 张琰翔 | feat(showcase): add 2-stage chained roadshow demo mode with built-in presets and F9 launcher (#538) |
| `574dd11e` | 2026-12-29 | 张琰翔 | perf: multi-enemy combat optimization across AI, shatter, VFX, HUD, and realm shaders (#537) |
| `41b1cf28` | 2026-12-28 | 张琰翔 | feat(ui): add in-game Crystal ShowcaseConsole for live build tuning and presets (#536) |
| `2318baee` | 2026-12-26 | 张琰翔 | feat(tutorial): remove deprecated G shield, gate Q resonance, and mount real 3D pedestal models (#535) |
| `c71c3cf5` | 2026-12-26 | 张琰翔 | chore(cleanup): remove unreferenced legacy buffs, shaders, and BoonReplacePrompt (#534) |
| `f63ea9d3` | 2026-12-26 | 张琰翔 | feat(tutorial): dedicated 5-step 3D tutorial arena and uncluttered combat HUD (#533) |
| `1ef6d3ee` | 2026-12-26 | 张琰翔 | feat(opening): keep opening unarmed to StasisHub and upgrade scene materials and Crystal UI (#532) |
| `e9d16565` | 2026-12-26 | 张琰翔 | feat(balance): monotonic 1-2-3-3 waves, halved Depth 1 boss shields, pistol/rifle tuning, and Sloth pylon health bar (#531) |
| `8864d67d` | 2026-12-26 | 张琰翔 | feat(onboarding): painless crystal controls checklist, opt-in entry choice, plain subtitles, Crown hints, and Tab quick-ref (#530) |
| `93da7d58` | 2026-12-26 | 张琰翔 | feat(meta): add 3 preset save slots and Crystal save-slot menu (#529) |
| `8c79f25c` | 2026-12-25 | 张琰翔 | feat(export): rename app to Mind Freak and add Windows packaging script (#528) |
| `1a1f3874` | 2026-12-25 | 张琰翔 | perf(rendering): land P0 VRAM, SSR, shadow, water, and room-hitch optimizations (#527) |
| `21d33576` | 2026-12-25 | 张琰翔 | feat(climax): full-screen black-and-white centered monologue before kintsugi reassembly (#526) |
| `e522727c` | 2026-12-25 | 张琰翔 | art: switch game icon (icon.png & icon.ico) to true-transparent D_badge_rgba (#525) |
| `350aa045` | 2026-12-25 | 张琰翔 | feat(climax): silent typewriter subtitles for protagonist & VoxCPM2 opening interviewer (#524) |
| `317fb3ad` | 2026-12-25 | 何承泽 | 主菜单换用四境裂晶字标与金冠白晶徽记 (#523) |
| `84223094` | 2026-12-24 | 张琰翔 | art: set Mind Freak game icon (B_bust_clean) and Windows native ICO (#522) |
| `020b13e2` | 2026-12-24 | 张琰翔 | fix(climax): share Voronoi fracture fissures for kintsugi with subtle gold (#520) |
| `26878e23` | 2026-12-24 | 张琰翔 | fix(climax): sync final boss reassembly with canonical crystal protagonist (#519) |
| `3bc26847` | 2026-12-24 | 张琰翔 | feat(crown): trigger inter-floor voice by last defeated boss ID (#518) |
| `31372f97` | 2026-12-24 | 张琰翔 | art(boss): add Sorrow refractive tear and Wrath GPU particle flame (#517) |
