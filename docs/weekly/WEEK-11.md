# WEEK-11 开发周报

> 教学周第 11 周。覆盖 2026-11-19 至 2026-11-25 的单周增量开发。

## 一、基本信息

| 项目 | 内容 |
| --- | --- |
| 教学周 | 第 11 周（`WEEK-11`） |
| 文档类型 | 单周增量 |
| 统计区间 | 2026-11-19 — 2026-11-25（共 7 天，其中 5 天有提交；另含 11-18 截稿后收尾提交 `c25e997`、`5b1012c`、`8528ac1`） |
| 提交数 | 33 次（普通提交 33 次，合并提交 0 次） |
| 起止提交 | `c25e997`（2026-11-18）→ `40f7521`（2026-11-25） |
| 改动规模 | 487 个文件，+28,191 / −2,997 行（`git diff --shortstat c5e6aa6..40f7521`） |
| 引擎 | Godot 4.7.2（Forward+，Jolt 物理） |
| 分支 | `main`（与 `origin/main` 同步） |
| 小组编号 | 1 |
| 文档负责人 | 张琰翔 |
| 运行日期 | 2026-11-25 |

上一份周报 WEEK-10 统计至 2026-11-18 提交 `c5e6aa6`；同日后续的 3 次双手持枪与 Blender 握持造型提交（`c25e997`、`5b1012c`、`8528ac1`）未计入 WEEK-10，一并归入本周增量。

## 二、本周目标

1. **四大领域场景全面重塑与环境机制落地**：完成愤怒「裂瓷熔窑」、悲伤「沉没回廊」、恐惧「紫色城堡内殿」与怠惰「搁置修钟场」美术与关卡重构，接入熔岩坑、周期性漩涡吸附/冲刺脱困及怠惰减速阵禁冲。
2. **战斗手感、晶体光学与难度曲线升级**：完成主角双手持枪握持造型、SUPERHOT 切面晶体光学与枪械/皇冠重塑、打击感与浮空伤害数字、暴怒穿刺者重做与沉睡子弹时间视觉，并推进战役难度曲线 Phase A/B 与 5 场 Boss 战重设计。
3. **UI 架构改版与大厅体验**：落地 Architectural Editorial 风格 HUD/菜单、3D 皇冠半身像标题页、局中断点续玩与静滞之门大厅（Stasis Hub）。

## 三、开发与改进

### 3.1 四大领域场景重构与地形机制（11-20 — 11-25，7 次提交）

- `82720c3`（#239）、`6764fee`（#240）：构建愤怒「裂瓷熔窑」并应用于正式战役两间愤怒战斗房，调整守卫站位与交战路线。（[熔窑证明](../proof/wrath-cracked-kiln/README.md)、[守卫复验](../proof/wrath-cracked-kiln/foundry/README.md)）
- `65faa2a`（#248）：构建悲伤「沉没回廊」应用于悲伤前两关，保留 0.14 米浅水反射、涉水涟漪与外侧三道溢流。（[证明](../proof/sorrow-flooded-court/README.md)）
- `ac41094`（#254）：为愤怒与悲伤前两关增加地表细节，愤怒接入三处发亮熔岩坑（触地 12 伤、每 0.65 秒持续灼伤）与裂瓷石柱，悲伤接入半沉湿石柱与残墙。（[证明](../proof/arena-floor-details/README.md)）
- `3f67010`（#255）、`cac091a`（#286）：悲伤前两关新增每 5 秒生成、持续 15 秒的周期性漩涡（半径 2.6 米，核心 0.8 米拉扯下沉、需冲刺脱困）；怠惰减速阵内禁用冲刺但保留充能。（[初版漩涡](../proof/whirlpool-stasis/README.md)、[漩涡脱困](../proof/sorrow-vortex-escape/README.md)）
- `1e3d56b`（#285）、`a2b1faf`（#294）：重构恐惧两间战斗房与「审判之瞳」Boss 房为高拱顶紫色城堡内殿（含 18 级石阶与 2.9 米抬高出口平台），并修复恐惧天赋球悬停高度以锚定抬高地面。（[证明](../proof/fear-violet-castle/README.md)）
- `9c613b1`（#289）：重塑怠惰三间正式房为搁置的修钟场（厚石钟壳、旧金断齿轮、悬链与 8.4 秒停滞巨钟）。（[证明](../proof/sloth-last-tick/README.md)）

### 3.2 战斗系统、Boss 重设计与难度曲线（11-22 — 11-25，12 次提交）

- `dc13274`（#250）、`e0d272a`（#295）：全面改版受击/击杀打击感反馈与敌人头顶血条，接入屏幕空间浮空伤害数字 `DamageNumbers`。
- `caa34df`（#262）、`9535c99`（#263）、`16130e2`（#264）、`fc7394c`（#278）：完成难度曲线 Phase A（3D 深度缩放、怠惰加速、骄傲调优、碎片上限）与 Phase B（多波次密度、护盾精英怪、Boss 二阶段与控制递减 CC DR），并同步 `fear_hitches_test` 碰撞掩码与 3D 缩放断言。
- `f8d43e6`（#281）、`d7c6820`（#282）、`228f187`（#291）：抬高玩家跳跃顶点以越过暴怒冲击波；将暴怒穿刺者重做为持续冲锋强敌，并使其受击获得狂暴层数。
- `859122a`（#287）、`aa93637`（#292）：将子弹生成锚定至枪口并按枪械核心赐福染色弹道、锐化 ADS 聚焦；实现沉睡共鸣的全屏子弹时间视觉效果。
- `c25d5b7`（#293）、`40f7521`（#296）：围绕主动压迫感与心魔主题重设计全部 5 场 Boss 战，并为悲伤巨碑（`SorrowMonolith`）新增主动漩涡技能。

### 3.3 美术重塑、UI 改版与语音更新（11-18 — 11-24，14 次提交）

- `c25e997`（#234）、`5b1012c`（#236）、`8528ac1`（#238）：为主角手枪接入双手持枪姿态，在 Blender 中制作握持造型并修复枪托接触与佩戴皇冠可见性。
- `47eb816`（#280）、`70fad78`（#283）、`2e6d6aa`（#284）：统一 SUPERHOT 切面晶体光学材质、黑曜石武器与 3D 碎裂效果；重塑 `CrownModel` 为紧凑 A3 金晶皇冠，重塑 `ObsidianPistolView` 为 S2 切面并挂载枪械赐福灯条。
- `51dc601`（#249）：将骄傲皇冠语音替换为 VoxCPM2 `quiet_01` 原创合成音色，并将 `CrownVoiceDSP` 限定于开场播报。
- `6e9cdb6`（#251）、`cfbeb46`（#252）、`b123541`（#253）、`1e574c5`（#279）：以 Architectural Editorial 风格重设计 HUD 与菜单、修复 `LoreDiary` 1080p 阅读边距、为全 Boss 关卡 HUD 增加实时血量与状态徽章，并落地 3D 皇冠半身像标题屏、局中房间断点续玩与静滞之门大厅。（[视觉核查](../proof/issue-271/README.md)）

## 四、验证结果

### 4.1 `docs/proof/` 已有验证记录

- **愤怒裂瓷熔窑**（2026-11-20，[wrath-cracked-kiln](../proof/wrath-cracked-kiln/README.md)）：原生 28 项通过；无界面愤怒敌人 28 项、正式房间 27 项、愤怒 Boss 23 项、完整战役 98 项全部通过。
- **悲伤沉没回廊**（2026-11-22，[sorrow-flooded-court](../proof/sorrow-flooded-court/README.md)）：Godot 4.7.2 Forward+ 1280×720 原生 29 项通过，6 组无界面回归共 199 项通过。
- **愤怒/悲伤地形与漩涡机制**（2026-11-23 — 2026-11-25，[arena-floor-details](../proof/arena-floor-details/README.md)、[whirlpool-stasis](../proof/whirlpool-stasis/README.md)、[sorrow-vortex-escape](../proof/sorrow-vortex-escape/README.md)）：悲伤漩涡脱困 72 项原生检查通过（含逆流吸入、低头冲刺脱困与视角恢复）；怠惰阵内禁冲 65 项通过。
- **恐惧紫色城堡内殿**（2026-11-25，[fear-violet-castle](../proof/fear-violet-castle/README.md)）：Godot 4.7.2 Forward+ 原生 65 项通过，6 组回归共 302 项通过（覆盖台阶导航、双侧虚空、追魂与 Boss）。
- **怠惰修钟场**（2026-11-25，[sloth-last-tick](../proof/sloth-last-tick/README.md)）：Godot 4.7.2 Forward+ 原生 6 机位截图、掩体挡枪、两侧冲刺与导航检查通过。
- **标题页与静滞之门大厅**（2026-11-23，[issue-271](../proof/issue-271/README.md)）：Godot 4.7.2 Forward+ 非 headless 原生截图（1920×1080 标题页与 1280×720 大厅）完成核查。

### 4.2 本次新跑检查（2026-11-25，基于 `40f7521`）

```bash
godot --headless --fixed-fps 60 --path . res://tests/fixture_test.tscn
godot --headless --path . res://tests/campaign_realms_test.tscn
```

- `fixture_test.tscn`：通过（`ALL PASSED (0 failed)`；`FX-001` 1962 ticks 哈希 `5e67d78c7051eb35`，`FX-002` 878 ticks 哈希 `41300f91563dce25`，双次复现哈希一致）。
- `campaign_realms_test.tscn`：通过（`ALL PASSED (165 checks)`，含 12 房遍历、深度波次与精英配额递增、四碎片与第四级身躯裂痕）。

## 五、问题与决策

- **策略决策**：本周无新增 ADR；核心系统沿用既有设计边界与难度曲线 Phase A/B 规格（`.specs/difficulty-curve-phase-b/`）。
- **已知限制**：
  1. 悲伤漩涡脱困与怠惰修钟场在自由混战下的实战难度体感与低配置帧率表现仍待真人试玩确认（[sorrow-vortex-escape](../proof/sorrow-vortex-escape/README.md)、[sloth-last-tick](../proof/sloth-last-tick/README.md)）。
  2. 工作区存在未追踪的本地审计/规格目录 `.audit/` 与 `.specs/difficulty-curve-phase-b/`，未纳入本次提交。

## 六、下周计划

| 计划项 | 负责人 |
| --- | --- |
| 组织全流程真人试玩，验收新版 5 场 Boss 战、Phase B 难度曲线与四领域新地形机制手感 | 张琰翔 |
| 根据试玩反馈微调悲伤漩涡吸附强度、熔岩坑伤害节奏及怠惰/恐惧新守卫数值 | 何承泽 |
| 核对新版枪口弹道染色、穿刺者狂暴层数与沉睡子弹时间视觉在实战中的可读性 | 章家齐 |
| 清理本地临时目录并收敛未闭环的试玩平衡项 | 张琰翔 |

## 七、个人贡献

| 成员 | 本周具体任务 | 完成产出 | 核验依据 | 下周任务 |
| --- | --- | --- | --- | --- |
| 张琰翔 | 制作主角双手持枪与 Blender 握持造型；替换骄傲皇冠语音；重做打击感、血条与伤害数字；完成 Architectural Editorial UI、标题半身像与静滞大厅；落地难度曲线 Phase A/B、SUPERHOT 晶体/武器/皇冠重塑及 5 场 Boss 战重设计 | 双手持枪与 Blender 握持资源；VoxCPM2 语音；`DamageNumbers` 与血条/打击感系统；3D 标题与静滞大厅；Phase A/B 测试与 5 场 Boss 重设计 | `Yanxiang Zhang`；提交 `c25e997` `5b1012c` `8528ac1` `51dc601` `dc13274` `6e9cdb6` `cfbeb46` `b123541` `caa34df` `9535c99` `16130e2` `fc7394c` `1e574c5` `47eb816` `70fad78` `2e6d6aa` `c25d5b7` `a2b1faf` `e0d272a` `40f7521`；[issue-271](../proof/issue-271/README.md) | 组织全流程真人试玩并收敛平衡项 |
| 何承泽 | 重构愤怒裂瓷熔窑、悲伤沉没回廊、恐惧紫色城堡内殿与怠惰修钟场；为愤怒与悲伤加入熔岩坑及石柱掩体；实现悲伤周期性漩涡、核心下沉冲刺脱困与怠惰阵内禁冲 | 四大领域新版场景与 `tools/launch_fear_castle.cmd`；熔岩坑与石柱碰撞掩体；漩涡吸附/脱困与怠惰禁冲逻辑及全套原生证明 | `KADG`；提交 `82720c3` `6764fee` `65faa2a` `ac41094` `3f67010` `1e3d56b` `cac091a` `9c613b1`；[wrath-cracked-kiln](../proof/wrath-cracked-kiln/README.md)、[sorrow-flooded-court](../proof/sorrow-flooded-court/README.md)、[arena-floor-details](../proof/arena-floor-details/README.md)、[sorrow-vortex-escape](../proof/sorrow-vortex-escape/README.md)、[fear-violet-castle](../proof/fear-violet-castle/README.md)、[sloth-last-tick](../proof/sloth-last-tick/README.md) | 根据试玩反馈微调漩涡、熔岩与守卫数值 |
| 章家齐 | 抬高玩家跳跃顶点以越过暴怒冲击波；重做暴怒穿刺者为持续冲锋强敌并加入受击叠狂暴；修复子弹枪口锚点、按枪核染色弹道与锐利 ADS；实现沉睡共鸣全屏子弹时间视觉 | 跳跃高度调整；新版暴怒穿刺者 AI 与狂暴层数机制；枪口锚点弹道与 ADS 表现；沉睡共鸣全屏子弹时间着色反馈 | `MRTODAYY`；提交 `f8d43e6` `d7c6820` `859122a` `aa93637` `228f187` | 核对枪口弹道、穿刺者狂暴与子弹时间可读性 |

## 附录 A：提交清单（33 次，按时间倒序）

| 提交 | 日期 | 作者 | 说明 |
| --- | --- | --- | --- |
| `40f7521` | 2026-11-25 | 张琰翔 | feat(boss): add active whirlpool skill to SorrowMonolith (#296) |
| `e0d272a` | 2026-11-25 | 张琰翔 | feat(ui): wire screen-space DamageNumbers into CombatFeedbackLayer (#295) |
| `a2b1faf` | 2026-11-25 | 张琰翔 | fix(fear): anchor talent orb hover height to elevated exit floor (#294) |
| `228f187` | 2026-11-25 | 章家齐 | feat(wrath): piercer gains a frenzy stack from taking damage (#291) |
| `aa93637` | 2026-11-25 | 章家齐 | feat(ui): 沉睡共鸣的全屏子弹时间视觉 (#292) |
| `c25d5b7` | 2026-11-25 | 张琰翔 | feat(boss): redesign all 5 boss fights for active pressure and mind-freak themes (#293) |
| `9c613b1` | 2026-11-25 | 何承泽 | Build the Sloth clock and abandoned repair yard (#289) |
| `859122a` | 2026-11-25 | 章家齐 | fix(visuals): anchor rounds to the muzzle, tint tracers by gun core, sharp ADS (#287) |
| `cac091a` | 2026-11-25 | 何承泽 | Make Sorrow vortex cores trap players until they dash (#286) |
| `1e3d56b` | 2026-11-25 | 何承泽 | Rebuild Fear as a vaulted violet castle (#285) |
| `2e6d6aa` | 2026-11-24 | 张琰翔 | art(weapons): remodel ObsidianPistolView to SUPERHOT S2 facets with gun boon strips (#284) |
| `d7c6820` | 2026-11-24 | 章家齐 | feat(wrath): rework the piercer into a relentless charger; adjust accumulator (#282) |
| `70fad78` | 2026-11-24 | 张琰翔 | art(crown): remodel CrownModel as a compact A3 gold crystal crown (#283) |
| `f8d43e6` | 2026-11-24 | 章家齐 | fix(player): raise jump apex above the wrath shockwave height test (#281) |
| `47eb816` | 2026-11-24 | 张琰翔 | art(crystal): unify SUPERHOT cut-crystal optics, obsidian weapons, and 3D fractures (#280) |
| `1e574c5` | 2026-11-23 | 张琰翔 | feat(ui,hub): add 3D crowned bust title screen, mid-run room resume & Stasis Hub (#271) (#279) |
| `fc7394c` | 2026-11-23 | 张琰翔 | feat(campaign): Phase B difficulty curve — multi-wave density, shielded elites, Boss Phase 2 & CC DR (#265) (#278) |
| `16130e2` | 2026-11-23 | 张琰翔 | fix(tests): align fear_hitches_test with 3D realm scaling and clear collision mask warnings (#264) |
| `9535c99` | 2026-11-23 | 张琰翔 | feat(campaign): overhaul Phase A difficulty curve and combat pacing (#263) |
| `caa34df` | 2026-11-23 | 张琰翔 | feat(campaign): Phase A difficulty curve overhaul — 3D depth scaling, Sloth haste, Pride tuning & fragment caps (#256) (#262) |
| `3f67010` | 2026-11-23 | 何承泽 | Add recurring Sorrow whirlpools and block dash inside Sloth fields (#255) |
| `ac41094` | 2026-11-23 | 何承泽 | Add lava hazards and stone cover to Wrath and Sorrow arenas (#254) |
| `b123541` | 2026-11-22 | 张琰翔 | feat(ui): adapt all boss stage HUDs with live HP readouts and state badges (#253) |
| `cfbeb46` | 2026-11-22 | 张琰翔 | fix(ui): restore LoreDiary 1080p reading margins and add proof script uid (#252) |
| `6e9cdb6` | 2026-11-22 | 张琰翔 | feat(ui): redesign HUD and menus in Architectural Editorial style (#251) |
| `dc13274` | 2026-11-22 | 张琰翔 | feat: combat hit-feel overhaul and enemy overhead health bars (#241) (#250) |
| `65faa2a` | 2026-11-22 | 何承泽 | Build the flooded court for both Sorrow campaign rooms (#248) |
| `51dc601` | 2026-11-22 | 张琰翔 | feat: replace Pride crown voice with VoxCPM2 quiet_01 and keep CrownVoiceDSP opening-only (#249) |
| `6764fee` | 2026-11-20 | 何承泽 | Use the cracked kiln for both Wrath campaign rooms (#240) |
| `82720c3` | 2026-11-20 | 何承泽 | Build the Wrath kiln and tune its guards (#239) |
| `8528ac1` | 2026-11-18 | 张琰翔 | Author protagonist grip shapes in Blender (#238) |
| `5b1012c` | 2026-11-18 | 张琰翔 | Fix pistol grip contact and worn crown visibility (#236) |
| `c25e997` | 2026-11-18 | 张琰翔 | Use a two-handed stance for the protagonist pistol (#234) |
