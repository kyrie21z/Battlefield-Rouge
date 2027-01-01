# WEEK-15 开发周报

> 教学周第 15 周。覆盖 `WEEK-14`（截至 `da6a0a80`，2026-12-16）之后至本次复盘（`origin/main` `341a0c34`，2026-12-22）的全部增量开发。

## 一、基本信息

| 项目 | 内容 |
| --- | --- |
| 教学周 | 第 15 周（`WEEK-15`） |
| 文档类型 | 单周增量 |
| 统计区间 | 2026-12-16 — 2026-12-22（`da6a0a80..origin/main`，共 67 次提交） |
| 提交数 | 67 次（普通提交 59 次，合并提交 8 次：`e4f8d9ee`、`a17bbca4`、`348efbae`、`98085ba2`、`620b6d1f`、`dd58f565`、`e273cf86`、`1b7f0041`） |
| 起止提交 | `db724686`（2026-12-16，`da6a0a80` 之后首个提交）→ `341a0c34`（2026-12-22，`origin/main` 当前顶端） |
| 改动规模 | 570 个文件，+40,181 / −6,272 行（`git diff --shortstat da6a0a80..origin/main`） |
| 引擎 | Godot 4.7.2（Forward+，Jolt 物理） |
| 分支 | `origin/main`（`341a0c34`） |
| 小组编号 | 1 |
| 文档负责人 | 张琰翔 |
| 运行日期 | 2026-12-23 |

## 二、本周目标

1. **三层导航、武器手感与 VFX 体系升级**：落地 P0–P2 双 navmap 与 3D 战术 EQS 导航；重做五把武器双段后坐力与立体声 CC0 音效；推进 P0–P2 光学基准、枪口闪光与四域敌人特效。
2. **关卡美术与交互通道打磨**：重做恐惧 Boss 房蚀月审判庭与愤怒第二关炉喉台细节；修复悲伤双关出口遮挡、五套第一人称手型贴合与霰弹枪弹迹穿过枪身问题。
3. **赐福、首领房选择与复活过场收口**：上线皇冠律令武器联律 12 张配对卡、首领房门二选一、复活碎裂重组过场、终局 Boss 坠落修复与极简 HUD/标题字标改造。

## 三、开发与改进

### 3.1 导航、战斗手感与 P0–P2 VFX 体系（12-16 — 12-17，张琰翔）

- `7da4366e`、`92069fa4`、`f873d4da`（#469 / #478 / #479 / #480）：完成 P0 双 navmap 与 Jolt 台阶攀爬、P1 3D 战术 EQS 与 FlipTile 即时避障、P2 立体 `NavigationLink3D` 与 L1–L4 反卡死，接入 12 地图净空审计与 50 路线 CI 门禁。
- `08ed1e32`（#481）：重做五把武器双段后坐力、枪感曲线与混合立体声 CC0 瞬态音效，新增靶场测试 `tests/gunfeel_audio_overhaul_test.tscn`。
- `65a35c41`、`7936f2d1`、`b14d74b1`（#497 / #498 / #499）：落地 VFX P0 光学基准与 `BastionHalo`、P1 两帧枪口火光与四层受击/灼痕、P2 怠惰水晶护盾与三层爆破、墨池和拉伸粒子。
- `5fd2ea33`、`a577cbb9`（#466 / #473）：新增四域程序化移动骨骼动画，修复减速帧重置、观察者枢轴偏移与悲伤袖口穿模。
- `d52d979b`、`e61c5c16`、`78b1f4f1`、`25777d8f`（#455 / #458 / #462 / #471）：增加受击无敌帧、防秒杀保护与爆头免疫；重做悲伤腐蚀者伏击预警、第 0 波出生安全区与愤怒漩涡直线冲刺；`9c616200`（#476）补齐开场延迟接线。
- `14c611db`、`a4816cbd`（#467 / #474）：重做全部 6 张双重赐福并接入实时心魔循环，修复首轮评审 P1 问题。
- `27d8d82b`、`86172cd3`、`aa209ebf`、`b0880ef0`（#460 / #461 / #464 / #468）：清理怠惰蓝色特效泄漏，重做锚点琥珀壁垒连线；接地悲伤泪爆锚点并统一激光灼痕配色。

### 3.2 标题 UI、商店交互与实体碰撞修复（12-16、12-22，张琰翔）

- `db724686`、`59290456`、`7c7f4afa`、`341a0c34`（#451 / #452 / #453 / #516）：上线 Hades × FPS 无边框极简 HUD 与静滞枢纽自适应布局；重构主标题与弹窗装饰，最终以 D1-b 水晶子弹字标替换旧 Logo 并统一标题卡片。
- `3eb323ce`、`6bd62891`、`2206d7ac`、`c5fe7dbb`（#454 / #457 / #463 / #470）：实现清场三段慢动作与音频低通抽吸；优化地面裂隙渐进展开与多波次池确定性；新增深渊坠落死亡下坠动画。
- `528fd096`、`62962478`、`cf7af07f`、`3ffcac53`（#459 / #465 / #472 / #475）：商店上线水晶天赋球、共鸣果实 3D 模型与图标货币，对齐神池锁定规则；统一视线与距离焦点仲裁。
- `e331f44c`、`27341a4a`、`41c97036`、`4f733e2c`、`b04cd926`、`804ed389`（#510–#515）：移除精英/小头目血条与敌人头顶文字、数值倒计时 `Label3D` 及玩家可见锤子互斥提示；修复 `ObsidianAstrolabePortal`、`SongWhale` 实体碰撞及 `_tick_embedded_clusters` 实例有效性检查。

### 3.3 关卡美术重塑、手型贴合与散射/出口修复（12-17 — 12-21，何承泽）

- `5b0dae32`（#507 / #508）：将恐惧 Boss 房重构为「蚀月审判庭」（悬冠、蒙眼石像、深井锁链与月蚀玫瑰窗），保留原有碰撞与规则。（[证明](../proof/fear-tribunal/README.md)）
- `d75a5afd`（#500 / #501）：细化愤怒第二关炉喉台的吊装庭院、东侧熔渣渠磨机与圆形大炉门铁栅熔流，剥夺愤怒时熄火可恢复。（[证明](../proof/wrath-terrace-relief/README.md)）
- `73a10551`（#484）：重构五套第一人称水晶手型贴合（步枪、霰弹枪、加特林、激光枪、黑晶手枪），覆盖 −80° 至 +80° 俯仰角与重组帧。（[证明](../proof/hand-fit/README.md)）
- `700f045c`（#486 / #489）：清理悲伤两张普通关的出口柱体、石碑与雕像基座遮挡。（[证明](../proof/sorrow-exit-clearance/README.md)）
- `82ce2d03`（#482 / #485）：同心魔赠礼与重抽时保持空核心槽位可选。（[证明](../proof/boon-open-slots/README.md)）
- `67510f1b`、`ca2dfc24`（#488 / #491 / #494）：修复「冲击重炮」丢失碎晶霰弹枪 8 颗散射弹丸的问题，并修正「扇幕广域」弹迹穿过枪身与横移拖影。（[证明](../proof/wrath-scatter/README.md)、[证明](../proof/shotgun-fan/README.md)）

### 3.4 皇冠联律、首领房门、复活过场与终局修复（12-17 — 12-22，章家齐）

- `95297633`、`294eaf4a`（PR #503 `e4f8d9ee`）：新增皇冠律令·武器联律 12 张有向配对卡与心魔色联律反馈；精简捆绑的易伤系统并理清稀有度文案。
- `66745d7c`（PR #505 `348efbae`）：第 4 战房首领出口增加差异化选择（「直闯首领·共振升级」与「首领侧门·侧翼入场」），接入存档快照与 schema 校验。
- `91d62461`、`19d87bc4`、`026f19d4`、`4bf57991`（#487 / #492 / #493 / #495）：复活天赋触发死亡碎裂→晶体重组过场，同侧无缝镜头交接、1 秒无敌与待机站姿收束，清除深渊翻滚残留并使地面碎片贴地对齐槽位。
- `88354d42`、`22f72210`（#504 / #506）：终局完美替身按主角装备的领域心魔召唤对应小怪；重组独白新增「跳过对话」按钮。
- `84e82ac6`、`f62052c6`、`df0aae64`（#424 / #502 / #509）：修复终局 Boss 关坠落不回平台与缺少深渊死亡演出的问题；坠落虚空惩罚伤害由 30 降至 20 并同步 `final_boss_fall_test` 断言。
- `c7c72650`（#483）：锁定有色天赋球的首抽与重抽在对应领域池内。

## 四、验证结果

### 4.1 `docs/proof/` 已有验证记录

- **2026-12-17**，[hand-fit](../proof/hand-fit/README.md)：5 套武器 × 170 姿态共 850 姿态、1,700 份左右手样本通过三角形相交与 3 mm 贴合检查；23 组武器/手型/军械库无界面测试全部 PASS（`m5_weapon_aspects` 101 项断言通过）。
- **2026-12-17**，[boon-open-slots](../proof/boon-open-slots/README.md)：1,024 轮对照中，普通奖励缺少空槽核心由 276 降至 0、精英稀有及以上由 1,024 降至 0，覆盖 48/48 组合；`boon_offers_test` 与 `shop_crystal_orbs_test` 通过并附原生截图。
- **2026-12-17**，[sorrow-exit-clearance](../proof/sorrow-exit-clearance/README.md)：`m2_multi_door_flow_test` 由 12 项失败修复为 83 项通过；两间房 12 次自动步行按 F 均聚焦正确门扉；10 组无界面回归覆盖 12 地图与 50 路线。
- **2026-12-17**，[wrath-scatter](../proof/wrath-scatter/README.md)：固定种子 488 下「冲击重炮」完整保留默认 8 / 扇幕 14 / 独头 1 颗散射（双膛齐鸣翻倍），`m3_ballistic_hammers_test` 通过。
- **2026-12-17**，[shotgun-fan](../proof/shotgun-fan/README.md)：验证 14/28 条短弹迹首尾位置、横移与墙面截断，`m3_ballistic_hammers_test` 通过；手枪低弹量声音检查曾偶发失败 1 次，重跑 2 次通过。
- **2026-12-19**，[wrath-terrace-relief](../proof/wrath-terrace-relief/README.md)：9 个无界面测试共 337 项检查通过；入口帧绘制调用 1,261→1,278（图元 225,552→264,762），炉门近景 284→283（图元 122,832→105,056）。
- **2026-12-21**，[fear-tribunal](../proof/fear-tribunal/README.md)：`fear_sanctum_test`、`fear_oculus_test`、`fear_playtest_test` 与原生截图验证通过；入口帧绘制调用 608→632（图元 86,592→184,064）。

### 4.2 新增测试场景与本次本地检查

- 区间内新增 `tests/*_test.tscn` 共 28 个，涵盖 `nav_p0`–`nav_p2`、`vfx_p0`–`vfx_p2`、`gunfeel_audio_overhaul`、`hades_minimal_hud`、`revive_cinematic`、`boss_door_choices`、`doppelganger_minions`、`body_reassembly_skip`、`final_boss_fall`、`portal_collision`、`sorrow_whale_collision` 等。
- 本次在本地（`341a0c34`，与 `origin/main` 同步）尝试运行 `godot --headless --path . res://tests/final_boss_fall_test.tscn` 与 `portal_collision_test.tscn`，因超过 60 秒未返回已主动中止，本次本地无界面运行结果：**未验证**。以上验证结论均以 4.1 的 `docs/proof/` 已有日志为准。

## 五、问题与决策

- 本周 `docs/adr/` 无新增或修改（`git diff --name-status da6a0a80..origin/main -- docs/adr` 为空）。关键工程取舍记录在提交说明与 `docs/proof/` 中：
  1. 武器联律移除捆绑的易伤系统，改为 12 张有向配对卡与心魔色视觉/音效反馈，不弹文字横幅（`95297633`、`294eaf4a`）。
  2. 恐惧蚀月审判庭与愤怒炉喉台均保留原有碰撞与规则，静态装饰分组合批，状态变化随剥夺动态驱动（`5b0dae32`、`d75a5afd`）。
  3. 坠落虚空惩罚伤害由 30 降至 20（`f62052c6`），`fear-tribunal` 说明文档中仍提及旧的 30 血文案，后续同步文档。
- **已知限制**：
  1. 多个 `docs/proof/` 记录仍提示退出时存在 7 个 Texture RID 未释放警告、导航体素取整提示与偶发 ObjectDB 实例清理警告。
  2. `fear-tribunal`、`wrath-terrace-relief`、`hand-fit`、`sorrow-exit-clearance`、`wrath-scatter`、`shotgun-fan` 均尚未完成人工完整通关与低配显卡持续战斗帧率压测。
  3. 本周新增的 P0–P2 导航、P0–P2 VFX、极简 HUD 与标题字标等改动尚无独立的 `docs/proof/` 图文日志目录（对应自动化测试已入 `tests/`）。

## 六、下周计划

| 计划项 | 负责人 |
| --- | --- |
| 补齐本地 `--import` 后全量复核 28 个新增 `tests/*_test.tscn`，定位无界面命令超时原因并排查退出 Texture RID 泄漏 | 张琰翔 |
| 组织全流程人工试玩（含最高难度、皇冠武器联律与首领侧门/直闯路线），并采样低配设备持续战斗帧率 | 何承泽 |
| 同步 `docs/proof/fear-tribunal/README.md` 中的虚空坠落伤害文案（30→20），跟进终局 Boss 坠落与复活过场实机反馈 | 章家齐 |

## 七、个人贡献

| 成员 | 本周具体任务 | 完成产出 | 核验依据 | 下周任务 |
| --- | --- | --- | --- | --- |
| 张琰翔 | 落地 P0–P2 双 navmap 与 3D 战术 EQS 导航；重做五把武器双段后坐力与立体声 CC0 音效；推进 P0–P2 VFX 光学与敌人特效；重构极简 HUD、D1-b 标题字标与商店 3D 水晶球；修复 `ObsidianAstrolabePortal` 与 `SongWhale` 碰撞、清理敌人头顶文字/倒计时 | `nav_p0`–`nav_p2` 与 `vfx_p0`–`vfx_p2` 测试集、五武器靶场与 CC0 音效、极简 HUD/标题字标、6 张双重赐福重做与实体碰撞修复 | `Yanxiang Zhang`；39 次提交（`341a0c34` `804ed389` `b04cd926` `4f733e2c` `41c97036` `27341a4a` `e331f44c` `b14d74b1` `7936f2d1` `65a35c41` `08ed1e32` `f873d4da` `92069fa4` `7da4366e` `4d0a4fad` `9c616200` `a4816cbd` `62962478` `a577cbb9` `3ffcac53` `78b1f4f1` `c5fe7dbb` `e61c5c16` `86172cd3` `14c611db` `d52d979b` `5fd2ea33` `aa209ebf` `cf7af07f` `528fd096` `27d8d82b` `2206d7ac` `b0880ef0` `6bd62891` `25777d8f` `3eb323ce` `7c7f4afa` `59290456` `db724686`） | 排查本地无界面测试超时与 Texture RID 泄漏，复核新增测试集 |
| 何承泽 | 重构恐惧 Boss 房蚀月审判庭与愤怒第二关炉喉台细节；修复五套第一人称水晶手型贴合；清理悲伤双关出口遮挡；保持同心魔空槽可选；修复霰弹枪「冲击重炮」散射与「扇幕广域」弹迹穿枪身 | 蚀月审判庭与炉喉台正式场景、5 套贴合手型、悲伤出口净空修复及 7 份带前后对照图与验证日志的 proof 目录 | `KADG`；7 次提交（`5b0dae32` `d75a5afd` `ca2dfc24` `67510f1b` `700f045c` `82ce2d03` `73a10551`）；[fear-tribunal](../proof/fear-tribunal/README.md)、[wrath-terrace-relief](../proof/wrath-terrace-relief/README.md)、[hand-fit](../proof/hand-fit/README.md)、[sorrow-exit-clearance](../proof/sorrow-exit-clearance/README.md)、[boon-open-slots](../proof/boon-open-slots/README.md)、[wrath-scatter](../proof/wrath-scatter/README.md)、[shotgun-fan](../proof/shotgun-fan/README.md) | 组织全流程人工试玩与低配持续战斗帧率采样 |
| 章家齐 | 新增皇冠律令·武器联律 12 张配对卡与联律反馈；实现首领房门「直闯首领」与「首领侧门」选择；完成复活天赋死亡碎裂→晶体重组过场与镜头无缝交接；新增终局按装备召唤小怪与跳过对话；修复终局 Boss 坠落与虚空伤害并锁定有色天赋球池 | PR #503 皇冠联律、PR #505 首领房门选择、复活重组过场、跳过对话 UI 及 `final_boss_fall_test` / `boss_door_choices_test` / `revive_cinematic_test` 等测试 | `MRTODAYY` / `MRTODAY`；21 次提交（`e4f8d9ee` `a17bbca4` `348efbae` `98085ba2` `620b6d1f` `df0aae64` `dd58f565` `e273cf86` `f62052c6` `22f72210` `1b7f0041` `66745d7c` `88354d42` `294eaf4a` `95297633` `84e82ac6` `4bf57991` `026f19d4` `19d87bc4` `91d62461` `c7c72650`） | 同步文档虚空伤害文案（30→20），跟进终局坠落与复活过场实机反馈 |

## 附录 A：提交清单（67 次，按时间倒序）

| 提交 | 日期 | 作者 | 说明 |
| --- | --- | --- | --- |
| `341a0c34` | 2026-12-22 | 张琰翔 | art(title): replace MIND FREAK logo with D1-b crystal bullet wordmark and unify title cards (#516) |
| `804ed389` | 2026-12-22 | 张琰翔 | fix(sloth): remove numeric countdown Label3D on SlothChargeMage and LatencyStatus (#515) |
| `e4f8d9ee` | 2026-12-22 | 章家齐 | Merge pull request #503 from kyrie21z/feat/crown-weapon-linkage |
| `a17bbca4` | 2026-12-22 | 章家齐 | Merge remote-tracking branch 'origin/main' into feat/crown-weapon-linkage |
| `348efbae` | 2026-12-22 | 章家齐 | Merge pull request #505 from kyrie21z/feat/boss-door-choices |
| `b04cd926` | 2026-12-22 | 张琰翔 | fix(sorrow): add synced solid hull collision to SongWhale boss (#514) |
| `4f733e2c` | 2026-12-22 | 张琰翔 | fix(portal): add solid collision volume to ObsidianAstrolabePortal (#510) |
| `41c97036` | 2026-12-22 | 张琰翔 | fix(hammers): check is_instance_valid before casting cached objects in _tick_embedded_clusters (#513) |
| `27341a4a` | 2026-12-22 | 张琰翔 | ui(hammer): remove player-facing mutual exclusion notices while keeping pool filtering (#512) |
| `e331f44c` | 2026-12-22 | 张琰翔 | fix(ui): remove overhead text on elite/miniboss bars and enemy VFX, upgrade bars to Obsidian Crystal (#511) |
| `98085ba2` | 2026-12-22 | 章家齐 | Merge remote-tracking branch 'origin/main' into feat/crown-weapon-linkage |
| `620b6d1f` | 2026-12-22 | 章家齐 | Merge remote-tracking branch 'origin/main' into feat/boss-door-choices |
| `df0aae64` | 2026-12-22 | 章家齐 | test(void): sync final_boss_fall_test fall damage expectations to 20 HP (#509) |
| `dd58f565` | 2026-12-22 | 章家齐 | Merge remote-tracking branch 'origin/main' into feat/crown-weapon-linkage |
| `e273cf86` | 2026-12-22 | 章家齐 | Merge remote-tracking branch 'origin/main' into feat/boss-door-choices |
| `f62052c6` | 2026-12-21 | 章家齐 | fix(void): 将坠落虚空惩罚伤害从 30 降至 20 (#424) |
| `5b0dae32` | 2026-12-21 | 何承泽 | art(fear): rebuild the Oculus arena as an eclipse tribunal (#507) (#508) |
| `22f72210` | 2026-12-19 | 章家齐 | feat(climax): 终局回廊重组独白新增「跳过对话」按钮 (#506) |
| `1b7f0041` | 2026-12-19 | 章家齐 | Merge remote-tracking branch 'origin/main' into feat/boss-door-choices |
| `66745d7c` | 2026-12-19 | 章家齐 | feat(doors): 首领房门「直闯首领」奖励与「首领侧门」侧翼入场 |
| `88354d42` | 2026-12-19 | 章家齐 | feat(climax): 完美替身按主角装备的领域心魔召唤对应小怪 (#504) |
| `294eaf4a` | 2026-12-19 | 章家齐 | refactor(pride): drop bundled debuff-fragility system; clarify rarity copy |
| `95297633` | 2026-12-19 | 章家齐 | feat(pride): 皇冠律令·武器联律 12 张有向配对卡与联律反馈 |
| `84e82ac6` | 2026-12-19 | 章家齐 | fix(void): 修复终局 Boss 关卡（完美替身回廊 / 暴怒熔炉谷地）坠落不回平台与缺少深渊死亡演出 (#502) |
| `d75a5afd` | 2026-12-19 | 何承泽 | art(wrath): refine the loading yard, slag channel and furnace gate in room two (#500) (#501) |
| `b14d74b1` | 2026-12-17 | 张琰翔 | feat(vfx): Phase P2 3A Sloth crystal shield, DOOM 3-layer blast, Hades ink pools, stretched particles & enemy VFX polish (#499) |
| `7936f2d1` | 2026-12-17 | 张琰翔 | feat(vfx): Phase P1 weapon 2f muzzle flash & lights, anti-fluorescent laser, 4-layer impact, soot scorch & crystal etch (#498) |
| `65a35c41` | 2026-12-17 | 张琰翔 | feat(vfx): Phase P0 optical base, double-alpha fix, soot smoke, common libs & 3D BastionHalo (#497) |
| `4bf57991` | 2026-12-17 | 章家齐 | fix(player): make the revive camera handoff frame-identical at the cut and return (#495) |
| `026f19d4` | 2026-12-17 | 章家齐 | fix(player): 地面复活碎片贴地汇聚，落点与对应槽位对齐 (#493) |
| `ca2dfc24` | 2026-12-17 | 何承泽 | 修复碎晶霰弹枪「扇幕广域」弹迹穿过枪身和横移拖影 (#494) |
| `19d87bc4` | 2026-12-17 | 章家齐 | fix(player): clear the abyss plunge tumble before the revive reassembly (#492) |
| `67510f1b` | 2026-12-17 | 何承泽 | fix(wrath): preserve each shotgun pellet and its scatter with Impact Cannon (#488) (#491) |
| `91d62461` | 2026-12-17 | 章家齐 | feat(player): 复活天赋触发 死亡碎裂→晶体重组 过场（同侧无缝镜头 + 1 秒无敌 + 待机站姿） (#487) |
| `700f045c` | 2026-12-17 | 何承泽 | fix(sorrow): clear the approach to each exit in both flooded courts (#486) (#489) |
| `82ce2d03` | 2026-12-17 | 何承泽 | fix(boons): keep open core slots available on same-realm gifts and rerolls (#482) (#485) |
| `73a10551` | 2026-12-17 | 何承泽 | fix(art): fit crystal hands to five first-person models through pitch and reassembly (#484) |
| `c7c72650` | 2026-12-17 | 章家齐 | fix(boons): lock colored orb offers and rerolls to the orb's realm (#483) |
| `08ed1e32` | 2026-12-16 | 张琰翔 | feat(weapons): overhaul 5-weapon gunfeel, two-stage recoil, and hybrid stereo CC0 audio (#481) |
| `f873d4da` | 2026-12-16 | 张琰翔 | feat(nav): P2 stereo NavigationLink3D, L1-L4 zero-pop unstuck, 12-map audit & 50-route CI gate (#480) |
| `92069fa4` | 2026-12-16 | 张琰翔 | feat(nav): P1 3D tactical EQS, 4-realm & Wrath trench state machine, and FlipTile instant avoidance (#479) |
| `7da4366e` | 2026-12-16 | 张琰翔 | feat(nav): P0 dual navmaps, Jolt stair-stepping, Context Steering & Wrath clearance (#469) (#478) |
| `4d0a4fad` | 2026-12-16 | 张琰翔 | test(sorrow): await player hurt_grace expiration between sequential hits (#477) |
| `9c616200` | 2026-12-16 | 张琰翔 | fix(sorrow): wire opening_delay into Sunken tidal_cooldown (PR #471 P1) (#476) |
| `a4816cbd` | 2026-12-16 | 张琰翔 | fix(boons): address Carbon Round-1 P1 findings across dual boons (#474) |
| `62962478` | 2026-12-16 | 张琰翔 | fix(shop): align shop boon_realm selection with god-pool lock and full-slot depletion (#475) |
| `a577cbb9` | 2026-12-16 | 张琰翔 | fix(enemy): resolve Carbon R1 P1 deceleration clip reset, watcher pivot offset, and sorrow regalia sleeve clipping (#473) |
| `3ffcac53` | 2026-12-16 | 张琰翔 | fix(interact): resolve Carbon R1 P1s for combat-locked rift feedback and locked keepsake box priority (#472) |
| `78b1f4f1` | 2026-12-16 | 张琰翔 | feat(combat): enforce Wave 0 spawn safety, unified opening_delay, and Fear Watcher laser lock cap (#471) |
| `c5fe7dbb` | 2026-12-16 | 张琰翔 | feat(player): add abyss fall death plunge shatter animation and fix RealmVoid fatal fall timing (#470) |
| `e61c5c16` | 2026-12-16 | 张琰翔 | feat(sorrow,combat): fair Sorrow Corroder ambush telegraphs and comprehensive FPS hurt feedback (#458) |
| `86172cd3` | 2026-12-16 | 张琰翔 | fix(sloth): sync Anchor bastion tethers across stun/knockback/strip and dead-target states (#468) |
| `14c611db` | 2026-12-16 | 张琰翔 | feat(boons): audit and rework all 6 dual boons onto live sin loops (#467) |
| `d52d979b` | 2026-12-16 | 张琰翔 | feat(combat): add player hurt grace, OSP, headshot immunity, and calibrate boss damage (#462) |
| `5fd2ea33` | 2026-12-16 | 张琰翔 | feat(enemy): add procedural 4-realm locomotion rig, bounding hound gallop, stalker stride, and sorrow wading (#466) |
| `aa209ebf` | 2026-12-16 | 张琰翔 | fix(sorrow): ground SorrowSplash tear burst anchors and clear FPS sightlines (#461) |
| `cf7af07f` | 2026-12-16 | 张琰翔 | fix(interact): unify gaze-and-distance focus arbitration for boss keepsake box and portals (#465) |
| `528fd096` | 2026-12-16 | 张琰翔 | feat(shop): crystal talent orbs, resonance fruit 3D models & Hades-style icon currency (#459) |
| `27d8d82b` | 2026-12-16 | 张琰翔 | fix(sloth): eliminate blue VFX leaks and rework Anchor into amber bastion tether + contracting bell seal (#464) |
| `2206d7ac` | 2026-12-16 | 张琰翔 | fix(rift): stabilize 0:0 multi-wave spawn pool and resume determinism (#463) |
| `b0880ef0` | 2026-12-16 | 张琰翔 | fix(vfx): unify Laser H4 scorch trail lava palette and seamless world-space fissures (#460) |
| `6bd62891` | 2026-12-16 | 张琰翔 | feat(rift): spread floor rift portal progressively with full safety and radar cues (#457) |
| `25777d8f` | 2026-12-16 | 张琰翔 | feat(wrath): rework WrathSpire VORTEX into single straight-line locked dash with cooldown and floor telegraph (#455) |
| `3eb323ce` | 2026-12-16 | 张琰翔 | feat(clear): cinematic 3-stage slow-mo, 3D screen-space post-FX, FOV inhale, and Master LPF vacuum sweep (#454) |
| `7c7f4afa` | 2026-12-16 | 张琰翔 | feat(ui): restore minimal title screen, bake Blender 3D crystal logo, and simplify modal accents (#453) |
| `59290456` | 2026-12-16 | 张琰翔 | feat(hud): Hades x FPS frameless minimal HUD and StasisHub adaptive layout (#451) |
| `db724686` | 2026-12-16 | 张琰翔 | feat(ui): build live 3D crystal protagonist title screen and break-out modal ornaments (#452) |
