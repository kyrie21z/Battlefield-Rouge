# WEEK-12 开发周报

> 教学周第 12 周。覆盖上次复盘（`WEEK-11` 截至 `40f7521`）之后至本次复盘（`origin/main` `c848b0f`，2026-12-02）的全部增量开发。

## 一、基本信息

| 项目 | 内容 |
| --- | --- |
| 教学周 | 第 12 周（`WEEK-12`） |
| 文档类型 | 单周增量 |
| 统计区间 | 2026-11-25 截稿后 — 2026-12-02（共 25 次提交，覆盖 2026-11-25 至 2026-12-02 全部 `origin/main` 增量） |
| 提交数 | 25 次（普通提交 24 次，合并提交 1 次：`14fbc86`） |
| 起止提交 | `4a3f104`（2026-11-25）→ `c848b0f`（2026-12-02） |
| 改动规模 | 218 个文件，+16,058 / −1,312 行（`git diff --shortstat 40f7521..origin/main`） |
| 引擎 | Godot 4.7.2（Forward+，Jolt 物理） |
| 分支 | `origin/main`（`c848b0f`；本地当前检出 `main` `ffdfa2e`） |
| 小组编号 | 1 |
| 文档负责人 | 张琰翔 |
| 运行日期 | 2026-12-02 |

## 二、本周目标

1. **Ultra-1 视觉基线与 Boss/拾取物重塑**：以纪念碑石材与 `AgX` 光照统一四大领域及 `StasisHub` 视觉基线；重塑 `PsycheShardPickup`、`TalentOrb`、狂暴尖塔与沉眠巨像外观及 Boss 战场，落地 Boss 前 `RestSanctuary` 休息圣殿。
2. **四领域核心机制与敌人体验迭代**：悲伤领域重做为「水波扩散 + 泪晶蓄能 + 泪爆」；狂暴读报者改为持双枪连射并解除俯仰限制；恐惧加入激光恐慌反转（限精英 + 8 秒免疫）、开局 3 秒保护与缺失碰撞体补齐；修复开局重掷切领域与 `StasisHub` 空手手部姿态。
3. **审查与 CI 规则收敛**：完善 PR 审查停止规则、CI 覆盖清单、P0/P1/Nit 分级与 SHA 去重机制，并修复无界面噪声阻塞。

## 三、开发与改进

### 3.1 Ultra-1 视觉基线、拾取物重塑与休息圣殿（11-25 — 11-28，5 次提交）

- `4a3f104`（#297）、`4346577`（#298）：以 SUPERHOT 切面晶体光学重塑 `PsycheShardPickup`（新增 `tests/psyche_shard_visual_test.tscn`），并以切面黑曜石外壳与晶体核心重塑 `TalentOrb`（新增 `tests/talent_orb_visual_test.tscn`）。（[碎片截图](../proof/psyche-shard/01-four-realms-lineup.png)、[天赋球证明](../proof/talent-orb/README.md)）
- `0b8b15f`（#299）：在 Boss 战前新增 `RestSanctuary` 休息圣殿及怠惰后休息坍塌演出，配套 `tests/rest_room_test.tscn`。（[休息房入口](../proof/boss-rest-room/sloth-rest-entry.png)）
- `b397992`（#300）、`4b0c9b3`、`14fbc86`（#301）：落地 Ultra-1 纪念碑石材与 `AgX` 光照基线，覆盖四域与 `StasisHub`（新增 `tests/monument_optics_test.tscn`）；同步修复 `StasisHub` 档案晶体材质及无界面噪声阻塞。（[视觉基线证明](../proof/ultra1-visual-baseline/README.md)）

### 3.2 Boss 重塑与战场地形迭代（11-28 — 12-02，7 次提交）

- `09e735b`（#303）、`fe5c759`（#305）：将狂暴尖塔重设计为带旋转外壳与可部署枪舱的裂瓷陀螺，并为内芯与甲片补充少量红晶镶嵌。（[尖塔证明](../proof/wrath-spire-armor/README.md)）
- `8a0ca99`（#309）：以石身、黄晶甲与摆锤胸钟重塑沉眠巨像（半跪沉睡、琥珀休眠、二阶段醒来与胸钟射线）。（[巨像证明](../proof/sloth-colossus-clock/README.md)）
- `53fe7d0`（#317）：构建愤怒 Boss 熔岩山谷战场并收束尖塔活动边界。
- `698653b`（#324）、`01fc823`（#325）：为愤怒普通第 2 关加入分区战斗与熔岩缓坡后，因审查与回归问题已由 `#325` 回退。
- `c4eacd2`（#328）：重构愤怒普通第 2 关 `maps/realms/wrath_2.tscn` 为「敞开熔炉战场」（52×64 米、13.6 米炉芯与裂瓷掩体、两翼绕行、局部 `z < -13` 米深炉区与 10 米间隔遮挡增援点），证明记录位于 `origin/main` 的 `docs/proof/wrath-cover-lanes/README.md`。

### 3.3 领域机制重做、敌人调整与手部/审查修复（11-29 — 12-02，13 次提交）

- `67af7c8`（#306）、`acbd6e6`（#314）：将狂暴读报者重做为手持真枪的远程连射敌人，并解除其垂直瞄准锁定上限。
- `e372735`（#307）、`060b528`（#320）、`1ac300a`（#322）、`3f89b6e`（#312）：为恐惧激光瞄准加入零伤害恐慌控制反转（`tests/fear_panic_laser_test.tscn`），随后收窄为仅限精英触发并加 8 秒内置免疫；新增恐惧房间开局 3 秒保护，并补齐恐惧关卡缺失的碰撞体。
- `256a6f6`（#310）：修复 `StasisHub` 空手状态下手臂与手部晶体碎片仍保持握枪姿态的问题。
- `82e1afd`（#319）：修复开局三选一重掷未实际切换所属领域的问题。
- `81a5be2`（#321）、`ffdfa2e`（#323）：重做悲伤领域机制为「水波扩散 + 泪晶蓄能 + 泪爆」，新增 `tests/sorrow_splash_test.tscn` 并同步全部悲伤赐福与音频回归测试；同步改写 `ui/realm_intro.gd` 领域介绍文案并指向枪身 3 颗蓄能点。
- `c848b0f`（#329）：修复 `SlothEffect`、`SorrowEffect` 与 `BoonManager` 在赐福 tick 重入移除字典键时的越界崩溃，并在 `boon_pipeline_test.gd`、`sloth_boon_core_test.gd`、`sorrow_boon_core_test.gd` 补充复现用例。
- `d51e989`（#318）：在 `docs/REVIEW.md` 补充 PR 审查停止规则、CI 覆盖清单、P0/P1/Nit 严重度分级与 SHA 去重。
- 本地未提交改动（`git status --short`）：`project.godot` 有 1 处渲染配置行序调整（`anti_aliasing/quality/screen_space_aa=1` 与 `use_debanding=true`），尚未提交。

## 四、验证结果

### 4.1 `docs/proof/` 已有验证记录

- **TalentOrb 与 PsycheShard 重塑**（2026-11-25，[talent-orb](../proof/talent-orb/README.md)、[psyche-shard](../proof/psyche-shard/01-four-realms-lineup.png)）：原生 4 领域并列/特写/实机截图取证完成；`hud_test` 282 项、`buff_run_test`、`reinforcement_test` 77 项通过。
- **Ultra-1 视觉基线**（2026-11-28，[ultra1-visual-baseline](../proof/ultra1-visual-baseline/README.md)）：Godot 4.7.2 Forward+ `AgX` 下四域与 `StasisHub` 原生截图完成核对。
- **狂暴尖塔裂瓷陀螺**（2026-11-29，[wrath-spire-armor](../proof/wrath-spire-armor/README.md)）：Godot 4.7.2 Windows Forward+ 原生截图通过；Boss 专项 40 项、战役流程 177 项、战区流程 27 项、愤怒敌人 48 项、愤怒能力 21 项、愤怒音频 40 项全部通过。
- **沉眠巨像黄晶胸钟**（2026-11-29，[sloth-colossus-clock](../proof/sloth-colossus-clock/README.md)）：Boss 专项 55 项、战役流程 177 项、怠惰敌人 25 项、悬钟庭院 74 项通过；四姿态原生截图完成。
- **愤怒普通第 2 关敞开熔炉**（2026-12-02，`origin/main` `docs/proof/wrath-cover-lanes/README.md`）：Godot 4.7.2 Forward+ 实机双翼穿越与 3 张原生截图取证完成；战役 177 项、难度 A/B 91/153 项、原生关卡 52 项通过（退出时有纹理 RID 提示，功能检查退出码为 0）。

### 4.2 本次本地分支检查（2026-12-02，基于本地 `main` `ffdfa2e`）

```bash
godot --headless --fixed-fps 60 --path . res://tests/fixture_test.tscn
godot --headless --path . res://tests/campaign_realms_test.tscn
godot --headless --path . res://tests/sorrow_splash_test.tscn
```

- `fixture_test.tscn`：通过（`ALL PASSED (0 failed)`；`FX-001` 哈希 `4351e9e82afecaab`，`FX-002` 878 ticks 哈希 `41300f91563dce25`，双次复现哈希一致）。
- `campaign_realms_test.tscn`：通过（`ALL PASSED (177 checks)`，覆盖 13 房完整遍历、怠惰休息圣殿与后续坍塌、深度波次与精英配额递增、四碎片与第四级身躯裂痕）。
- `sorrow_splash_test.tscn`：通过（`SORROW SPLASH: 10 checks, 0 failed`）。
- `origin/main`（`c848b0f`）最新 2 次提交（`c4eacd2` 敞开熔炉与 `c848b0f` 赐福 tick 保护）未在本地工作区拉取重跑，以各 PR 合入前测试与证明日志为准。

## 五、问题与决策

- **策略决策**：本周无新增 ADR；审查流程由 `d51e989`（#318）更新至 `docs/REVIEW.md`，引入 P0/P1/Nit 分级与 SHA 去重。愤怒第 2 关分区改造（`698653b`）经评估由 `01fc823` 回退，随后由 `c4eacd2`（#328）以「敞开熔炉战场」替代。
- **已知限制**：
  1. `wrath_spire_proof.tscn`、`sloth_colossus_proof.tscn` 与 `wrath_2` 敞开熔炉原生截图退出时均报告渲染纹理 RID 残留（[wrath-spire-armor](../proof/wrath-spire-armor/README.md)、[sloth-colossus-clock](../proof/sloth-colossus-clock/README.md)）。
  2. 本地工作区当前停留在 `main`（`ffdfa2e`），落后 `origin/main`（`c848b0f`）2 次提交，且 `project.godot` 有未提交的行序微调。

## 六、下周计划

| 计划项 | 负责人 |
| --- | --- |
| 组织悲伤领域重做（#321/#323）、愤怒第 2 关敞开熔炉（#328）与沉眠巨像胸钟的全流程真人试玩 | 张琰翔 |
| 根据试玩反馈微调愤怒第 2 关敞开熔炉掩体布局与增援节奏 | 何承泽 |
| 根据试玩反馈微调恐惧开局 3 秒保护、精英恐慌免疫窗口与狂暴读报者压迫感 | 章家齐 |
| 同步本地分支至 `origin/main` 并清理 `project.godot` 未提交行序微调与纹理 RID 残留 | 张琰翔 |

## 七、个人贡献

| 成员 | 本周具体任务 | 完成产出 | 核验依据 | 下周任务 |
| --- | --- | --- | --- | --- |
| 张琰翔 | 重塑 `PsycheShardPickup` 与 `TalentOrb`；落地 `RestSanctuary` 休息圣殿；推进 Ultra-1 视觉基线与 CI 修复；实现恐惧激光恐慌反转并修复 `StasisHub` 空手姿态；修复赐福 tick 重入字典查找崩溃；更新 PR 审查停止规则并回退问题 PR | `psyche_shard_visual_test.tscn`、`talent_orb_visual_test.tscn`、`rest_room_test.tscn`、`monument_optics_test.tscn`、`fear_panic_laser_test.tscn`、空手姿态与赐福 tick 修复、新版 `docs/REVIEW.md` | `Yanxiang Zhang` / `kyrie21z`；提交 `4a3f104` `4346577` `0b8b15f` `b397992` `4b0c9b3` `14fbc86` `e372735` `256a6f6` `d51e989` `01fc823` `c848b0f`；[talent-orb](../proof/talent-orb/README.md)、[ultra1-visual-baseline](../proof/ultra1-visual-baseline/README.md) | 组织全流程真人试玩并排查渲染 RID 残留 |
| 何承泽 | 重设计狂暴尖塔为裂瓷陀螺并镶嵌红晶；以黄晶胸钟重塑沉眠巨像；构建愤怒 Boss 熔岩山谷战场；重构愤怒第 2 关为敞开熔炉战场 | 新版狂暴尖塔、沉眠巨像、愤怒 Boss 熔岩山谷、敞开熔炉战场及专项/战役回归日志 | `KADG`；提交 `09e735b` `fe5c759` `8a0ca99` `53fe7d0` `698653b` `c4eacd2`；[wrath-spire-armor](../proof/wrath-spire-armor/README.md)、[sloth-colossus-clock](../proof/sloth-colossus-clock/README.md) | 根据试玩反馈微调敞开熔炉掩体与增援节奏 |
| 章家齐 | 重做狂暴读报者为远程连射并解除垂直锁定上限；补齐恐惧缺失碰撞体、收窄恐慌反操为精英+8秒免疫并加开局3秒保护；修复开局重掷切领域；重做悲伤领域水波/泪晶/泪爆机制并同步介绍文案 | 新版读报者与悲伤重做测试 `sorrow_splash_test.tscn`、泪晶循环介绍文案、恐惧碰撞体与保护逻辑、开局重掷修复 | `MRTODAYY`；提交 `67af7c8` `acbd6e6` `3f89b6e` `82e1afd` `060b528` `1ac300a` `81a5be2` `ffdfa2e` | 根据试玩反馈微调恐惧保护与读报者手感 |

## 附录 A：提交清单（25 次，按时间倒序）

| 提交 | 日期 | 作者 | 说明 |
| --- | --- | --- | --- |
| `c848b0f` | 2026-12-02 | 张琰翔 | fix(buffs): guard SlothEffect, SorrowEffect, and BoonManager dict lookups during tick (#329) |
| `c4eacd2` | 2026-12-02 | 何承泽 | feat(wrath): build an open kiln with cover lanes and staged reinforcements (#328) |
| `ffdfa2e` | 2026-12-02 | 章家齐 | docs(sorrow): 领域介绍改成新的泪晶循环 (#323) |
| `81a5be2` | 2026-12-02 | 章家齐 | feat(sorrow): 悲伤领域重做——水波扩散 + 泪晶蓄能 + 泪爆 (#321) |
| `01fc823` | 2026-12-01 | 张琰翔 | Revert "为愤怒普通第 2 关加入分区战斗与熔岩缓坡 (#324)" (#325) |
| `698653b` | 2026-12-02 | 何承泽 | 为愤怒普通第 2 关加入分区战斗与熔岩缓坡 (#324) |
| `d51e989` | 2026-12-01 | 张琰翔 | docs(review): add stopping rule, CI-covered list, P0/P1/Nit severity and SHA dedup (#318) |
| `1ac300a` | 2026-12-01 | 章家齐 | feat(fear): three seconds of grace when a fear room starts (#322) |
| `060b528` | 2026-12-01 | 章家齐 | feat(fear): 反向操作只留给精英，并加 8 秒内置免疫 (#320) |
| `82e1afd` | 2026-12-01 | 章家齐 | fix(boons): make the opening reroll actually change realm (#319) |
| `53fe7d0` | 2026-11-30 | 何承泽 | Build the Wrath boss lava valley and contain the Spire (#317) |
| `3f89b6e` | 2026-11-29 | 章家齐 | fix(fear): 恐惧关卡补上缺失的碰撞体 (#312) |
| `acbd6e6` | 2026-11-29 | 章家齐 | fix(wrath): drop the reader's vertical lock limit entirely (#314) |
| `8a0ca99` | 2026-11-29 | 何承泽 | Rebuild the Sleeping Colossus with stone, amber armor and a clock (#309) |
| `256a6f6` | 2026-11-29 | 张琰翔 | fix(player): use relaxed unarmed arms and hands in StasisHub (#310) |
| `e372735` | 2026-11-29 | 张琰翔 | feat(fear): inflict zero-damage panic control inversion during laser aim (#307) |
| `67af7c8` | 2026-11-29 | 章家齐 | feat(wrath): make the paper reader a ranged burst shooter holding real guns (#306) |
| `fe5c759` | 2026-11-29 | 何承泽 | 给狂暴尖塔内芯和甲片补少量红晶镶嵌 (#305) |
| `09e735b` | 2026-11-28 | 何承泽 | Redesign Wrath Spire with a spinning shell and deployable guns (#303) |
| `14fbc86` | 2026-11-28 | 张琰翔 | Merge pull request #301 from kyrie21z/fix/ultra1-ci-stasis-hub-headless |
| `4b0c9b3` | 2026-11-28 | 张琰翔 | fix(ci): restore StasisHub archive crystal material and avoid headless noise stalls |
| `b397992` | 2026-11-28 | 张琰翔 | art(visuals): implement Ultra-1 monumental stone and AgX lighting baseline across realms and StasisHub (#300) |
| `0b8b15f` | 2026-11-25 | 张琰翔 | feat(realm): add pre-boss RestSanctuary and post-Sloth rest collapse (#299) |
| `4346577` | 2026-11-25 | 张琰翔 | art(orb): redesign TalentOrb with faceted obsidian shell and crystal core (#298) |
| `4a3f104` | 2026-11-25 | 张琰翔 | art(shard): redesign PsycheShardPickup with SUPERHOT cut-crystal optics (#297) |
