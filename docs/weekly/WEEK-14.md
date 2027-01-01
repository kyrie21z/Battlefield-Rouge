# WEEK-14 开发周报

> 教学周第 14 周。覆盖 `WEEK-13`（截至 `1e0a1b3a`，2026-12-08）之后至本次复盘（`origin/main` `da6a0a80`，2026-12-16）的全部增量开发。

## 一、基本信息

| 项目 | 内容 |
| --- | --- |
| 教学周 | 第 14 周（`WEEK-14`） |
| 文档类型 | 单周增量 |
| 统计区间 | 2026-12-08 — 2026-12-16（`1e0a1b3a..origin/main`，共 61 次提交） |
| 提交数 | 61 次（普通提交 58 次，合并提交 3 次：`535bb30a`、`0138786f`、`0ade3573`） |
| 起止提交 | `cb1624de`（2026-12-08，`1e0a1b3a` 之后首个提交）→ `da6a0a80`（2026-12-16，`origin/main` 当前顶端） |
| 改动规模 | 817 个文件，+49,555 / −6,915 行（`git diff --shortstat 1e0a1b3a..origin/main`） |
| 引擎 | Godot 4.7.2（Forward+，Jolt 物理） |
| 分支 | `origin/main`（`da6a0a80`） |
| 小组编号 | 1 |
| 文档负责人 | 张琰翔 |
| 运行日期 | 2026-12-16 |

## 二、本周目标

1. **四领域关卡扩建与三波增援落地**：重构愤怒、悲伤、怠惰、恐惧四个领域普通关的战场尺度、地形路线与三波位置触发增援，补齐悲伤新敌人与 Boss 抗蹲点压力。
2. **战斗数值、导航与物理边界收口**：重平衡战斗数值、Depth 0–3 难度与 Boss 缩放；统一四领域敌人导航、动态 NavMesh 与反卡死逻辑，修复岩浆、斜坡、屋顶与悬崖掉落问题。
3. **枢纽空间、UI 动效与视觉质感升级**：推进悲伤 S3 建筑与反塑料感 VFX；改造静滞枢纽 5 武器实体展廊、星界典籍台与悬晶浑仪裂门；落地 3D PBR 图标、浮雕字体与全局弹窗过渡。

## 三、开发与改进

### 3.1 四领域关卡扩建与新敌人机制（12-12 — 12-15，12 次提交，何承泽）

- `afd2a5e9`、`e562d055`、`65a3802f`、`0138786f`（#407）：围绕炉喉台（Furnace Terraces）重建愤怒普通关，将裂瓷熔窑调为第一关、72×108 米炉喉台作为第二关（吊装庭院、熔渣渠、巨型立炉），更新愤怒集成测试并细化悬吊铁件与飘灰。（[证明](../proof/wrath-furnace-terraces/README.md)）
- `9096249b`（#409）：调整悲伤雨庭光照，细化送别钟与玫瑰穹顶。（[证明](../proof/sorrow-rain-courts/README.md)）
- `3d0241f2`（#415）：悲伤水庭加入负钟人和送灯人，保留四敌阵容并按位置分段增援。（[证明](../proof/sorrow-vigil/README.md)）
- `7ffa57fa`（#417）：扩建悲伤第二关沉没回廊，对齐愤怒熔炉露台的战场尺度。（[证明](../proof/sorrow-grand-archive/README.md)）
- `38e2e302`（#411）：为怠惰钟构筑日晷与悬沙漏。（[证明](../proof/sloth-meridian/README.md)）
- `5622418d`、`0ade3573`（#413）：将怠惰第二关配重长庭扩建至 64×100 米，改为日晷前庭、配重中庭、钟下后庭三段位置触发遭遇。（[证明](../proof/sloth-escapement/README.md)）
- `98d7f228`（#420）：细化恐惧前两关紫晶拱厅，扩建断桥回廊并分段增援。（[证明](../proof/fear-eclipse/README.md)）
- `bc276dc9`（#434 / #435）：在恐惧第二关断桥旁扩建管风琴高厅与沉月回廊。（[证明](../proof/fear-transept/README.md)）

### 3.2 战斗平衡、Boss 抗蹲点与四域克制循环（12-09 — 12-10，8 次提交，张琰翔）

- `a71cd74d`、`f53658d8`：重平衡战斗数值、防御、暴击/弱点与赐福稀有度；移除 50 点基础护盾，重调 Depth 0–3 难度曲线。
- `bd0eb338`、`2bfd9dd1`、`84e9d9f2`：重做四领域敌人身份与显式四域克制循环；更新 `wrath_realm_test` 与 `realm_stage_test` 断言，对齐 `SlothAttack` 警告与 M5 腐蚀球速度。
- `1d604eed`（#403）：休息泉水改为恢复 50% 最大生命，默认开放基础心灵脉冲（`C` 键）。
- `fa4d1bc6`、`e44e0cc8`：新增 Depth 0–3 专属 Boss 数值缩放，重构怠惰、愤怒、恐惧、悲伤与傲慢五域 Boss 的 FPS 抗蹲点压迫逻辑。

### 3.3 敌人导航、反卡死与物理边界修复（12-09 — 12-16，15 次提交，张琰翔 9 / 章家齐 6）

- `ae2cbc8c`（#381）、`0d4e4eda`（#383）、`49aaa400`（章家齐）：将 `FearDecoy` 命中盒移至 `DECOY_HITBOXES` 层使子弹穿透；补齐恐惧穹顶与山墙顶碰撞体防止屋顶穿出；禁止恐惧敌人走落或扑落悬崖同时保留击退掉落。
- `1d066f9e`（#382）、`4d895311`（#425）（章家齐）：取消霰弹枪 H4「后坐跃迁」免耗弹药效果；提高霰弹枪单发弹丸伤害（17→20）并收紧散布。
- `31d853d9`、`942915c9`（章家齐）：修复愤怒斜坡 NavMesh 卡困、水平导航震荡与零伤害命中；修复传送门内外翻面法线朝向，并使 `TalentOrb` 标记面向玩家。
- `35dbd5f0`、`b71a7ea5`、`28082b23`（张琰翔）：消除恐惧猎犬地形卡死与斜坡停滞；加固 `AnimatableBody3D` 翻板守卫；统一四领域敌人导航、反卡死、动态 NavMesh 与远程选点。
- `edc2caa1`、`450436cb`、`d5723362`（#430）（张琰翔）：混沌裂隙门在清场前锁定并全领域贴地；`SorrowCry` 改为可闪避低环；物理同步后再对开局天赋球贴地。
- `245493fa`、`13bc8cba`、`78e89279`（张琰翔）：调整怠惰巨像节奏并新增「迟滞→Shift 冲刺」倒地破防；封堵 `wrath_2` 端墙熔炉柱并在 NavMesh 挖空内腔；新增愤怒岩浆陷阱击杀、击退越沿旁路与斜坡反卡顿。

### 3.4 枢纽空间、裂门、HUD 小地图与视效重构（12-09 — 12-16，19 次提交，张琰翔 18 / 章家齐 1）

- `2daae7c6`、`d276c3d8`（张琰翔）：`StasisHub` 空手入场与军械库拾取清理；将批量绘制的悬晶浑仪裂门推广至战斗门与枢纽门。（[证明](../proof/obsidian-astrolabe-portal/README.md)）
- `9d354d37`、`4444aaf0`（张琰翔）：落地悲伤 S3 挽歌回廊建筑与反塑料感 VFX 全面重做；修复 `_door_selected` 崩溃与词条面板异常。（[证明](../proof/sorrow-and-vfx-overhaul/README.md)）
- `2839d4a9`（#422，章家齐）：为 `RealmHUD` 与 `ClimaxCombatHUD` 新增左上角圆形小地图。
- `2a82e2b7`（#421）、`e567cccd`（#438）、`50d082fa`（#447）（张琰翔）：新增两段式黑曜石水晶低血量警告；全局接入 `CrystalModalMotion` 弹窗过渡并完成 R1 审查 P0/P1 修复与销毁清理。
- `c769dd4c`、`c55faf87`、`eb50b3ef`、`2f21b27e`（张琰翔）：内嵌 Noto Sans SC 与 JetBrains Mono 字体及 Hades 风格浮雕排版，运行时兜底注册默认字体；新增 3D 烘焙 PBR 水晶图标并将 CrownForge 重构为 Hades 双列样式。
- `9a9acd91`（#437）、`15dde4c3`、`9dd028f6`、`65c00d4c`（#442）、`ff963fc9`（#443）、`8d6f38e7`（张琰翔）：新增第三人称死亡碎裂与回枢纽重聚过渡；枢纽单祭坛替换为 5 武器实体展廊与 3D 星界典籍台；新增分级清关定帧与慢放释放 hitstop；出发门增加视线对齐防误触。

### 3.5 CI 分片缓存与工程基建（12-08 — 12-16，7 次提交，张琰翔）

- `cb1624de`、`7ea2b524`、`535bb30a`（#391）、`9a8e60ec`（#398）：PR 检查升级为分片并行测试与导入缓存，补齐缺失 `.gd.uid` 并更新 7 个无界面测试。
- `248cf550`（#392）：新增 `WEEK-13` 开发周报。
- `3b10b7e7`、`da6a0a80`：新增 Windows NTFS 同步脚本与 `.gdignore` 守卫；CI `.godot` 缓存按 `project.godot`/import 哈希分键，冷导入失败自动重试。

## 四、验证结果

### 4.1 `docs/proof/` 已有验证记录

- **2026-12-10**（提交 `9d354d37`），[sorrow-and-vfx-overhaul](../proof/sorrow-and-vfx-overhaul/README.md)：Godot 4.7.2 Forward+ 采集 1920×1080 验收图，锁定 S3 悲伤雨蚀挽歌回廊光照、`G-A` 黑曜石棱镜枪械 VFX、`B-A` 物理流体水波与 `E-A` 敌人/Boss 特效基线。
- **2026-12-12 — 2026-12-13**，[wrath-furnace-terraces](../proof/wrath-furnace-terraces/README.md)：Godot 4.7.2 复测 `realm_wave_encounter_test` Forward+ 100/100（含 10 张截图）、无界面 90/90；`wrath_realm_test` 无界面 50/50；`realm_stage_test` 无界面 27/27。
- **2026-12-13**，[sorrow-rain-courts](../proof/sorrow-rain-courts/README.md)：`sorrow_court_proof` 原生 83/83；`sorrow_arch_exp_test` 38/38；`sorrow_water_test` 33/33。
- **2026-12-13**，[sorrow-vigil](../proof/sorrow-vigil/README.md)：无界面及原生共 12 组场景日志全部通过，含 `sorrow_realm_test` 33、`sorrow_water_test` 33、`realm_enemy_identity_counters_test` 43、`realm_balance_test` 21、`realm_wave_encounter_test` 116、`sorrow_monolith_test` 58、`campaign_realms_test` 262、`difficulty_curve_phase_a_test` 91、`difficulty_curve_phase_b_test` 159、`talent_orb_ingame_test` 117、`m2_shop_miniboss_test` 53、`sorrow_court_proof` 80。
- **2026-12-13**，[sorrow-grand-archive](../proof/sorrow-grand-archive/README.md)：12 组测试合计 1,000 项通过（26 个候选出生点胶囊与路径检查全过，模拟坠落扣 30 血返回前庭）；尚未人工完整试玩最高难度或在低配显卡测帧时间。
- **2026-12-13**，[sloth-meridian](../proof/sloth-meridian/README.md)：`sloth_sanctum_combat` 102 项通过，`realm_wave_encounter` 90 项通过。
- **2026-12-13**，[sloth-escapement](../proof/sloth-escapement/README.md)：`realm_wave_encounter` 96、`sloth_sanctum_combat` 102、`campaign_realms` 262、`realm_stage` 27、`difficulty_curve_phase_a / phase_b` 91 / 155 全部通过。
- **2026-12-14**，[fear-eclipse](../proof/fear-eclipse/README.md)：原生场景 109 项通过，无界面 17 组通过；`combat_balance_bench` 在基线与分支均通过 27 项。
- **2026-12-15**，[fear-transept](../proof/fear-transept/README.md)：原生截图测试 131 项通过（含导出检查），18 个独立无界面场景共 1,386 项通过；未测试低配显卡帧时间。
- **区间内更新**，[obsidian-astrolabe-portal](../proof/obsidian-astrolabe-portal/README.md)：Windows Godot 4.7.2 Forward+ `AgX` 采集 3 张实机图，并提供 `tests/obsidian_astrolabe_portal_test.tscn` 无界面校验入口。

### 4.2 本次本地试跑（2026-12-16，WSL，`main` 本地 `8d6f38e7`）

```bash
godot --headless --path . res://tests/realm_minimap_test.tscn
godot --headless --path . res://tests/obsidian_astrolabe_portal_test.tscn
```

- 本地工作区停留在 `main` 分支 `8d6f38e7`（落后 `origin/main` `da6a0a80` 1 个 CI 缓存提交），且未预先执行 `godot --headless --import`。两条命令退出码均为 0，但均因尚未冷导入新字体而打印 `Could not preload resource file "res://assets/fonts/NotoSansSC-VF.otf"` 及 `CrystalModalMotion` / `CrystalIconBadge` 解析错误，未能完成完整脚本断言。本次周报验证结论以 4.1 中 `docs/proof/` 已有日志为准。

## 五、问题与决策

- 本周 `docs/adr/` 无新增或修改（`git diff --name-only 1e0a1b3a..origin/main -- 'docs/adr/*'` 为空），关键工程取舍记录在提交与证明文档中：
  1. CI 引入按 `project.godot`/import 哈希分键的 `.godot` 缓存及 R2 冷导入自动重试，解决新字体与 `class_name` 在未导入环境下编译失败的问题（`cb1624de`、`da6a0a80`）。
  2. 悲伤与四领域 VFX 锁定 `S3` + `G-A` + `B-A` + `E-A` 基线，统一 AgX 曝光与物理水面折射波纹（`9d354d37`）。
- **已知限制**：
  1. 多份原生截图与本地无界面测试退出时仍报告 7 个 Texture RID 或 ObjectDB 实例未释放警告。
  2. 恐惧高厅（`fear-transept`）与悲伤沉没回廊（`sorrow-grand-archive`）均尚未完成最高难度人工完整试玩与低配显卡帧时间测试。
  3. 死亡碎裂重聚、5 武器实体展廊、3D PBR 水晶图标与 CrownForge 双列重做等 12-16 新合入功能，在 `docs/proof/` 下尚无独立图文日志（对应测试文件已随提交合入 `tests/`）。

## 六、下周计划

| 计划项 | 负责人 |
| --- | --- |
| 在执行 `--import` 后于本地与 CI 复核 12-16 合入的枢纽展廊、死亡重聚、3D 水晶图标与弹窗过渡测试集 | 张琰翔 |
| 组织全流程真人试玩（含最高难度与多深度波次），收敛四域新地形与三波增援手感 | 何承泽 |
| 补充低配显卡帧时间采样并排查已知退出 Texture RID 泄漏来源 | 张琰翔 |
| 跟进 HUD 小地图、霰弹枪与愤怒斜坡导航的实机反馈并继续推进受击表现 | 章家齐 |

## 七、个人贡献

| 成员 | 本周具体任务 | 完成产出 | 核验依据 | 下周任务 |
| --- | --- | --- | --- | --- |
| 张琰翔 | 重构悲伤 S3 建筑与反塑料感 VFX；重平衡数值、Depth 0–3 曲线、五域 Boss 抗蹲点与四域克制循环；统一四域敌人导航与反卡死、怠惰巨像倒地破防、愤怒岩浆陷阱；改造枢纽 5 武器实体展廊、星界典籍台、死亡碎裂重聚与悬晶浑仪裂门；落地 3D PBR 水晶图标、浮雕字体、全局弹窗过渡与 CI 分片缓存 | `MonumentOptics` / `WeaponVFXStyle` / `BoonVfxStyle` / `EnemyVfxStyle`、枢纽展廊与典籍台场景、`CrystalModalMotion`、`CrownForge` 双列重构、新增 28 个 `tests/*_test.tscn` 中的测试与 `.github` CI 分片缓存 | `Yanxiang Zhang` / `kyrie21z`；41 次提交（`da6a0a80` `8d6f38e7` `2f21b27e` `50d082fa` `78e89279` `eb50b3ef` `c55faf87` `ff963fc9` `65c00d4c` `c769dd4c` `9dd028f6` `15dde4c3` `e567cccd` `9a9acd91` `13bc8cba` `245493fa` `28082b23` `b71a7ea5` `d5723362` `450436cb` `edc2caa1` `35dbd5f0` `2a82e2b7` `3b10b7e7` `e44e0cc8` `fa4d1bc6` `1d604eed` `4444aaf0` `84e9d9f2` `bd0eb338` `2bfd9dd1` `9a8e60ec` `f53658d8` `9d354d37` `a71cd74d` `d276c3d8` `2daae7c6` `535bb30a` `248cf550` `7ea2b524` `cb1624de`）；[sorrow-and-vfx-overhaul](../proof/sorrow-and-vfx-overhaul/README.md)、[obsidian-astrolabe-portal](../proof/obsidian-astrolabe-portal/README.md) | 复核 12-16 新测试集；采样低配帧时间并排查 RID 泄漏 |
| 何承泽 | 围绕炉喉台重建愤怒双关与悬吊铁件；优化悲伤雨庭光照、扩建沉没回廊并接入负钟人与送灯人及分段增援；为怠惰构筑日晷悬沙漏并扩建 64×100 米三波配重长庭；细化恐惧紫晶拱厅并扩建管风琴高厅与沉月回廊 | 四领域扩建正式场景（`wrath_*`、`sorrow_*`、`sloth_*`、`fear_2.tscn`）、负钟人与送灯人敌人及 9 份带同机位对照图与验证数据的 proof 目录 | `KADG`；12 次提交（`bc276dc9` `98d7f228` `7ffa57fa` `3d0241f2` `0ade3573` `5622418d` `38e2e302` `9096249b` `0138786f` `65a3802f` `e562d055` `afd2a5e9`）；[wrath-furnace-terraces](../proof/wrath-furnace-terraces/README.md)、[sorrow-grand-archive](../proof/sorrow-grand-archive/README.md)、[sloth-escapement](../proof/sloth-escapement/README.md)、[fear-transept](../proof/fear-transept/README.md) | 组织全流程试玩，收敛四域新地形与增援手感 |
| 章家齐 | 修复恐惧诱饵命中盒、屋顶碰撞体与悬崖防走落；调整霰弹枪 H4 耗弹与弹丸伤害/散布；新增 HUD 左上角圆形小地图；修复传送门法线、天赋球朝向与愤怒斜坡 NavMesh 卡困和零伤害命中 | `FearDecoy` 与恐惧屋顶碰撞修复、霰弹枪平衡、圆形小地图 UI（`tests/realm_minimap_test.tscn`）、愤怒斜坡导航与命中修复 | `MRTODAYY`；8 次提交（`31d853d9` `942915c9` `4d895311` `2839d4a9` `1d066f9e` `49aaa400` `0d4e4eda` `ae2cbc8c`） | 跟进小地图、霰弹枪与愤怒导航实机反馈，继续推进受击表现 |

## 附录 A：提交清单（61 次，按时间倒序）

| 提交 | 日期 | 作者 | 说明 |
| --- | --- | --- | --- |
| `da6a0a80` | 2026-12-16 | 张琰翔 | ci: key .godot cache by project.godot/import hashes and auto-retry R2 cold import (#449) |
| `8d6f38e7` | 2026-12-16 | 张琰翔 | fix(hub): require gaze alignment on DepartureGate so north weapon plinths are never blocked (#448) |
| `2f21b27e` | 2026-12-16 | 张琰翔 | fix(test): migrate remaining CrownForge _cards test callers to get_active_upgrade_cards |
| `50d082fa` | 2026-12-16 | 张琰翔 | fix(ui): resolve modal transition R1 review P0/P1 findings and harden teardown (#447) |
| `78e89279` | 2026-12-16 | 张琰翔 | feat(wrath,enemy): add lava trap kills, knockback rim bypass, ramp/rim anti-stall, and real-nav tests (#446) |
| `eb50b3ef` | 2026-12-16 | 张琰翔 | fix(ui): install default Noto Sans SC font at runtime to avoid stale .godot import cache |
| `c55faf87` | 2026-12-16 | 张琰翔 | feat(ui): add 3D-baked PBR crystal icons and redesign CrownForge to Hades-style dual-column (#444) |
| `ff963fc9` | 2026-12-16 | 张琰翔 | fix(hub): guard pause menu during reassembly and wire standalone hub fallbacks (#443) |
| `65c00d4c` | 2026-12-16 | 张琰翔 | feat(feel): add tiered stage-clear freeze-hold and slow-mo release hitstop (#442) |
| `c769dd4c` | 2026-12-16 | 张琰翔 | feat(ui): embed Noto Sans SC + JetBrains Mono and add Hades-style relief typography (#441) |
| `9dd028f6` | 2026-12-16 | 张琰翔 | feat(hub): replace archive pillars with 3D obsidian-kintsugi Astral Archive book lectern (#440) |
| `15dde4c3` | 2026-12-16 | 张琰翔 | feat(hub): replace single ArmoryAltar with Hades-style 5-weapon physical gallery (#439) |
| `e567cccd` | 2026-12-16 | 张琰翔 | feat(ui): add global CrystalModalMotion modal transitions across game UI (#438) |
| `9a9acd91` | 2026-12-16 | 张琰翔 | feat(player): add third-person death shatter and hub reassembly transition (#437) |
| `13bc8cba` | 2026-12-16 | 张琰翔 | fix(wrath): seal wrath_2 end-wall furnace piers and carve hollow NavMesh cavities (#436) |
| `bc276dc9` | 2026-12-15 | 何承泽 | feat(fear): open the organ loft and moon crypt beside the broken crossing (#434) (#435) |
| `245493fa` | 2026-12-14 | 张琰翔 | feat(sloth): calm SlothColossus cadence and add Lethargy-to-Shift-dash collapse (#433) |
| `28082b23` | 2026-12-14 | 张琰翔 | feat(enemy): unify four-realm navigation, anti-stuck, dynamic NavMesh, and ranged positioning (#432) |
| `b71a7ea5` | 2026-12-14 | 张琰翔 | fix(fear): harden AnimatableBody3D flip-tile guard and close-range cover/break pursuit (#431) |
| `d5723362` | 2026-12-14 | 张琰翔 | fix(orb): ground opening TalentOrb after physics sync and tighten floor probe (#430) |
| `450436cb` | 2026-12-14 | 张琰翔 | fix(sorrow): make SorrowCry a WrathShockwave-style dodgeable low ring (#429) |
| `edc2caa1` | 2026-12-14 | 张琰翔 | fix(rift): lock Chaos Contract portal until room clear and ground across all realms (#428) |
| `35dbd5f0` | 2026-12-14 | 张琰翔 | fix(fear): eliminate fear hound terrain trapping, ramp navmesh stalls, and ledge-grab hangs (#427) |
| `31d853d9` | 2026-12-14 | 章家齐 | fix(wrath): fix ramp navmesh trapping, horizontal nav oscillation, and zero-damage hits (#426) |
| `942915c9` | 2026-12-14 | 章家齐 | fix(portal,orb): fix inside-out portal winding and face TalentOrb marker toward player (#424) |
| `4d895311` | 2026-12-14 | 章家齐 | balance(shotgun): increase pellet damage (17->20) and tighten spread (#425) |
| `2839d4a9` | 2026-12-14 | 章家齐 | feat(ui): add top-left circular minimap to RealmHUD and ClimaxCombatHUD (#422) |
| `2a82e2b7` | 2026-12-14 | 张琰翔 | feat(ui): add two-stage LowHpState obsidian crystal low-HP warning (#421) |
| `98d7f228` | 2026-12-14 | 何承泽 | 细化恐惧前两关的紫晶拱厅，扩建断桥回廊并分段增援 (#420) |
| `3b10b7e7` | 2026-12-13 | 张琰翔 | chore(perf): add Windows NTFS sync script, .gdignore guards, and prune obsolete prototypes |
| `7ffa57fa` | 2026-12-13 | 何承泽 | 扩建悲伤第二关沉没回廊，对齐愤怒熔炉露台的战场尺度 (#417) |
| `3d0241f2` | 2026-12-13 | 何承泽 | 悲伤水庭加入负钟人和送灯人，保留四敌阵容并按位置增援 (#415) |
| `0ade3573` | 2026-12-13 | 何承泽 | Merge pull request #413 from KADG777/art/sloth-escapement |
| `5622418d` | 2026-12-13 | 何承泽 | Expand Sloth's counterweight court into three position-triggered encounters |
| `38e2e302` | 2026-12-13 | 何承泽 | Frame Sloth's clock with a solar dial and suspended hourglasses (#411) |
| `9096249b` | 2026-12-13 | 何承泽 | Light Sorrow's rain courts and detail the farewell bell and rose vault (#409) |
| `0138786f` | 2026-12-13 | 何承泽 | Merge pull request #407 from KADG777/art/wrath-furnace-terraces |
| `65a3802f` | 2026-12-13 | 何承泽 | Detail the Wrath kiln and terraces with suspended ironwork, fired glaze and drifting ash |
| `e562d055` | 2026-12-12 | 何承泽 | Update Wrath integration tests for the divided kiln |
| `afd2a5e9` | 2026-12-12 | 何承泽 | Rebuild Wrath rooms around the Furnace Terraces |
| `e44e0cc8` | 2026-12-10 | 张琰翔 | feat(boss): rework Fear/Sorrow/Pride FPS anti-camping pressure and align base HP (#405) |
| `fa4d1bc6` | 2026-12-10 | 张琰翔 | feat(boss): dedicated Depth 0-3 Boss scaling and Sloth/Wrath FPS anti-camp rework (#404) |
| `1d604eed` | 2026-12-10 | 张琰翔 | feat(rest,pulse): 50% max-HP rest fountain and default Base Mind Pulse (C) (#403) |
| `4444aaf0` | 2026-12-10 | 张琰翔 | fix(hammer,ui): remove invalid _door_selected crash and prevent Picker glossary right-column collapse (#402) |
| `84e9d9f2` | 2026-12-10 | 张琰翔 | fix(ci): align SlothAttack warning/Recluse cast_attack and M5 Corroder glob speed (#401) |
| `bd0eb338` | 2026-12-10 | 张琰翔 | feat(enemies): four-realm enemy identity rework & explicit 4-realm counter loop (#400) |
| `2bfd9dd1` | 2026-12-10 | 张琰翔 | fix(tests): adapt wrath_realm_test tank HP and realm_stage_test multi-wave clear (#399) |
| `9a8e60ec` | 2026-12-10 | 张琰翔 | chore(tests): add Godot 4.7.2 .gd.uid files for balance & boon pool tests (#398) |
| `f53658d8` | 2026-12-10 | 张琰翔 | feat(combat,boons): remove 50 base shield, rebalance Depth 0-3 curve, and enforce rules (#397) |
| `9d354d37` | 2026-12-10 | 张琰翔 | feat(visuals): Sorrow S3 Elegy Cloister architecture and anti-plastic VFX overhaul (#396) |
| `1d066f9e` | 2026-12-09 | 章家齐 | fix(weapons): 取消霰弹枪 H4「后坐跃迁」的免耗弹药效果 (#382) |
| `49aaa400` | 2026-12-09 | 章家齐 | fix(fear): prevent Fear enemies from walking or pouncing off ledges while preserving knockback drops |
| `0d4e4eda` | 2026-12-09 | 章家齐 | fix(fear): add vaulted ceiling and gable peak colliders to prevent roof escape (#383) |
| `ae2cbc8c` | 2026-12-09 | 章家齐 | fix(fear): put FearDecoy hitbox on DECOY_HITBOXES so player shots pass through (#381) |
| `a71cd74d` | 2026-12-09 | 张琰翔 | feat(balance): rebalance combat numbers, defense, crit/weakpoints, and boon rarity (#395) |
| `d276c3d8` | 2026-12-09 | 张琰翔 | feat(portal): roll out batched Obsidian Astrolabe portals across combat doors, StasisHub, and rooms (#394) |
| `2daae7c6` | 2026-12-09 | 张琰翔 | feat(hub,armory): empty-hand StasisHub entry, armory pickup clearing, and unarmed handling (#393) |
| `535bb30a` | 2026-12-09 | 张琰翔 | Merge pull request #391 from kyrie21z/chore/update-pr-checks-ci |
| `248cf550` | 2026-12-09 | 张琰翔 | docs(weekly): add WEEK-13 development report (#392) |
| `7ea2b524` | 2026-12-08 | 张琰翔 | test: restore missing .gd.uid files and update 7 outdated headless tests |
| `cb1624de` | 2026-12-08 | 张琰翔 | ci: modernize PR review checks with sharded parallel tests and import caching |
